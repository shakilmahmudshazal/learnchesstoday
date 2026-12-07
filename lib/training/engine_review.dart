import 'dart:math';

import '../chess/position.dart';
import '../engine/engine.dart';

enum MoveQuality { good, best, inaccuracy, mistake, blunder }

/// A position's score from White's point of view.
class Score {
  const Score({this.cp, this.mate, this.best});

  final int? cp;

  /// Positive when White mates. Zero marks a delivered mate, with [cp] giving
  /// the winner: positive for White.
  final int? mate;
  final String? best;

  /// White's winning chance from 0 to 100.
  double get winning {
    final m = mate;
    if (m != null) return (m != 0 ? m > 0 : (cp ?? 0) > 0) ? 100 : 0;
    return 100 / (1 + exp(-0.00368208 * (cp ?? 0)));
  }

  String get label {
    final m = mate;
    if (m == 0) return (cp ?? 0) > 0 ? '1-0' : '0-1';
    if (m != null) return '${m > 0 ? '+' : '-'}M${m.abs()}';
    final pawns = (cp ?? 0) / 100;
    return '${pawns > 0 ? '+' : ''}${pawns.toStringAsFixed(1)}';
  }

  List<Object?> toJson() => [cp, mate, best];

  factory Score.fromJson(List<dynamic> j) => Score(
    cp: (j[0] as num?)?.toInt(),
    mate: (j[1] as num?)?.toInt(),
    best: j[2] as String?,
  );
}

/// Engine scores for every position of a game, and what they say about moves.
class GameReview {
  GameReview(this.scores);

  /// One more than the number of moves: the position before each, then the end.
  final List<Score> scores;

  int get plies => scores.length - 1;

  /// Winning chance, in points, given away by the move at [ply] (from zero).
  double loss(int ply) {
    final change = scores[ply + 1].winning - scores[ply].winning;
    final lost = ply.isEven ? -change : change;
    return max(0, lost);
  }

  MoveQuality quality(int ply, String playedUci) {
    if (scores[ply].best == playedUci) return MoveQuality.best;
    final lost = loss(ply);
    if (lost >= 30) return MoveQuality.blunder;
    if (lost >= 20) return MoveQuality.mistake;
    if (lost >= 10) return MoveQuality.inaccuracy;
    return MoveQuality.good;
  }

  /// This app's estimate from 0 to 100; other sites calculate it differently.
  double accuracy({required bool white}) {
    var total = 0.0;
    var count = 0;
    for (var i = white ? 0 : 1; i < plies; i += 2) {
      total += (103.1668 * exp(-0.04354 * loss(i)) - 3.1669).clamp(0, 100);
      count++;
    }
    return count == 0 ? 100 : total / count;
  }

  /// Plies where one side lost at least [threshold] points.
  List<int> slips({required bool white, double threshold = 20}) => [
    for (var i = white ? 0 : 1; i < plies; i += 2)
      if (loss(i) >= threshold) i,
  ];
}

/// Thrown when the user stops an analysis.
class ReviewCancelled implements Exception {
  const ReviewCancelled();
}

/// Runs [engine] over every position reached by [sans].
Future<GameReview> reviewGame(
  Engine engine,
  List<String> sans, {
  int depth = 12,
  void Function(int done, int total)? onProgress,
  bool Function()? cancelled,
}) async {
  final position = Position();
  final scores = <Score>[];
  var next = 0;
  while (true) {
    if (cancelled?.call() ?? false) throw const ReviewCancelled();
    final white = position.whiteToMove;
    if (position.isCheckmate) {
      scores.add(Score(mate: 0, cp: white ? -1 : 1));
    } else if (position.isDraw) {
      scores.add(const Score(cp: 0));
    } else {
      final e = await engine.evaluate(position.fen, depth: depth);
      final sign = white ? 1 : -1;
      scores.add(
        Score(
          cp: e.cp == null ? null : e.cp! * sign,
          mate: e.mate == null ? null : e.mate! * sign,
          best: e.best,
        ),
      );
    }
    onProgress?.call(scores.length, sans.length + 1);
    if (next >= sans.length || position.play(sans[next]) == null) break;
    next++;
  }
  return GameReview(scores);
}
