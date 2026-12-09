import '../chess/course.dart';
import '../chess/position.dart';

enum TrainingMode { learn, practice, drill, time, puzzle }

enum Attempt { correct, wrong, ignored }

/// One run through one line. No timers or widgets: the UI decides when the
/// opponent replies by calling [playOpponent].
class TrainingSession {
  TrainingSession({
    required this.line,
    required this.userIsWhite,
    required this.mode,
    int startPly = 0,
    int? endPly,
    this.newFrom,
  }) : endPly = endPly ?? line.moves.length {
    while (ply < startPly) {
      _advance();
    }
  }

  final CourseLine line;
  final bool userIsWhite;
  final TrainingMode mode;
  final int endPly;

  /// Moves from this ply on are new to the learner, so they are shown.
  final int? newFrom;

  final Position _position = Position();
  final List<MoveSquares> _played = [];
  int mistakes = 0;
  int hints = 0;
  int hintLevel = 0;
  bool failed = false;

  int get ply => _played.length;
  Position get position => _position;
  MoveSquares? get lastMove => _played.lastOrNull;
  bool get isComplete => failed || ply >= endPly;
  bool get isUserTurn => !isComplete && _position.whiteToMove == userIsWhite;
  MoveStep? get expected => ply >= line.moves.length ? null : line.moves[ply];
  bool get hintsAllowed => mode == TrainingMode.practice;

  /// Whether the next move is shown rather than asked for.
  bool get guided =>
      mode == TrainingMode.learn || (newFrom != null && ply >= newFrom!);

  /// Drill and puzzles allow a single attempt.
  bool get strict => mode == TrainingMode.drill || mode == TrainingMode.puzzle;

  /// Position after the first [count] moves, for stepping back through a line.
  (Position, MoveSquares?) replay(int count) {
    final p = Position();
    MoveSquares? last;
    for (final step in line.moves.take(count)) {
      last = p.play(step.san);
    }
    return (p, last);
  }

  /// The move to point at: while learning or meeting a new move, after two
  /// hints in practice, or to show the answer after a failed attempt.
  MoveSquares? get arrow {
    final show =
        failed || (isUserTurn && (guided || (hintsAllowed && hintLevel >= 2)));
    return show && expected != null
        ? _position.squaresFor(expected!.san)
        : null;
  }

  String? get hintSquare => isUserTurn && hintLevel > 0
      ? _position.squaresFor(expected!.san)?.from
      : null;

  void hint() {
    if (hintsAllowed && isUserTurn && hintLevel < 2) {
      hintLevel++;
      hints++;
    }
  }

  /// Ends the run unsuccessfully, for example when the clock runs out.
  void fail() {
    if (!isComplete) failed = true;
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
      if (strict) failed = true;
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
