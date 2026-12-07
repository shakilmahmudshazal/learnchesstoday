import 'package:chesspro/chess/slides.dart';

import 'dart:convert';
import 'dart:io';

import 'package:chesspro/chess/course.dart';
import 'package:chesspro/chess/pgn.dart';
import 'package:chesspro/chess/position.dart';
import 'package:chesspro/data/courses.dart';
import 'package:chesspro/data/progress.dart';
import 'package:chesspro/training/session.dart';
import 'package:flutter_test/flutter_test.dart';

Position after(String moves) {
  final p = Position();
  for (final san in moves.split(' ')) {
    expect(p.play(san), isNotNull, reason: san);
  }
  return p;
}

void main() {
  group('piece movement', () {
    List<(String, String)> moved(List<String> before, String san) {
      final position = Position();
      for (final s in before) {
        position.play(s);
      }
      Map<String, BoardPiece> pieces() => {
        for (final f in 'abcdefgh'.split(''))
          for (var r = 1; r <= 8; r++) '$f$r': ?position.pieceAt('$f$r'),
      };
      final from = pieces();
      expect(position.play(san), isNotNull);
      return [for (final s in slidesBetween(from, pieces())) (s.from, s.to)];
    }

    test('follows a move, a capture and castling', () {
      expect(moved([], 'e4'), [('e2', 'e4')]);
      expect(moved(['e4', 'd5'], 'exd5'), [('e4', 'd5')]);
      expect(moved(['e4', 'e5', 'Nf3', 'Nc6', 'Bc4', 'Bc5'], 'O-O').toSet(), {
        ('e1', 'g1'),
        ('h1', 'f1'),
      });
    });

    test('stays still for a jump across many moves', () {
      final later = Position();
      for (final s in ['e4', 'e5', 'Nf3', 'Nc6', 'Bc4']) {
        later.play(s);
      }
      final start = Position();
      Map<String, BoardPiece> pieces(Position p) => {
        for (final f in 'abcdefgh'.split(''))
          for (var r = 1; r <= 8; r++) '$f$r': ?p.pieceAt('$f$r'),
      };
      expect(slidesBetween(pieces(start), pieces(later)), isEmpty);
    });
  });

  group('rules', () {
    test('castling moves the rook', () {
      final p = after('e4 e5 Nf3 Nc6 Bc4 Bc5 O-O');
      expect(p.pieceAt('f1')?.type, 'r');
      expect(p.pieceAt('g1')?.type, 'k');
    });

    test('en passant removes the pawn', () {
      final p = after('e4 a6 e5 d5 exd6');
      expect(p.pieceAt('d5'), isNull);
    });

    test('promotion honours the chosen piece', () {
      final p = after('h4 g5 hxg5 Nf6 gxf6 Bg7 fxe7 d6');
      expect(p.sanFor('e7', 'd8', promotion: 'n'), startsWith('exd8=N'));
    });

    test('illegal moves are rejected', () {
      expect(Position().play('e5'), isNull);
      expect(Position().sanFor('e2', 'e5'), isNull);
    });
  });

  group('pgn', () {
    test('variations become separate lines, main line first', () {
      final lines = parseLines(
        '1. e4 e5 (1... c5 {[name: Sicilian]} 2. Nf3) 2. Nc3',
      );
      expect(lines.map((l) => l.id), ['e4 e5 Nc3', 'e4 c5 Nf3']);
      expect(lines.map((l) => l.name), ['Main line', 'Sicilian']);
    });

    test('unbalanced brackets are an error', () {
      expect(() => parseLines('1. e4 (1. d4'), throwsFormatException);
      expect(() => parseLines('1. e4 )'), throwsFormatException);
    });

    test('every shipped line is legal and long enough', () {
      final index = jsonDecode(
        File('assets/courses/index.json').readAsStringSync(),
      ) as List;
      for (final meta in index.cast<Map<String, dynamic>>()) {
        final course = buildCourse(
          meta,
          File('assets/courses/${meta['id']}.pgn').readAsStringSync(),
        );
        expect(
          course.lines.length,
          greaterThanOrEqualTo(course.essentialCount),
        );
        for (final line in course.lines) {
          after(line.moves.map((m) => m.san).join(' '));
        }
      }
    });
  });

  group('session', () {
    final line = parseLines('1. e4 e5 2. Nf3').single;

    test('wrong moves count but do not advance', () {
      final s = TrainingSession(
        line: line,
        userIsWhite: true,
        mode: TrainingMode.practice,
      );
      expect(s.arrow, isNull);
      expect(s.tryMove('d2', 'd4'), Attempt.wrong);
      expect(s.tryMove('e2', 'e5'), Attempt.ignored);
      expect((s.mistakes, s.ply), (1, 0));
      s.hint();
      expect(s.hintSquare, 'e2');
      s.hint();
      expect(s.arrow, (from: 'e2', to: 'e4'));
      expect(s.tryMove('e2', 'e4'), Attempt.correct);
      expect(s.hintLevel, 0);
      s.playOpponent();
      expect(s.tryMove('g1', 'f3'), Attempt.correct);
      expect(s.isComplete, isTrue);
    });

    test('black waits for the opponent first', () {
      final s = TrainingSession(
        line: line,
        userIsWhite: false,
        mode: TrainingMode.learn,
      );
      expect(s.isUserTurn, isFalse);
      s.playOpponent();
      expect(s.arrow, (from: 'e7', to: 'e5'));
    });
  });

  test('progress survives encoding', () {
    final now = DateTime.utc(2026, 1, 1);
    final p = const CourseProgress(depth: Depth.essentials)
        .completed('e4', learning: true, success: true, mistakes: 1, now: now)
        .completed('e4', learning: false, success: true, mistakes: 2, now: now);
    final back = CourseProgress.decode(p.encode());
    expect(back.depth, Depth.essentials);
    expect(back.line('e4').learned, isTrue);
    expect((back.line('e4').practiced, back.line('e4').mistakes), (1, 3));
    expect(back.line('e4').due!.isAfter(now), isTrue);
  });
}
