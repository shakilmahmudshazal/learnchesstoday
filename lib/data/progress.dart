import 'dart:convert';
import 'dart:math' as math;

import '../chess/course.dart';
import '../training/scheduler.dart' as scheduler;
import 'former_lines.dart';

class LineProgress {
  const LineProgress({
    this.learned = false,
    this.practiced = 0,
    this.mistakes = 0,
    this.card,
  });

  final bool learned;
  final int practiced;
  final int mistakes;

  /// Spaced repetition state, as stored by the scheduler.
  final Map<String, dynamic>? card;

  DateTime? get due => DateTime.tryParse(card?['due'] as String? ?? '');
  DateTime? get reviewed =>
      DateTime.tryParse(card?['lastReview'] as String? ?? '');

  bool isDue(DateTime now) => learned && (due?.isAfter(now) != true);

  Map<String, Object?> toJson() => {
    'learned': learned,
    'practiced': practiced,
    'mistakes': mistakes,
    if (card != null) 'card': card,
  };

  factory LineProgress.fromJson(Map<String, dynamic> j) => LineProgress(
    learned: j['learned'] as bool? ?? false,
    practiced: (j['practiced'] as num?)?.toInt() ?? 0,
    mistakes: (j['mistakes'] as num?)?.toInt() ?? 0,
    card: (j['card'] as Map?)?.cast<String, dynamic>(),
  );

  LineProgress merge(LineProgress other) {
    final otherIsNewer =
        other.reviewed != null &&
        (reviewed == null || other.reviewed!.isAfter(reviewed!));
    return LineProgress(
      learned: learned || other.learned,
      practiced: math.max(practiced, other.practiced),
      mistakes: math.max(mistakes, other.mistakes),
      card: otherIsNewer ? other.card : card ?? other.card,
    );
  }
}

class CourseProgress {
  const CourseProgress({
    this.depth,
    this.white,
    this.lines = const {},
    this.bestDrill = 0,
    this.bestArena = 0,
  });

  final Depth? depth;

  /// The side being trained, when chosen; otherwise the course's own side.
  final bool? white;
  final Map<String, LineProgress> lines;
  final int bestDrill;
  final int bestArena;

  LineProgress line(String id) =>
      lines[id] ?? lines[formerLineIds[id]] ?? const LineProgress();

  /// For a line learned before it was made longer: the first move the learner
  /// has not seen yet. Null once the line has been trained at its new length.
  int? newFrom(String id) {
    final former = formerLineIds[id];
    if (lines.containsKey(id) || !(lines[former]?.learned ?? false)) {
      return null;
    }
    return former!.split(' ').length;
  }

  int learnedCount(Iterable<CourseLine> of) =>
      of.where((l) => line(l.id).learned).length;

  CourseProgress copyWith({
    Depth? depth,
    bool? white,
    Map<String, LineProgress>? lines,
    int? bestDrill,
    int? bestArena,
  }) => CourseProgress(
    depth: depth ?? this.depth,
    white: white ?? this.white,
    lines: lines ?? this.lines,
    bestDrill: bestDrill ?? this.bestDrill,
    bestArena: bestArena ?? this.bestArena,
  );

  CourseProgress completed(
    String lineId, {
    required bool learning,
    required bool success,
    required int mistakes,
    required DateTime now,
    int hints = 0,
  }) {
    final old = line(lineId);
    // Failing a line you have not learned yet schedules nothing.
    final learned = old.learned || (learning && success);
    return copyWith(
      lines: {
        ...lines,
        lineId: LineProgress(
          learned: learned,
          practiced: old.practiced + (learning ? 0 : 1),
          mistakes: old.mistakes + mistakes,
          card: learned
              ? scheduler.review(
                  old.card,
                  scheduler.ratingFor(
                    success: success,
                    mistakes: mistakes,
                    hints: hints,
                  ),
                  now,
                )
              : old.card,
        ),
      },
    );
  }

  CourseProgress merge(CourseProgress other) => CourseProgress(
    depth: depth ?? other.depth,
    white: white ?? other.white,
    lines: {
      for (final id in {...lines.keys, ...other.lines.keys})
        id: line(id).merge(other.line(id)),
    },
    bestDrill: math.max(bestDrill, other.bestDrill),
    bestArena: math.max(bestArena, other.bestArena),
  );

  String encode() => jsonEncode({
    'depth': depth?.name,
    'white': white,
    'bestDrill': bestDrill,
    'bestArena': bestArena,
    'lines': {for (final e in lines.entries) e.key: e.value.toJson()},
  });

  factory CourseProgress.decode(String source) {
    final j = jsonDecode(source) as Map<String, dynamic>;
    return CourseProgress(
      depth: Depth.values.asNameMap()[j['depth']],
      white: j['white'] as bool?,
      bestDrill: (j['bestDrill'] as num?)?.toInt() ?? 0,
      bestArena: (j['bestArena'] as num?)?.toInt() ?? 0,
      lines: {
        for (final e in (j['lines'] as Map<String, dynamic>).entries)
          e.key: LineProgress.fromJson(e.value as Map<String, dynamic>),
      },
    );
  }
}

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Points and the daily streak.
class Stats {
  const Stats({this.xp = 0, this.streak = 0, this.lastDay = ''});

  final int xp;
  final int streak;
  final String lastDay;

  static String _yesterday(DateTime now) =>
      dayKey(DateTime(now.year, now.month, now.day - 1));

  /// Zero once a whole day has been missed.
  int currentStreak(DateTime now) =>
      lastDay == dayKey(now) || lastDay == _yesterday(now) ? streak : 0;

  Stats earn(int points, DateTime now) => Stats(
    xp: xp + points,
    streak: lastDay == dayKey(now) ? streak : currentStreak(now) + 1,
    lastDay: dayKey(now),
  );

  Stats merge(Stats other) {
    final newer =
        other.lastDay.compareTo(lastDay) > 0 ||
            (other.lastDay == lastDay && other.streak > streak)
        ? other
        : this;
    return Stats(
      xp: math.max(xp, other.xp),
      streak: newer.streak,
      lastDay: newer.lastDay,
    );
  }

  String encode() =>
      jsonEncode({'xp': xp, 'streak': streak, 'lastDay': lastDay});

  factory Stats.decode(String source) {
    final j = jsonDecode(source) as Map<String, dynamic>;
    return Stats(
      xp: (j['xp'] as num?)?.toInt() ?? 0,
      streak: (j['streak'] as num?)?.toInt() ?? 0,
      lastDay: j['lastDay'] as String? ?? '',
    );
  }
}
