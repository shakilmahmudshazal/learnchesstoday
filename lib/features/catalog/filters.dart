import '../../chess/course.dart';

String _bare(String san) => san.replaceAll(RegExp(r'[+#]'), '');

/// Courses matching every given condition. [moves] matches a line's start.
List<Course> filterCourses(
  List<Course> courses, {
  String query = '',
  bool? white,
  CourseSource? source,
  String? level,
  List<String> moves = const [],
}) {
  final q = query.trim().toLowerCase();
  bool startsWith(CourseLine l) {
    if (l.moves.length < moves.length) return false;
    for (var i = 0; i < moves.length; i++) {
      if (_bare(l.moves[i].san) != _bare(moves[i])) return false;
    }
    return true;
  }

  return courses
      .where(
        (c) =>
            (white == null || c.playsWhite == white) &&
            (source == null || c.source == source) &&
            (level == null || c.level == level) &&
            (q.isEmpty ||
                c.title.toLowerCase().contains(q) ||
                c.lines.any((l) => l.name.toLowerCase().contains(q))) &&
            (moves.isEmpty || c.lines.any(startsWith)),
      )
      .toList();
}
