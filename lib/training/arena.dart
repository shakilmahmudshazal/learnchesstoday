import 'dart:math';

import '../chess/course.dart';
import '../chess/position.dart';

/// Stay in the book for as long as possible: the opponent picks any reply the
/// course knows, and any move the course knows is accepted from you.
class ArenaGame {
  ArenaGame(this.lines, {required this.userIsWhite, Random? random})
    : _random = random ?? Random(),
      _alive = lines.toList();

  final List<CourseLine> lines;
  final bool userIsWhite;
  final Random _random;
  List<CourseLine> _alive;

  final Position position = Position();
  MoveSquares? lastMove;
  int ply = 0;
  int score = 0;
  bool lost = false;

  Set<String> get bookMoves => {
    for (final l in _alive)
      if (l.moves.length > ply) l.moves[ply].san,
  };

  bool get isOver => lost || bookMoves.isEmpty;
  bool get isUserTurn => !isOver && position.whiteToMove == userIsWhite;

  bool tryMove(String from, String to) {
    if (!isUserTurn) return false;
    for (final san in bookMoves) {
      final squares = position.squaresFor(san);
      if (squares != null && squares.from == from && squares.to == to) {
        _play(san);
        score++;
        return true;
      }
    }
    if (position.sanFor(from, to) != null) lost = true;
    return false;
  }

  void playOpponent() {
    if (isOver || isUserTurn) return;
    final options = bookMoves.toList();
    _play(options[_random.nextInt(options.length)]);
  }

  void _play(String san) {
    lastMove = position.play(san);
    _alive = _alive
        .where((l) => l.moves.length > ply && l.moves[ply].san == san)
        .toList();
    ply++;
  }
}
