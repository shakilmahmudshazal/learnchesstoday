import 'dart:convert';
import 'dart:io';

import 'package:chesspro/chess/course.dart';
import 'package:chesspro/chess/explain.dart';
import 'package:chesspro/chess/pgn.dart';
import 'package:chesspro/chess/position.dart';
import 'package:chesspro/data/courses.dart';
import 'package:chesspro/data/former_lines.dart';
import 'package:chesspro/data/progress.dart';
import 'package:chesspro/training/session.dart';
import 'package:flutter_test/flutter_test.dart';

String why(String moves) {
  final all = moves.split(' ');
  return explainMove(all, all.length - 1);
}

List<(Map<String, dynamic>, List<CourseLine>)> courses() => [
  for (final meta in (jsonDecode(
    File('assets/courses/index.json').readAsStringSync(),
  ) as List).cast<Map<String, dynamic>>())
    (
      meta,
      [
        ...parseLines(
          File('assets/courses/${meta['id']}.pgn').readAsStringSync(),
        ),
        if (meta['more'] == true)
          ...parseLines(
            File('assets/courses/${meta['id']}.more.pgn').readAsStringSync(),
          ),
      ],
    ),
];

void main() {
  moreLinesTests();
  group('automatic reasons', () {
    test('name what a move does', () {
      expect(why('e4'), 'Takes space in the centre.');
      expect(
        why('e4 e5 Nf3'),
        'Develops the knight and attacks the pawn on e5.',
      );
      expect(why('e4 e5 Nf3 Nc6'), startsWith('Develops the knight and '));
      expect(why('e4 e5 Nf3 Nc6'), contains('defends the pawn on e5'));
      expect(why('d4 d5 c4 e6 Nc3 Nf6 Bg5'), contains('pins the knight on f6'));
      expect(why('e4 d5 exd5 Qxd5'), startsWith('Takes back on d5'));
      expect(why('e4 e5 Bc4 Nc6 Qh5 Nf6 Qxf7#'), 'Checkmate.');
      expect(why('e4 e5 Nf3 Nc6 Bc4 Bc5 O-O'), startsWith('Castles'));
      expect(why('e4 d5 exd5 Qxd5 Nc3'), contains('attacks the queen on d5'));
    });

    test('count material', () {
      expect(why('e4 e5 Nf3 f6 Nxe5'), isNot(contains('ins material')));
      expect(why('e4 e5 Nf3 Qg5 Nxg5'), contains('ins material'));
      expect(why('e4 e5 Qh5 Nc6 Qxe5+'), contains('gives check'));
    });

    test('every move of every coached line gets one', () {
      for (final (_, lines) in courses()) {
        for (final line in lines) {
          final sans = [for (final m in line.moves) m.san];
          for (var i = 0; i < sans.length; i++) {
            expect(explainMove(sans, i), endsWith('.'), reason: line.id);
          }
        }
      }
    });
  });

  group('essential lines', () {
    test('are long and explain every move', () {
      var count = 0;
      for (final (meta, lines) in courses()) {
        for (final line in lines.take(meta['essentialCount'] as int)) {
          count++;
          expect(line.moves.length, greaterThanOrEqualTo(23), reason: line.id);
          for (final move in line.moves) {
            expect(move.note, isNotNull, reason: '${line.id}: ${move.san}');
          }
          expect(line.moves.last.note, contains('plan'), reason: line.id);
        }
      }
      expect(count, 28);
    });

    test('keep the id each one had before it was extended', () {
      final ids = {
        for (final (_, lines) in courses()) ...lines.map((l) => l.id),
      };
      expect(formerLineIds, hasLength(30));
      for (final MapEntry(:key, :value) in formerLineIds.entries) {
        expect(ids, contains(key));
        expect(key, startsWith('$value '));
        final position = Position();
        for (final san in value.split(' ')) {
          expect(position.play(san), isNotNull);
        }
      }
    });
  });

  group('progress on an extended line', () {
    final MapEntry(key: id, value: former) = formerLineIds.entries.first;
    final old = CourseProgress(
      lines: {former: const LineProgress(learned: true, practiced: 4)},
    );
    final seen = former.split(' ').length;

    test('is carried over, with the new moves marked', () {
      expect(old.line(id).learned, isTrue);
      expect(old.line(id).practiced, 4);
      expect(old.newFrom(id), seen);
      expect(CourseProgress.decode(old.encode()).newFrom(id), seen);
    });

    test('is no longer new once trained at full length', () {
      final next = old.completed(
        id,
        learning: false,
        success: true,
        mistakes: 0,
        now: DateTime(2026, 12, 9),
      );
      expect(next.line(id).practiced, 5);
      expect(next.newFrom(id), isNull);
      expect(old.merge(next).newFrom(id), isNull);
    });

    test('shows only the moves not seen before', () {
      final line = CourseLine(
        name: 'x',
        moves: [for (final san in id.split(' ')) MoveStep(san)],
      );
      TrainingSession at(int ply) => TrainingSession(
        line: line,
        userIsWhite: ply.isEven,
        mode: TrainingMode.practice,
        startPly: ply,
        newFrom: seen,
      );
      expect(at(seen - 1).arrow, isNull);
      expect(at(seen).arrow, isNotNull);
    });
  });
}

void moreLinesTests() {
  test(
    'extra lines come after the essentials and are fully explained',
    () async {
      final index = (jsonDecode(
        File('assets/courses/index.json').readAsStringSync(),
      ) as List).cast<Map<String, dynamic>>();
      for (final meta in index.where((m) => m['more'] == true)) {
        final base = parseLines(
          File('assets/courses/${meta['id']}.pgn').readAsStringSync(),
        );
        final course = buildCourse(
          meta,
          File('assets/courses/${meta['id']}.pgn').readAsStringSync(),
          File('assets/courses/${meta['id']}.more.pgn').readAsStringSync(),
        );
        expect(course.lines.length, greaterThan(base.length));
        for (var i = 0; i < base.length; i++) {
          expect(course.lines[i].id, base[i].id, reason: 'essentials first');
        }
        for (final line in course.lines) {
          expect(line.moves.length, greaterThanOrEqualTo(18), reason: line.id);
          for (final move in line.moves) {
            expect(move.note, isNotNull, reason: '${line.id}: ${move.san}');
          }
        }
      }
    },
  );
}
