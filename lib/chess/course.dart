class MoveStep {
  const MoveStep(this.san, [this.note]);
  final String san;
  final String? note;
}

class CourseLine {
  const CourseLine({required this.name, required this.moves});
  final String name;
  final List<MoveStep> moves;

  /// Derived from the moves, so progress survives reordering and renaming.
  String get id => moves.map((m) => m.san).join(' ');

  /// Whether the learner has at least one move to find.
  bool playableAs(bool white) => moves.length >= (white ? 1 : 2);
}

enum Depth { essentials, full }

enum CourseSource { guided, library, mine, community }

class Course {
  const Course({
    required this.id,
    required this.title,
    required this.playsWhite,
    required this.level,
    required this.summary,
    required this.intro,
    required this.essentialCount,
    required this.lines,
    this.source = CourseSource.guided,
  });

  final String id, title, level, summary, intro;
  final bool playsWhite;
  final int essentialCount;
  final List<CourseLine> lines;
  final CourseSource source;

  List<CourseLine> linesFor(Depth depth, {bool? white}) {
    final usable = lines
        .where((l) => l.playableAs(white ?? playsWhite))
        .toList();
    return depth == Depth.full ? usable : usable.take(essentialCount).toList();
  }
}
