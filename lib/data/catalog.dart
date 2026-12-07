import '../chess/course.dart';

/// Puts each opening in the catalog once. An annotated course absorbs the
/// library course of the same name: its lines come first, then every library
/// line it does not already cover.
List<Course> mergeCatalog(List<Course> guided, List<Course> library) {
  final byTitle = {for (final c in library) _key(c.title): c};
  final merged = [
    for (final course in guided)
      _merge(course, byTitle.remove(_key(course.title))),
  ];
  return [
    // Grouped rather than sorted, to keep the listed order within a level.
    for (final level in levels) ...merged.where((c) => c.level == level),
    ...byTitle.values,
  ];
}

const levels = ['Beginner', 'Intermediate', 'Advanced'];

String _key(String title) => title
    .toLowerCase()
    .replaceAll('defence', 'defense')
    .replaceAll(RegExp(r'[^a-z0-9]'), '');

Course _merge(Course course, Course? extra) {
  if (extra == null) return course;
  // Notes by the moves leading to them, so library lines share the coaching.
  final notes = <String, String>{};
  final covered = <String>{};
  for (final line in course.lines) {
    var path = '';
    for (final step in line.moves) {
      path = '$path${step.san} ';
      if (step.note != null) notes[path] = step.note!;
      covered.add(path);
    }
  }

  CourseLine annotate(CourseLine line) {
    var path = '';
    return CourseLine(
      name: line.name,
      moves: [
        for (final step in line.moves)
          MoveStep(step.san, notes[path = '$path${step.san} ']),
      ],
    );
  }

  return Course(
    id: course.id,
    title: course.title,
    playsWhite: course.playsWhite,
    level: course.level,
    summary: course.summary,
    intro: course.intro,
    essentialCount: course.essentialCount,
    lines: [
      ...course.lines,
      for (final line in extra.lines)
        if (!covered.contains('${line.id} ')) annotate(line),
    ],
  );
}
