import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../chess/course.dart';

class LineProgress {
  const LineProgress({
    this.learned = false,
    this.practiced = 0,
    this.mistakes = 0,
  });

  final bool learned;
  final int practiced;
  final int mistakes;

  Map<String, Object> toJson() => {
    'learned': learned,
    'practiced': practiced,
    'mistakes': mistakes,
  };

  factory LineProgress.fromJson(Map<String, dynamic> j) => LineProgress(
    learned: j['learned'] as bool? ?? false,
    practiced: j['practiced'] as int? ?? 0,
    mistakes: j['mistakes'] as int? ?? 0,
  );
}

class CourseProgress {
  const CourseProgress({this.depth, this.lines = const {}});

  final Depth? depth;
  final Map<String, LineProgress> lines;

  LineProgress line(String id) => lines[id] ?? const LineProgress();
  int learnedCount(Iterable<CourseLine> of) =>
      of.where((l) => line(l.id).learned).length;

  CourseProgress withDepth(Depth d) => CourseProgress(depth: d, lines: lines);

  CourseProgress completed(
    String lineId, {
    required bool learning,
    required int mistakes,
  }) {
    final old = line(lineId);
    return CourseProgress(
      depth: depth,
      lines: {
        ...lines,
        lineId: LineProgress(
          learned: old.learned || learning,
          practiced: old.practiced + (learning ? 0 : 1),
          mistakes: old.mistakes + mistakes,
        ),
      },
    );
  }

  String encode() => jsonEncode({
    'depth': depth?.name,
    'lines': {for (final e in lines.entries) e.key: e.value.toJson()},
  });

  factory CourseProgress.decode(String source) {
    final j = jsonDecode(source) as Map<String, dynamic>;
    return CourseProgress(
      depth: Depth.values.asNameMap()[j['depth']],
      lines: {
        for (final e in (j['lines'] as Map<String, dynamic>).entries)
          e.key: LineProgress.fromJson(e.value as Map<String, dynamic>),
      },
    );
  }
}

/// Local storage for now; a Firestore-backed version replaces it in phase 3.
class ProgressRepository {
  ProgressRepository(this._prefs);
  final SharedPreferences _prefs;

  CourseProgress load(String courseId) {
    final raw = _prefs.getString('progress.$courseId');
    if (raw == null) return const CourseProgress();
    try {
      return CourseProgress.decode(raw);
    } on Object {
      return const CourseProgress();
    }
  }

  Future<void> save(String courseId, CourseProgress progress) =>
      _prefs.setString('progress.$courseId', progress.encode());
}
