// Run with: dart run tool/validate_courses.dart
import 'dart:convert';
import 'dart:io';

import 'package:chesspro/chess/course.dart';
import 'package:chesspro/chess/pgn.dart';
import 'package:chesspro/chess/position.dart';

int _errors = 0;

int _check(String course, List<CourseLine> lines) {
  for (final line in lines) {
    final position = Position();
    for (final step in line.moves) {
      if (position.play(step.san) == null) {
        stderr.writeln('$course "${line.name}": illegal ${step.san}');
        _errors++;
        break;
      }
    }
  }
  return lines.length;
}

void main() {
  final index = jsonDecode(
    File('assets/courses/index.json').readAsStringSync(),
  ) as List<dynamic>;
  for (final meta in index.cast<Map<String, dynamic>>()) {
    final lines = parseLines(
      File('assets/courses/${meta['id']}.pgn').readAsStringSync(),
    );
    final more = File('assets/courses/${meta['id']}.more.pgn');
    if (meta['more'] == true) lines.addAll(parseLines(more.readAsStringSync()));
    stdout.writeln('${meta['id']}: ${_check('${meta['id']}', lines)} lines');
  }

  var rows = 0;
  for (final f in ['a', 'b', 'c', 'd', 'e']) {
    for (final row in File('assets/library/$f.tsv').readAsLinesSync().skip(1)) {
      final cells = row.split('\t');
      _check(cells[1], parseLines(cells[2]));
      rows++;
    }
  }
  stdout.writeln('library: $rows named lines checked, $_errors errors');
  exitCode = _errors == 0 ? 0 : 1;
}
