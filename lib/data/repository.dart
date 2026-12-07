import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'progress.dart';

/// What is kept on this device.
class LocalRepository {
  LocalRepository(this._prefs);
  final SharedPreferences _prefs;

  static const _prefix = 'progress.';

  T? _read<T>(String key, T Function(String) decode) {
    final raw = _prefs.getString(key);
    if (raw == null) return null;
    try {
      return decode(raw);
    } on Object {
      return null;
    }
  }

  Map<String, CourseProgress> loadProgress() => {
    for (final key in _prefs.getKeys())
      if (key.startsWith(_prefix))
        key.substring(_prefix.length): ?_read(key, CourseProgress.decode),
  };

  Future<void> saveProgress(String courseId, CourseProgress p) =>
      _prefs.setString('$_prefix$courseId', p.encode());

  Stats loadStats() => _read('stats', Stats.decode) ?? const Stats();
  Future<void> saveStats(Stats s) => _prefs.setString('stats', s.encode());

  List<UserCourse> loadCourses() =>
      _read(
        'mine',
        (raw) => [
          for (final j in jsonDecode(raw) as List)
            UserCourse.fromJson(j as Map<String, dynamic>),
        ],
      ) ??
      [];

  Future<void> saveCourses(List<UserCourse> courses) => _prefs.setString(
    'mine',
    jsonEncode([for (final c in courses) c.toJson()]),
  );

  /// The account this device's data belongs to.
  String? get owner => _prefs.getString('owner');
  Future<void> setOwner(String uid) => _prefs.setString('owner', uid);

  String? get boardName => _prefs.getString('boardName');
  Future<void> setBoardName(String? name) => name == null
      ? _prefs.remove('boardName')
      : _prefs.setString('boardName', name);

  String? get handle => _prefs.getString('handle');

  /// Empty records a removal, so it reaches other devices.
  Future<void> setHandle(String handle) => _prefs.setString('handle', handle);

  Future<void> clearUserData() async {
    for (final key in _prefs.getKeys().toList()) {
      if (key.startsWith(_prefix) ||
          [
            'stats',
            'mine',
            'owner',
            'boardName',
            'handle',
            'games',
            'reviews',
            'reviews2',
          ].contains(key)) {
        await _prefs.remove(key);
      }
    }
  }
}
