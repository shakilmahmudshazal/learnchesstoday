// Run with: dart run tool/validate_courses.dart
import 'dart:convert';
import 'dart:io';

import 'package:chesspro/chess/pgn.dart';
import 'package:chesspro/chess/position.dart';

void main() {
  final index = jsonDecode(
    File('assets/courses/index.json').readAsStringSync(),
  ) as List<dynamic>;
  var errors = 0;
  for (final meta in index.cast<Map<String, dynamic>>()) {
    final lines = parseLines(
      File('assets/courses/${meta['id']}.pgn').readAsStringSync(),
    );
    for (final line in lines) {
      final position = Position();
      for (final step in line.moves) {
        if (position.play(step.san) == null) {
          stderr.writeln('${meta['id']} "${line.name}": illegal ${step.san}');
          errors++;
          break;
        }
      }
    }
    if ((meta['essentialCount'] as int) > lines.length) {
      stderr.writeln('${meta['id']}: essentialCount exceeds line count');
      errors++;
    }
    stdout.writeln('${meta['id']}: ${lines.map((l) => l.name).join(', ')}');
  }
  exitCode = errors == 0 ? 0 : 1;
}
