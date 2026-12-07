import '../chess/course.dart';
import '../chess/position.dart';

enum TrainingMode { learn, practice }

enum Attempt { correct, wrong, ignored }

/// One run through one line. No timers or widgets: the UI decides when the
/// opponent replies by calling [playOpponent].
class TrainingSession {
  TrainingSession({
    required this.line,
    required this.userIsWhite,
    required this.mode,
  });

  final CourseLine line;
  final bool userIsWhite;
  final TrainingMode mode;

  final Position _position = Position();
  final List<MoveSquares> _played = [];
  int mistakes = 0;
  int hintLevel = 0;

  int get ply => _played.length;
  Position get position => _position;
  MoveSquares? get lastMove => _played.lastOrNull;
  bool get isComplete => ply >= line.moves.length;
  bool get isUserTurn => !isComplete && _position.whiteToMove == userIsWhite;
  MoveStep? get expected => isComplete ? null : line.moves[ply];

  /// Position after the first [count] moves, for stepping back through a line.
  (Position, MoveSquares?) replay(int count) {
    final p = Position();
    MoveSquares? last;
    for (final step in line.moves.take(count)) {
      last = p.play(step.san);
    }
    return (p, last);
  }

  /// The move to point at: always in learn mode, after two hints in practice.
  MoveSquares? get arrow {
    if (!isUserTurn) return null;
    if (mode == TrainingMode.practice && hintLevel < 2) return null;
    return _position.squaresFor(expected!.san);
  }

  String? get hintSquare => isUserTurn && hintLevel > 0
      ? _position.squaresFor(expected!.san)?.from
      : null;

  void hint() {
    if (isUserTurn && hintLevel < 2) hintLevel++;
  }

  Attempt tryMove(String from, String to) {
    if (!isUserTurn) return Attempt.ignored;
    final wanted = expected!.san;
    final promotion = RegExp(r'=([QRBN])')
        .firstMatch(wanted)?[1]
        ?.toLowerCase();
    final san = _position.sanFor(from, to, promotion: promotion ?? 'q');
    if (san == null) return Attempt.ignored;
    final target = _position.squaresFor(wanted);
    if (target == null || target.from != from || target.to != to) {
      mistakes++;
      return Attempt.wrong;
    }
    _advance();
    return Attempt.correct;
  }

  void playOpponent() {
    if (!isComplete && !isUserTurn) _advance();
  }

  void _advance() {
    final moved = _position.play(expected!.san);
    if (moved == null) {
      throw StateError('Illegal move ${expected!.san} in ${line.id}');
    }
    _played.add(moved);
    hintLevel = 0;
  }
}
