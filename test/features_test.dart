import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:chesspro/chess/course.dart';
import 'package:chesspro/chess/pgn.dart';
import 'package:chesspro/data/catalog.dart';
import 'package:chesspro/data/courses.dart';
import 'package:chesspro/data/library.dart';
import 'package:chesspro/data/progress.dart';
import 'package:chesspro/features/catalog/filters.dart';
import 'package:chesspro/features/creator/creator_screen.dart';
import 'package:chesspro/features/review/review_screen.dart';
import 'package:chesspro/core/providers.dart';
import 'package:chesspro/training/arena.dart';
import 'package:chesspro/training/modes.dart';
import 'package:chesspro/training/session.dart';
import 'package:flutter_test/flutter_test.dart';

Course course(String pgn, {String id = 'c', bool white = true}) => Course(
  id: id,
  title: 'Test opening',
  playsWhite: white,
  level: '',
  summary: '',
  intro: '',
  essentialCount: 1,
  lines: parseLines(pgn),
);

final now = DateTime.utc(2026, 3, 10, 12);

CourseProgress learn(CourseProgress p, String line, {bool success = true}) =>
    p.completed(line, learning: true, success: success, mistakes: 0, now: now);

void main() {
  group('library', () {
    final library = OpeningLibrary.parse([
      for (final f in ['a', 'b', 'c', 'd', 'e'])
        File('assets/library/$f.tsv').readAsStringSync(),
    ]);

    test('groups every family and keeps ids unique', () {
      expect(library.courses.length, greaterThan(110));
      final ids = library.courses.map((c) => c.id).toList();
      expect(ids.toSet().length, ids.length);
      for (final c in library.courses) {
        expect(c.lines, isNotEmpty, reason: c.title);
      }
    });

    test('every named line is covered by a training line', () {
      for (final name in {'French Defense', 'Italian Game'}) {
        final c = library.courses.firstWhere((c) => c.title == name);
        final ids = c.lines.map((l) => '${l.id} ').toList();
        for (final e in library.names.entries) {
          if (e.value.split(':').first != name) continue;
          expect(
            ids.any((id) => id.startsWith('${e.key} ')),
            isTrue,
            reason: e.value,
          );
        }
      }
    });

    test('each opening appears once, with a level', () {
      final index = jsonDecode(
        File('assets/courses/index.json').readAsStringSync(),
      ) as List;
      final guided = [
        for (final meta in index.cast<Map<String, dynamic>>())
          buildCourse(
            meta,
            File('assets/courses/${meta['id']}.pgn').readAsStringSync(),
          ),
      ];
      final all = mergeCatalog(guided, library.courses);
      final titles = all.map((c) => c.title).toList();
      expect(titles.toSet().length, titles.length);
      expect(titles.where((t) => t.contains(', with')), isEmpty);
      expect(titles, isNot(contains("King's Gambit Accepted")));
      expect(all.every((c) => levels.contains(c.level)), isTrue);
      for (final c in all) {
        final ids = c.lines.map((l) => l.id).toList();
        expect(ids.toSet().length, ids.length, reason: c.title);
      }
      expect(all.first.id, 'italian');
      expect(all.first.lines.length, greaterThan(50));
      expect(all.first.lines.first.name, 'Giuoco Piano');
      stdout.writeln(
        'catalog: ${all.length} courses, '
        '${all.fold(0, (n, c) => n + c.lines.length)} lines',
      );
    });

    test('defences are trained as Black', () {
      expect(
        library.courses
            .firstWhere((c) => c.title == 'Sicilian Defense')
            .playsWhite,
        isFalse,
      );
    });
  });

  group('user PGN', () {
    test('recorded lines merge into one course', () {
      var pgn = addLine('', ['e4', 'e5', 'Nf3']);
      pgn = addLine(pgn, ['e4', 'c5']);
      expect(parseUserPgn(pgn).map((l) => l.id), ['e4 e5 Nf3', 'e4 c5']);
    });

    test('accepts exported annotations', () {
      final lines = parseUserPgn(
        '[Event "x"]\n\n1. e4! {[%eval 0.3] Good.} e5 2. Nf3 Nc6 '
        r'3. Bc4 $1 Bc5 4. 0-0 *',
      );
      expect(lines.single.moves.first.note, 'Good.');
      expect(lines.single.moves.last.san, 'O-O');
    });

    test('rejects illegal, empty and oversized input', () {
      expect(() => parseUserPgn('1. e5'), throwsFormatException);
      expect(() => parseUserPgn('  '), throwsFormatException);
      expect(() => parseUserPgn('e4 ' * 20000), throwsFormatException);
      expect(
        () => parseUserPgn('Nf3 Nf6 Ng1 Ng8 ' * 30),
        throwsFormatException,
      );
    });
  });

  group('spaced repetition', () {
    test('a learned line comes due later, and sooner after a failure', () {
      final p = learn(const CourseProgress(), 'e4');
      expect(p.line('e4').isDue(now), isFalse);
      expect(p.line('e4').isDue(now.add(const Duration(days: 60))), isTrue);
      DateTime next(bool success) => p
          .completed(
            'e4',
            learning: false,
            success: success,
            mistakes: success ? 0 : 1,
            now: p.line('e4').due!,
          )
          .line('e4')
          .due!;
      expect(next(false).isBefore(next(true)), isTrue);
    });

    test('failing an unlearned line does not learn it', () {
      final p = learn(const CourseProgress(), 'e4', success: false);
      expect(p.line('e4').learned, isFalse);
    });

    test('review queue holds only due, learned lines', () {
      final c = course('1. e4 e5 (1... c5) *');
      final data = UserData({
        'c': learn(const CourseProgress(), 'e4 e5'),
      }, const Stats());
      expect(dueLines([c], data, now), isEmpty);
      final later = now.add(const Duration(days: 90));
      expect(dueLines([c], data, later).single.line.id, 'e4 e5');
    });

    test('merging keeps the newer review and everything learned', () {
      final old = learn(const CourseProgress(), 'a');
      final newer = learn(const CourseProgress(bestDrill: 4), 'b');
      final merged = old.merge(newer);
      expect(merged.line('a').learned && merged.line('b').learned, isTrue);
      expect(merged.bestDrill, 4);
      final relearned = old.completed(
        'a',
        learning: false,
        success: true,
        mistakes: 0,
        now: now.add(const Duration(days: 5)),
      );
      expect(old.merge(relearned).line('a').due, relearned.line('a').due);
      expect(relearned.merge(old).line('a').due, relearned.line('a').due);
    });
  });

  test('streak counts consecutive days and resets after a gap', () {
    final day = DateTime(2026, 3, 31, 23);
    var s = const Stats().earn(10, day);
    s = s.earn(5, day);
    expect((s.xp, s.streak), (15, 1));
    s = s.earn(1, DateTime(2026, 4, 1, 1));
    expect(s.streak, 2);
    expect(s.currentStreak(DateTime(2026, 4, 3)), 0);
    expect(s.earn(1, DateTime(2026, 4, 5)).streak, 1);
  });

  group('modes', () {
    test('drill ends on the first mistake and shows the answer', () {
      final s = TrainingSession(
        line: course('1. e4 *').lines.single,
        userIsWhite: true,
        mode: TrainingMode.drill,
      );
      expect(s.tryMove('d2', 'd4'), Attempt.wrong);
      expect(s.failed && s.isComplete, isTrue);
      expect(s.arrow, (from: 'e2', to: 'e4'));
    });

    test('a puzzle starts mid-line and asks for one move', () {
      final line = course('1. e4 e5 2. Nf3 Nc6 3. Bb5 *').lines.single;
      expect(puzzlePlies(line, white: true), [2, 4]);
      expect(puzzlePlies(line, white: false), [3]);
      final s = TrainingSession(
        line: line,
        userIsWhite: true,
        mode: TrainingMode.puzzle,
        startPly: 2,
        endPly: 3,
      );
      expect(s.isUserTurn, isTrue);
      expect(s.tryMove('g1', 'f3'), Attempt.correct);
      expect(s.isComplete, isTrue);
    });

    test('unlock needs never exceed the course size', () {
      expect(CourseMode.arena.required(2), 2);
      expect(CourseMode.arena.required(20), 5);
      expect(CourseMode.learn.required(20), 0);
    });

    test('arena accepts any book move and ends outside the book', () {
      final lines = course('1. e4 e5 (1... c5 2. Nf3) 2. Nc3 *').lines;
      final game = ArenaGame(lines, userIsWhite: true, random: Random(1));
      expect(game.tryMove('e2', 'e4'), isTrue);
      game.playOpponent();
      final reply = game.bookMoves.single;
      expect(reply, anyOf('Nc3', 'Nf3'));
      expect(game.tryMove('a2', 'a3'), isFalse);
      expect(game.lost, isTrue);
      expect(game.score, 1);
    });
  });

  test('courses filter by text, side and moves', () {
    final a = course('1. e4 e5 *', id: 'a');
    final b = course('1. d4 d5 *', id: 'b', white: false);
    expect(filterCourses([a, b], moves: ['d4']).single.id, 'b');
    expect(filterCourses([a, b], white: true).single.id, 'a');
    expect(filterCourses([a, b], query: 'nothing'), isEmpty);
  });
}
