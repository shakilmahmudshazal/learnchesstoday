import 'dart:async';

import 'package:chesspro/chess/position.dart';
import 'package:chesspro/core/providers.dart';
import 'package:chesspro/data/chesscom.dart';
import 'package:chesspro/engine/engine.dart';
import 'package:chesspro/features/games/review_controller.dart';
import 'package:chesspro/training/engine_review.dart';
import 'package:chesspro/training/move_grades.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart' hide Evaluation;
import 'package:shared_preferences/shared_preferences.dart';

/// Answers with prepared scores, in order.
class FakeEngine implements Engine {
  FakeEngine(this.answers);
  final List<Evaluation> answers;
  final fens = <String>[];

  @override
  Future<Evaluation> evaluate(String fen, {required int depth}) async {
    fens.add(fen);
    return answers[fens.length - 1];
  }

  @override
  void dispose() {}
}

/// Never answers until disposed, like a search in progress.
class SlowEngine implements Engine {
  final _answer = Completer<Evaluation>();

  @override
  Future<Evaluation> evaluate(String fen, {required int depth}) =>
      _answer.future;

  @override
  void dispose() {
    if (!_answer.isCompleted) {
      _answer.completeError(const EngineFailure('The engine stopped.'));
    }
  }
}

const game = ImportedGame(
  url: 'new',
  ended: 0,
  white: true,
  score: 1,
  opponent: 'someone',
  rating: 1000,
  opponentRating: 1000,
  speed: 'blitz',
  moves: 'e4 e5',
);

void main() {
  test('clearing the data stops analysis and forgets reviews', () async {
    SharedPreferences.setMockInitialValues({
      'reviews2': '{"old":[[0,null,null,null,null]]}',
    });
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        engineFactoryProvider.overrideWithValue(SlowEngine.new),
      ],
    );
    addTearDown(container.dispose);
    container.listen(reviewProvider, (_, _) {});

    final run = container.read(reviewProvider.notifier).analyse([game]);
    expect(container.read(reviewProvider).running, game.url);

    await prefs.remove('reviews2');
    container.read(dataEpochProvider.notifier).bump();
    expect(container.read(reviewProvider).reviews, isEmpty);
    expect(container.read(reviewProvider).running, isNull);
    await run;
    expect(prefs.getString('reviews2'), isNull);
  });

  test('reads exact scores only', () {
    expect(parseInfo('info depth 9 score cp -34 nodes 5 pv e2e4')!.cp, -34);
    expect(parseInfo('info depth 9 score mate 3 pv a1a2')!.mate, 3);
    expect(parseInfo('info multipv 2 score cp 1 pv a1a2')!.rank, 2);
    expect(parseInfo('info depth 9 score cp 20 lowerbound'), isNull);
    expect(parseInfo('info string NNUE'), isNull);
    expect(parseInfo('bestmove e2e4'), isNull);
  });

  test("scores are turned to White's view and slips are graded", () async {
    // Fool's mate. The engine reports from the side to move.
    final engine = FakeEngine(const [
      Evaluation(cp: 20, best: 'e2e4'),
      Evaluation(cp: 60, best: 'e7e5'), // after f3
      Evaluation(cp: -60, best: 'd2d4'), // after e5
      Evaluation(mate: 1, best: 'd8h4'), // after g4
    ]);
    final review = await reviewGame(engine, ['f3', 'e5', 'g4', 'Qh4']);
    expect(engine.fens.length, 4, reason: 'no search after mate');
    expect(review.scores.map((s) => s.label), [
      '+0.2',
      '-0.6',
      '-0.6',
      '-M1',
      '0-1',
    ]);
    final moves = gradeMoves(review, ['f3', 'e5', 'g4', 'Qh4']);
    expect(moves[2].quality, MoveQuality.blunder);
    expect(moves[2].bestSan, 'd4');
    expect(moves[3].quality, MoveQuality.best);
    expect(countQualities(moves, white: true)[MoveQuality.blunder], 1);
    expect(review.slips(white: true), [2]);
    expect(review.slips(white: false), isEmpty);
    expect(
      review.accuracy(white: false),
      greaterThan(review.accuracy(white: true)),
    );
  });

  test('grades book, great, missed and brilliant moves', () {
    Score s(int cp, [String? best, int? second]) =>
        Score(cp: cp, best: best, secondCp: second);

    final opening = gradeMoves(
      GameReview([s(20, 'e2e4'), s(20, 'e7e5'), s(20)]),
      ['e4', 'e5'],
      bookPlies: 1,
    );
    expect(opening.map((m) => m.quality), [MoveQuality.book, MoveQuality.best]);

    // Only one move holds; then a gift is not taken.
    final moves = gradeMoves(
      GameReview([s(0, 'e2e4', -400), s(0, 'c7c5'), s(180, 'g1f3'), s(0)]),
      ['e4', 'e5', 'a3'],
    );
    expect(moves.map((m) => m.quality), [
      MoveQuality.great,
      MoveQuality.mistake,
      MoveQuality.miss,
    ]);

    // A bishop given up on f7 that the engine approves of.
    const sans = ['e4', 'e5', 'Bc4', 'Nc6', 'Bxf7'];
    final sacrifice = gradeMoves(
      GameReview([for (var i = 0; i < 4; i++) s(20), s(100, 'c4f7'), s(100)]),
      sans,
    );
    expect(sacrifice.last.quality, MoveQuality.brilliant);
  });

  test('knows what a capture would win', () {
    final position = Position();
    for (final san in ['e4', 'd5']) {
      position.play(san);
    }
    // Pawn takes pawn, queen takes back: nothing gained.
    expect(position.exchangeGain('d5'), 0);
    position.play('exd5');
    position.play('Qxd5');
    position.play('Nc3');
    position.play('Qxg2');
    expect(position.exchangeGain('g2'), 9);
  });

  test('analysis can be stopped', () {
    expect(
      reviewGame(FakeEngine(const []), ['e4'], cancelled: () => true),
      throwsA(isA<ReviewCancelled>()),
    );
  });
}
