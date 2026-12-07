import 'dart:async';

import 'package:chesspro/core/providers.dart';
import 'package:chesspro/data/cloud.dart';
import 'package:chesspro/data/models.dart';
import 'package:chesspro/data/progress.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeCloud implements Cloud {
  final auth = StreamController<CloudUser?>.broadcast();
  final courses = <String, Map<String, CourseProgress>>{};
  final stats = <String, Stats>{};
  final mine = <String, Map<String, UserCourse>>{};
  final boardNames = <String, String>{};
  final handles = <String, String>{};
  bool offline = false;

  @override
  Future<void> pushHandle(String uid, String handle) async =>
      handles[uid] = handle;

  @override
  Future<void> pushOwnCourse(String uid, UserCourse c) async =>
      (mine[uid] ??= {})[c.id] = c;

  @override
  Stream<CloudUser?> get users => auth.stream;

  @override
  Future<CloudData> pull(String uid) async {
    if (offline) throw Exception('offline');
    return (
      courses: <String, CourseProgress>{...?courses[uid]},
      stats: stats[uid] ?? const Stats(),
      mine: <UserCourse>[...?mine[uid]?.values],
      boardName: boardNames[uid],
      handle: handles[uid],
    );
  }

  @override
  Future<void> pushCourse(String uid, String id, CourseProgress p) async =>
      (courses[uid] ??= {})[id] = p;

  @override
  Future<void> pushStats(String uid, Stats s) async => stats[uid] = s;

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

CourseProgress learned(String line) => const CourseProgress().completed(
  line,
  learning: true,
  success: true,
  mistakes: 0,
  now: DateTime.utc(2026),
);

void main() {
  late FakeCloud cloud;
  late ProviderContainer container;

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 10));

  Future<void> signIn(String uid) async {
    cloud.auth.add(CloudUser(uid, 'Test', 't@example.com'));
    await settle();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    cloud = FakeCloud();
    container = ProviderContainer(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        cloudProvider.overrideWithValue(cloud),
      ],
    );
    addTearDown(container.dispose);
    container.listen(userDataProvider, (_, _) {});
    await settle();
  });

  UserDataNotifier notifier() => container.read(userDataProvider.notifier);
  UserData data() => container.read(userDataProvider);

  test('signing in merges device and server progress', () async {
    cloud.courses['u1'] = {'a': learned('server')};
    cloud.stats['u1'] = const Stats(xp: 50);
    notifier().save('a', learned('device'), points: 10);
    await signIn('u1');
    expect(data().course('a').lines.keys, {'server', 'device'});
    expect(cloud.courses['u1']!['a']!.lines.keys, {'server', 'device'});
    expect(data().stats.xp, 50);
    expect(container.read(syncStateProvider), SyncState.synced);
  });

  test('nothing is pushed if the first pull fails', () async {
    cloud
      ..offline = true
      ..courses['u1'] = {'a': learned('server')};
    await signIn('u1');
    notifier().save('a', learned('device'));
    await settle();
    expect(cloud.courses['u1']!['a']!.lines.keys, {'server'});
    expect(container.read(syncStateProvider), SyncState.failed);
  });

  test('a second account does not inherit the first one\'s data', () async {
    await signIn('u1');
    notifier().save('a', learned('private'), points: 10);
    await settle();
    cloud.auth.add(null);
    await settle();
    await signIn('u2');
    expect(data().courses, isEmpty);
    expect(cloud.courses['u2'], isNull);
    expect(cloud.courses['u1']!['a']!.lines.keys, {'private'});
  });

  test('own courses follow the account, including deletions', () async {
    cloud.mine['u1'] = {
      'my-1': const UserCourse(
        id: 'my-1',
        title: 'T',
        white: true,
        pgn: '1. e4 *',
        updatedAt: 1,
      ),
    };
    cloud.boardNames['u1'] = 'Knight';
    await signIn('u1');
    expect(container.read(myCoursesProvider).single.title, 'T');
    expect(container.read(repositoryProvider).boardName, 'Knight');
    container.read(myCoursesProvider.notifier).remove('my-1');
    await settle();
    expect(cloud.mine['u1']!['my-1']!.deleted, isTrue);
    expect(cloud.mine['u1']!['my-1']!.pgn, isEmpty);
  });

  test('the Chess.com username follows the account', () async {
    cloud.handles['u1'] = 'Player_One';
    await signIn('u1');
    expect(container.read(handleProvider), 'Player_One');
    container.read(handleProvider.notifier).set(null);
    await settle();
    expect(cloud.handles['u1'], '');
  });
}
