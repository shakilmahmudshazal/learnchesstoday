/// What the engine says about a position, from the side to move.
class Evaluation {
  const Evaluation({
    this.cp,
    this.mate,
    this.best,
    this.secondCp,
    this.secondMate,
    this.rank = 1,
  });

  /// Centipawns; null when there is a forced mate.
  final int? cp;

  /// Moves to mate, negative when being mated.
  final int? mate;

  /// The best move in UCI form, such as `e2e4` or `e7e8q`.
  final String? best;

  /// The score of the second best move, if there is one.
  final int? secondCp, secondMate;

  /// Which line an `info` message describes: 1 is the best.
  final int rank;
}

class EngineFailure implements Exception {
  const EngineFailure(this.message);
  final String message;
}

abstract class Engine {
  Future<Evaluation> evaluate(String fen, {required int depth});
  void dispose();
}

/// Reads a UCI `info` line; null if it carries no exact score.
Evaluation? parseInfo(String line) {
  if (!line.startsWith('info ') ||
      line.contains(' lowerbound') ||
      line.contains(' upperbound')) {
    return null;
  }
  final score = RegExp(r' score (cp|mate) (-?\d+)').firstMatch(line);
  if (score == null) return null;
  final value = int.parse(score[2]!);
  final rank = int.parse(RegExp(r' multipv (\d+)').firstMatch(line)?[1] ?? '1');
  return score[1] == 'cp'
      ? Evaluation(cp: value, rank: rank)
      : Evaluation(mate: value, rank: rank);
}
