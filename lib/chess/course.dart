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
}

enum Depth { essentials, full }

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
  });

  final String id, title, level, summary, intro;
  final bool playsWhite;
  final int essentialCount;
  final List<CourseLine> lines;

  List<CourseLine> linesFor(Depth depth) => depth == Depth.full
      ? lines
      : lines.take(essentialCount).toList(growable: false);
}
