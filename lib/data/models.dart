/// A course written by a user: stored locally, optionally published.
class UserCourse {
  const UserCourse({
    required this.id,
    required this.title,
    required this.white,
    required this.pgn,
    this.authorId = '',
    this.authorName = '',
    this.publishedId,
  });

  final String id, title, pgn, authorId, authorName;
  final bool white;

  /// Id of the community copy, when published.
  final String? publishedId;

  UserCourse withPublished(String? publishedId) => UserCourse(
    id: id,
    title: title,
    white: white,
    pgn: pgn,
    publishedId: publishedId,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'white': white,
    'pgn': pgn,
    'publishedId': publishedId,
  };

  factory UserCourse.fromJson(Map<String, dynamic> j) => UserCourse(
    id: j['id'] as String,
    title: j['title'] as String,
    white: j['white'] as bool,
    pgn: j['pgn'] as String,
    publishedId: j['publishedId'] as String?,
  );
}

class BoardEntry {
  const BoardEntry({
    required this.uid,
    required this.name,
    required this.xp,
    required this.streak,
  });
  final String uid, name;
  final int xp, streak;
}

class CloudUser {
  const CloudUser(this.uid, this.name, this.email, {this.usesPassword = false});
  final String uid, name, email;
  final bool usesPassword;
}
