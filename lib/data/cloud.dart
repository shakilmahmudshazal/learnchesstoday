import 'models.dart';
import 'progress.dart';

typedef CloudData = ({Map<String, CourseProgress> courses, Stats stats});

/// Everything the app needs from a server. The app runs fully without one.
abstract class Cloud {
  Stream<CloudUser?> get users;
  CloudUser? get currentUser;
  Future<void> signIn();
  Future<void> signOut();

  /// Removes the account and everything stored for it.
  Future<void> deleteAccount();

  Future<CloudData> pull(String uid);
  Future<void> pushCourse(String uid, String courseId, CourseProgress progress);
  Future<void> pushStats(String uid, Stats stats);

  Future<List<UserCourse>> communityCourses();
  Future<UserCourse?> communityCourse(String id);

  /// Creates or replaces the community copy and returns its id.
  Future<String> publish(UserCourse course, String authorName);
  Future<void> unpublish(String id);
  Future<void> report(String courseId, String reason);

  Future<List<BoardEntry>> leaderboard();
  Future<void> setBoardEntry(BoardEntry entry);
  Future<void> removeBoardEntry(String uid);
}
