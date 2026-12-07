import 'package:chesspro/engine/engine.dart';
import 'package:chesspro/training/engine_review.dart';
import 'package:flutter_test/flutter_test.dart' hide Evaluation;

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

void main() {
  test('reads exact scores only', () {
    expect(parseInfo('info depth 9 score cp -34 nodes 5 pv e2e4')!.cp, -34);
    expect(parseInfo('info depth 9 score mate 3 pv a1a2')!.mate, 3);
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
    expect(review.quality(2, 'g2g4'), MoveQuality.blunder);
    expect(review.quality(3, 'd8h4'), MoveQuality.best);
    expect(review.slips(white: true), [2]);
    expect(review.slips(white: false), isEmpty);
    expect(
      review.accuracy(white: false),
      greaterThan(review.accuracy(white: true)),
    );
  });

  test('analysis can be stopped', () {
    expect(
      reviewGame(FakeEngine(const []), ['e4'], cancelled: () => true),
      throwsA(isA<ReviewCancelled>()),
    );
  });
}
