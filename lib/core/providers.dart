import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../chess/course.dart';
import '../chess/pgn.dart';
import '../data/catalog.dart';
import '../data/cloud.dart';
import '../data/courses.dart';
import '../data/library.dart';
import '../data/models.dart';
import '../data/progress.dart';
import '../data/repository.dart';
import 'board_colors.dart';

final prefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('Overridden in main'),
);

/// Null when there is no server (tests, or platforms not yet configured).
final cloudProvider = Provider<Cloud?>((ref) => null);

final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final repositoryProvider = Provider(
  (ref) => LocalRepository(ref.watch(prefsProvider)),
);

final authProvider = StreamProvider<CloudUser?>(
  (ref) => ref.watch(cloudProvider)?.users ?? Stream.value(null),
);

final guidedProvider = FutureProvider<List<Course>>(
  (ref) => loadCourses(rootBundle),
);

final libraryProvider = FutureProvider<OpeningLibrary>(
  (ref) => OpeningLibrary.load(rootBundle),
);

Course courseFromUser(UserCourse c, CourseSource source) {
  final lines = parseUserPgn(c.pgn);
  final by = c.authorName.isEmpty ? '' : ' by ${c.authorName}';
  return Course(
    id: c.id,
    title: c.title,
    playsWhite: c.white,
    level: source == CourseSource.mine ? 'My course' : 'Community',
    summary: '${lines.length} ${lines.length == 1 ? 'line' : 'lines'}$by',
    intro: '${c.title}$by.',
    essentialCount: 12,
    lines: lines,
    source: source,
  );
}

final myCoursesProvider = NotifierProvider<MyCourses, List<UserCourse>>(
  MyCourses.new,
);

class MyCourses extends Notifier<List<UserCourse>> {
  @override
  List<UserCourse> build() => ref.watch(repositoryProvider).loadCourses();

  void _set(List<UserCourse> next) {
    state = next;
    unawaited(ref.read(repositoryProvider).saveCourses(next));
  }

  List<UserCourse> _with(UserCourse course) => [
    for (final c in state)
      if (c.id != course.id) c,
    course,
  ];

  void save(UserCourse course) {
    final stamped = course.stamped(ref.read(clockProvider)());
    _set(_with(stamped));
    unawaited(ref.read(userDataProvider.notifier).pushOwnCourse(stamped));
  }

  /// Keeps a marker, so other devices learn that it was deleted.
  void remove(String id) {
    final old = state.where((c) => c.id == id).firstOrNull;
    if (old != null) save(old.asDeleted());
  }

  /// Newest change wins. Returns the merged list.
  List<UserCourse> merge(List<UserCourse> remote) {
    final byId = {for (final c in state) c.id: c};
    for (final c in remote) {
      final local = byId[c.id];
      if (local == null || c.updatedAt > local.updatedAt) byId[c.id] = c;
    }
    _set(byId.values.toList());
    return state;
  }
}

/// Everything listed in the catalog: your own courses, then one per opening.
final catalogProvider = FutureProvider<List<Course>>((ref) async {
  final mine = <Course>[];
  for (final c in ref.watch(myCoursesProvider)) {
    if (c.deleted) continue;
    try {
      mine.add(courseFromUser(c, CourseSource.mine));
    } on FormatException catch (e) {
      debugPrint('Skipping ${c.title}: ${e.message}');
    }
  }
  final guided = await ref.watch(guidedProvider.future);
  final library = await ref.watch(libraryProvider.future);
  return [...mine, ...mergeCatalog(guided, library.courses)];
});

final courseProvider = FutureProvider.family<Course?, String>((ref, id) async {
  if (id.startsWith('c_')) {
    final shared = await ref
        .watch(cloudProvider)
        ?.communityCourse(id.substring(2));
    return shared == null
        ? null
        : courseFromUser(shared, CourseSource.community);
  }
  final all = await ref.watch(catalogProvider.future);
  return all.where((c) => c.id == id).firstOrNull;
});

class UserData {
  const UserData(this.courses, this.stats);
  final Map<String, CourseProgress> courses;
  final Stats stats;

  CourseProgress course(String id) => courses[id] ?? const CourseProgress();
}

enum SyncState { off, syncing, synced, failed }

final syncStateProvider = NotifierProvider<SyncStateNotifier, SyncState>(
  SyncStateNotifier.new,
);

class SyncStateNotifier extends Notifier<SyncState> {
  @override
  SyncState build() => SyncState.off;
  void set(SyncState s) => state = s;
}

final userDataProvider = NotifierProvider<UserDataNotifier, UserData>(
  UserDataNotifier.new,
);

/// Progress and points: saved on the device first, then copied to the server.
class UserDataNotifier extends Notifier<UserData> {
  /// Set once this device and the server agree; nothing is pushed before then,
  /// so a fresh device can never overwrite saved progress.
  String? _syncedUid;
  String? _syncingUid;

  LocalRepository get _local => ref.read(repositoryProvider);
  Cloud? get _cloud => ref.read(cloudProvider);

  @override
  UserData build() {
    final repo = ref.watch(repositoryProvider);
    ref.listen(
      authProvider,
      (_, next) => _onUser(next.value),
      fireImmediately: true,
    );
    return UserData(repo.loadProgress(), repo.loadStats());
  }

  Future<void> _onUser(CloudUser? user) async {
    // Let build() finish before touching state.
    await Future<void>.value();
    if (user == null) {
      _syncedUid = null;
      _syncingUid = null;
      ref.read(syncStateProvider.notifier).set(SyncState.off);
    } else if (user.uid != _syncedUid && user.uid != _syncingUid) {
      await sync(user.uid);
    }
  }

  Future<void> sync(String uid) async {
    final status = ref.read(syncStateProvider.notifier);
    status.set(SyncState.syncing);
    _syncingUid = uid;
    try {
      // Another account's data must not leak into this one.
      if (_local.owner != null && _local.owner != uid) await reset();
      final remote = await _cloud!.pull(uid);
      await _local.setOwner(uid);
      final courses = {
        for (final id in {...state.courses.keys, ...remote.courses.keys})
          id: state
              .course(id)
              .merge(remote.courses[id] ?? const CourseProgress()),
      };
      state = UserData(courses, state.stats.merge(remote.stats));
      for (final e in courses.entries) {
        await _local.saveProgress(e.key, e.value);
      }
      await _local.saveStats(state.stats);
      final mine = ref.read(myCoursesProvider.notifier).merge(remote.mine);
      await _local.setBoardName(remote.boardName);
      // The account's username wins, so an old device cannot undo a change.
      final accountHandle = remote.handle;
      if (accountHandle != null && accountHandle != _local.handle) {
        await _local.setHandle(accountHandle);
        ref.invalidate(handleProvider);
      }
      _syncedUid = uid;
      if (accountHandle == null && _local.handle != null) {
        await _cloud!.pushHandle(uid, _local.handle!);
      }
      for (final course in mine) {
        await _cloud!.pushOwnCourse(uid, course);
      }
      // Read the latest state: a line may finish while this runs.
      for (final id in courses.keys) {
        await _cloud!.pushCourse(uid, id, state.course(id));
      }
      await _cloud!.pushStats(uid, state.stats);
      status.set(SyncState.synced);
    } on Object catch (e) {
      debugPrint('Sync failed: $e');
      status.set(SyncState.failed);
    } finally {
      _syncingUid = null;
    }
  }

  Future<void> pushOwnCourse(UserCourse course) async {
    final uid = _syncedUid;
    if (uid == null) return;
    try {
      await _cloud!.pushOwnCourse(uid, course);
    } on Object catch (e) {
      debugPrint('Could not save the course to the server: $e');
      ref.read(syncStateProvider.notifier).set(SyncState.failed);
    }
  }

  Future<void> pushHandle(String handle) async {
    final uid = _syncedUid;
    if (uid == null) return;
    try {
      await _cloud!.pushHandle(uid, handle);
    } on Object catch (e) {
      debugPrint('Could not save the username: $e');
      ref.read(syncStateProvider.notifier).set(SyncState.failed);
    }
  }

  Future<void> reset() async {
    await _local.clearUserData();
    state = const UserData({}, Stats());
    ref.invalidate(myCoursesProvider);
    ref.invalidate(handleProvider);
    ref.read(dataEpochProvider.notifier).bump();
  }

  void save(String courseId, CourseProgress progress, {int points = 0}) {
    final stats = points > 0
        ? state.stats.earn(points, ref.read(clockProvider)())
        : state.stats;
    state = UserData({...state.courses, courseId: progress}, stats);
    unawaited(_local.saveProgress(courseId, progress));
    unawaited(_local.saveStats(stats));
    unawaited(_push(courseId, progress, stats, points));
  }

  Future<void> _push(
    String courseId,
    CourseProgress progress,
    Stats stats,
    int points,
  ) async {
    final uid = _syncedUid;
    if (uid == null) return;
    try {
      await _cloud!.pushCourse(uid, courseId, progress);
      if (points == 0) return;
      await _cloud!.pushStats(uid, stats);
      final name = _local.boardName;
      if (name != null) {
        await _cloud!.setBoardEntry(
          BoardEntry(uid: uid, name: name, xp: stats.xp, streak: stats.streak),
        );
      }
    } on Object catch (e) {
      debugPrint('Could not save to the server: $e');
      ref.read(syncStateProvider.notifier).set(SyncState.failed);
    }
  }
}

final boardStyleProvider = NotifierProvider<BoardStyleNotifier, BoardStyle>(
  BoardStyleNotifier.new,
);

class BoardStyleNotifier extends Notifier<BoardStyle> {
  @override
  BoardStyle build() =>
      BoardStyle.values.asNameMap()[ref
          .watch(prefsProvider)
          .getString('boardStyle')] ??
      BoardStyle.green;

  void set(BoardStyle style) {
    state = style;
    unawaited(ref.read(prefsProvider).setString('boardStyle', style.name));
  }
}

/// The Chess.com username to import from, if any.
final handleProvider = NotifierProvider<HandleNotifier, String?>(
  HandleNotifier.new,
);

class HandleNotifier extends Notifier<String?> {
  @override
  String? build() {
    final stored = ref.watch(repositoryProvider).handle;
    return stored == null || stored.isEmpty ? null : stored;
  }

  void set(String? handle) {
    state = handle;
    unawaited(ref.read(repositoryProvider).setHandle(handle ?? ''));
    unawaited(ref.read(userDataProvider.notifier).pushHandle(handle ?? ''));
  }
}

/// Changes when the data on this device is cleared, so that anything holding
/// some of it in memory can start again.
final dataEpochProvider = NotifierProvider<DataEpoch, int>(DataEpoch.new);

class DataEpoch extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}
