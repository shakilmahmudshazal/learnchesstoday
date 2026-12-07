import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../chess/course.dart';
import '../data/courses.dart';
import '../data/progress.dart';

final prefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('Overridden in main'),
);

final progressRepositoryProvider = Provider(
  (ref) => ProgressRepository(ref.watch(prefsProvider)),
);

final coursesProvider = FutureProvider<List<Course>>(
  (ref) => loadCourses(rootBundle),
);

final progressProvider =
    NotifierProvider.family<ProgressNotifier, CourseProgress, String>(
      ProgressNotifier.new,
    );

class ProgressNotifier extends Notifier<CourseProgress> {
  ProgressNotifier(this.courseId);
  final String courseId;

  @override
  CourseProgress build() =>
      ref.watch(progressRepositoryProvider).load(courseId);

  void update(CourseProgress next) {
    state = next;
    ref.read(progressRepositoryProvider).save(courseId, next);
  }
}
