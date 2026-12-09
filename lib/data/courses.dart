import 'dart:convert';

import 'package:flutter/services.dart';

import '../chess/course.dart';
import '../chess/pgn.dart';

/// The lines of a course: its main file first, so the essential lines stay
/// first, then those of the optional [more] file. Moves that both files share
/// keep the first file's notes, and lines it already covers are left out.
Course buildCourse(Map<String, dynamic> meta, String pgn, [String? more]) {
  final lines = parseLines(pgn);
  if (more != null) {
    final notes = <String, String>{};
    final covered = <String>{};
    for (final line in lines) {
      var path = '';
      for (final step in line.moves) {
        path = '$path${step.san} ';
        if (step.note != null) notes[path] = step.note!;
        covered.add(path);
      }
    }
    for (final line in parseLines(more)) {
      if (covered.contains('${line.id} ')) continue;
      var path = '';
      lines.add(
        CourseLine(
          name: line.name,
          moves: [
            for (final step in line.moves)
              MoveStep(
                step.san,
                step.note ?? notes[path = '$path${step.san} '],
              ),
          ],
        ),
      );
    }
  }
  return Course(
    id: meta['id'] as String,
    title: meta['title'] as String,
    playsWhite: meta['side'] == 'white',
    level: meta['level'] as String,
    summary: meta['summary'] as String,
    intro: meta['intro'] as String,
    essentialCount: meta['essentialCount'] as int,
    lines: lines,
  );
}

Future<List<Course>> loadCourses(AssetBundle bundle) async {
  final index = jsonDecode(
    await bundle.loadString('assets/courses/index.json'),
  ) as List<dynamic>;
  return [
    for (final meta in index.cast<Map<String, dynamic>>())
      buildCourse(
        meta,
        await bundle.loadString('assets/courses/${meta['id']}.pgn'),
        meta['more'] == true
            ? await bundle.loadString('assets/courses/${meta['id']}.more.pgn')
            : null,
      ),
  ];
}
