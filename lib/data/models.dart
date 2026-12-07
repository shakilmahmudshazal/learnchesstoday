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
    this.updatedAt = 0,
    this.deleted = false,
  });

  final String id, title, pgn, authorId, authorName;
  final bool white;

  /// Id of the community copy, when published.
  final String? publishedId;

  /// Milliseconds since the epoch of the last change.
  final int updatedAt;
  final bool deleted;

  UserCourse _copy({
    required String? publishedId,
    required int updatedAt,
    bool deleted = false,
  }) => UserCourse(
    id: id,
    title: title,
    white: white,
    pgn: deleted ? '' : pgn,
    publishedId: publishedId,
    updatedAt: updatedAt,
    deleted: deleted,
  );

  UserCourse withPublished(String? publishedId) =>
      _copy(publishedId: publishedId, updatedAt: updatedAt, deleted: deleted);

  UserCourse stamped(DateTime now) => _copy(
    publishedId: publishedId,
    updatedAt: now.millisecondsSinceEpoch,
    deleted: deleted,
  );

  UserCourse asDeleted() =>
      _copy(publishedId: null, updatedAt: updatedAt, deleted: true);

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'white': white,
    'pgn': pgn,
    'publishedId': publishedId,
    'updatedAt': updatedAt,
    'deleted': deleted,
  };

  factory UserCourse.fromJson(Map<String, dynamic> j) => UserCourse(
    id: j['id'] as String,
    title: j['title'] as String,
    white: j['white'] as bool,
    pgn: j['pgn'] as String,
    publishedId: j['publishedId'] as String?,
    updatedAt: (j['updatedAt'] as num?)?.toInt() ?? 0,
    deleted: j['deleted'] as bool? ?? false,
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
