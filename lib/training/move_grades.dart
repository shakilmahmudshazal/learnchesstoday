import 'dart:math';

import '../chess/position.dart';
import 'engine_review.dart';

/// What is known about one move of a reviewed game.
class MoveInfo {
  const MoveInfo({
    required this.quality,
    required this.to,
    required this.material,
    this.bestSan,
  });

  final MoveQuality quality;

  /// Where the piece landed.
  final String to;

  /// Pieces left on the board after the move, to find the endgame.
  final int material;

  /// The engine's choice instead, when it differs from the move played.
  final String? bestSan;
}

final _cache = Expando<List<MoveInfo>>();

/// Grades every move of [sans]. The first [bookPlies] are known theory.
/// The grading is this app's own and will not always match other sites.
List<MoveInfo> gradeMoves(
  GameReview review,
  List<String> sans, {
  int bookPlies = 0,
}) => _cache[review] ??= _grade(review, sans, bookPlies);

List<MoveInfo> _grade(GameReview review, List<String> sans, int bookPlies) {
  final position = Position();
  final moves = <MoveInfo>[];
  String? captureSquare;
  for (var ply = 0; ply < min(sans.length, review.plies); ply++) {
    final squares = position.squaresFor(sans[ply]);
    if (squares == null) break;
    final (:from, :to) = squares;
    final score = review.scores[ply];
    final promotion = RegExp(r'=([QRBN])').firstMatch(sans[ply])?[1];
    final uci = '$from$to${promotion?.toLowerCase() ?? ''}';
    final isBest = score.best == uci;
    final bestSan = isBest || score.best == null
        ? null
        : position.sanFor(
            score.best!.substring(0, 2),
            score.best!.substring(2, 4),
            promotion: score.best!.length > 4 ? score.best![4] : 'q',
          );

    final piece = position.pieceAt(from)!.type;
    final taken = position.valueAt(to);
    final recapture = to == captureSquare;
    captureSquare = taken > 0 ? to : null;
    position.play(sans[ply]);
    // A piece offered for less than it is worth.
    final sacrifice =
        piece != 'p' && piece != 'k' && position.exchangeGain(to) - taken >= 2;

    final loss = review.loss(ply);
    final before = review.chanceFor(ply, score);
    final after = review.chanceFor(ply, review.scores[ply + 1]);
    final second = score.second;

    MoveQuality quality() {
      if (ply < bookPlies) return MoveQuality.book;
      if ((isBest || loss <= 2) && sacrifice && after >= 45 && before <= 97) {
        return MoveQuality.brilliant;
      }
      // The only move that holds the position up.
      if (isBest &&
          !recapture &&
          second != null &&
          after >= 35 &&
          before - review.chanceFor(ply, second) >= 20) {
        return MoveQuality.great;
      }
      if (isBest) return MoveQuality.best;
      if (loss <= 2) return MoveQuality.excellent;
      if (loss <= 5) return MoveQuality.good;
      if (loss <= 10) return MoveQuality.inaccuracy;
      // The opponent slipped and the chance was handed back.
      if (ply > 0 &&
          review.loss(ply - 1) > 10 &&
          after >= review.chanceFor(ply, review.scores[ply - 1]) - 5) {
        return MoveQuality.miss;
      }
      return loss <= 20 ? MoveQuality.mistake : MoveQuality.blunder;
    }

    moves.add(
      MoveInfo(
        quality: quality(),
        to: to,
        material: position.pieceMaterial,
        bestSan: bestSan,
      ),
    );
  }
  return moves;
}

/// How many moves of each kind one side made.
Map<MoveQuality, int> countQualities(
  List<MoveInfo> moves, {
  required bool white,
}) {
  final counts = {for (final q in MoveQuality.values) q: 0};
  for (var i = white ? 0 : 1; i < moves.length; i += 2) {
    counts[moves[i].quality] = counts[moves[i].quality]! + 1;
  }
  return counts;
}

/// First plies of the middlegame and the endgame.
({int middlegame, int endgame}) phaseStarts(List<MoveInfo> moves) {
  final middlegame = min(20, moves.length);
  var endgame = middlegame;
  while (endgame < moves.length && moves[endgame].material > 26) {
    endgame++;
  }
  return (middlegame: middlegame, endgame: endgame);
}
