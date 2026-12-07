import 'dart:math';

import '../chess/course.dart';
import '../data/progress.dart';
import 'session.dart';

/// The ways to train a course, and what unlocks each.
enum CourseMode {
  learn('Learn', 'New lines with arrows and notes', 0, 10, TrainingMode.learn),
  practice(
    'Practice',
    'Repeat learned lines; hints allowed',
    1,
    5,
    TrainingMode.practice,
  ),
  drill(
    'Drill',
    'Random lines; one mistake ends the run',
    3,
    8,
    TrainingMode.drill,
  ),
  time('Time', 'Beat the clock', 3, 8, TrainingMode.time),
  puzzles(
    'Puzzles',
    'Find the move from a position',
    2,
    3,
    TrainingMode.puzzle,
  ),
  arena(
    'Arena',
    'Stay in book against random replies',
    5,
    1,
    TrainingMode.drill,
  );

  const CourseMode(
    this.label,
    this.about,
    this._unlock,
    this.points,
    this.training,
  );

  final String label, about;
  final int _unlock;
  final int points;
  final TrainingMode training;

  /// Learned lines needed, never more than the course has.
  int required(int lineCount) => min(_unlock, lineCount);
}

/// Positions in [line] where the learner is to move. The opening move is left
/// out when there is a later one to ask about.
List<int> puzzlePlies(CourseLine line, {required bool white}) {
  final first = white ? 0 : 1;
  final all = [for (var i = first; i < line.moves.length; i += 2) i];
  return all.length > 1 ? all.sublist(1) : all;
}

/// Learn takes the next unlearned line. Practice takes the line whose review is
/// due soonest. Everything else is random among learned lines.
CourseLine pickLine(
  CourseMode mode,
  List<CourseLine> lines,
  CourseProgress progress, {
  required DateTime now,
  String? previous,
  Random? random,
}) {
  if (mode == CourseMode.learn) {
    return lines.firstWhere(
      (l) => !progress.line(l.id).learned,
      orElse: () => lines.first,
    );
  }
  var pool = lines.where((l) => progress.line(l.id).learned).toList();
  if (pool.isEmpty) pool = lines.toList();
  if (pool.length > 1) pool.removeWhere((l) => l.id == previous);
  if (mode == CourseMode.practice) {
    DateTime due(CourseLine l) => progress.line(l.id).due ?? now;
    return pool.reduce((a, b) => due(b).isBefore(due(a)) ? b : a);
  }
  return pool[(random ?? Random()).nextInt(pool.length)];
}
