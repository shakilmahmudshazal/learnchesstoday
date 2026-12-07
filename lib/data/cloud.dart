import 'models.dart';
import 'progress.dart';

typedef CloudData = ({
  Map<String, CourseProgress> courses,
  Stats stats,
  List<UserCourse> mine,

  /// The public leaderboard name, or null when not joined.
  String? boardName,

  /// The Chess.com username, empty if removed, null if never set.
  String? handle,
});

/// A sign-in problem with a message fit to show.
class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;
}

/// Everything the app needs from a server. The app runs fully without one.
abstract class Cloud {
  Stream<CloudUser?> get users;
  CloudUser? get currentUser;
  Future<void> signInWithGoogle();
  Future<void> signInWithEmail(String email, String password);
  Future<void> createAccount(String name, String email, String password);
  Future<void> resetPassword(String email);
  Future<void> signOut();

  /// Removes the account and everything stored for it. Email accounts must
  /// give their password again.
  Future<void> deleteAccount({String? password});

  Future<CloudData> pull(String uid);
  Future<void> pushCourse(String uid, String courseId, CourseProgress progress);
  Future<void> pushHandle(String uid, String handle);
  Future<void> pushStats(String uid, Stats stats);
  Future<void> pushOwnCourse(String uid, UserCourse course);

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
