import 'dart:math';

import '../chess/position.dart';
import '../engine/engine.dart';

/// Best first.
enum MoveQuality {
  brilliant,
  great,
  best,
  excellent,
  good,
  book,
  inaccuracy,
  mistake,
  miss,
  blunder,
}

/// A position's score from White's point of view.
class Score {
  const Score({this.cp, this.mate, this.best, this.secondCp, this.secondMate});

  final int? cp;

  /// Positive when White mates. Zero marks a delivered mate, with [cp] giving
  /// the winner: positive for White.
  final int? mate;
  final String? best;
  final int? secondCp, secondMate;

  /// The score had the second best move been played instead.
  Score? get second => secondCp == null && secondMate == null
      ? null
      : Score(cp: secondCp, mate: secondMate);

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

  List<Object?> toJson() => [cp, mate, best, secondCp, secondMate];

  factory Score.fromJson(List<dynamic> j) => Score(
    cp: (j[0] as num?)?.toInt(),
    mate: (j[1] as num?)?.toInt(),
    best: j[2] as String?,
    secondCp: (j[3] as num?)?.toInt(),
    secondMate: (j[4] as num?)?.toInt(),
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

  /// This app's estimate from 0 to 100; other sites calculate it differently.
  /// [from] and [to] limit the estimate to part of the game.
  double accuracy({required bool white, int from = 0, int? to}) {
    var total = 0.0;
    var count = 0;
    for (var i = from; i < min(to ?? plies, plies); i++) {
      if (i.isEven != white) continue;
      total += (103.1668 * exp(-0.04354 * loss(i)) - 3.1669).clamp(0, 100);
      count++;
    }
    return count == 0 ? 100 : total / count;
  }

  /// The winning chance of whoever moves at [ply], in the position [at].
  double chanceFor(int ply, Score at) =>
      ply.isEven ? at.winning : 100 - at.winning;

  /// Plies where one side lost more than [threshold] points.
  List<int> slips({required bool white, double threshold = 10}) => [
    for (var i = white ? 0 : 1; i < plies; i += 2)
      if (loss(i) > threshold) i,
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
          secondCp: e.secondCp == null ? null : e.secondCp! * sign,
          secondMate: e.secondMate == null ? null : e.secondMate! * sign,
        ),
      );
    }
    onProgress?.call(scores.length, sans.length + 1);
    if (next >= sans.length || position.play(sans[next]) == null) break;
    next++;
  }
  return GameReview(scores);
}
