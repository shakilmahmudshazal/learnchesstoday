import '../chess/course.dart';
import '../data/chesscom.dart';
import '../data/library.dart';
import '../data/progress.dart';

String _bare(String san) => san.replaceAll(RegExp(r'[+#]'), '');

/// Where the player first went another way than a line they had learned.
class Deviation {
  const Deviation({
    required this.ply,
    required this.played,
    required this.expected,
    required this.courseId,
    required this.courseTitle,
  });
  final int ply;
  final String played, expected, courseId, courseTitle;
}

class GameReport {
  const GameReport({
    required this.game,
    required this.opening,
    required this.family,
    required this.bookPlies,
    this.course,
    this.deviation,
  });

  final ImportedGame game;

  /// The most specific opening name reached.
  final String opening;
  final String family;

  /// Half-moves that follow some known line.
  final int bookPlies;

  /// The course to train for this opening, if there is one.
  final Course? course;
  final Deviation? deviation;

  /// Whether the player, not the opponent, made the first unknown move.
  bool get playerLeftBook =>
      bookPlies < game.sans.length && (bookPlies.isEven == game.white);
}

class OpeningRecord {
  OpeningRecord(this.family, this.white, this.course);
  final String family;
  final bool white;
  final Course? course;
  int wins = 0, draws = 0, losses = 0;

  int get games => wins + draws + losses;
  double get score => games == 0 ? 0 : (wins + draws / 2) / games;
}

/// Compares games with known theory and with the lines the player has learned.
class GameAnalyzer {
  GameAnalyzer({
    required this.catalog,
    required this.names,
    required this.progress,
  }) {
    for (final course in catalog) {
      _courses.putIfAbsent(_key(course.title), () => course);
      for (final line in course.lines) {
        var path = '';
        for (final step in line.moves) {
          path = '$path${_bare(step.san)} ';
          _book.add(path);
        }
      }
    }
    for (final e in names.entries) {
      _names['${e.key.split(' ').map(_bare).join(' ')} '] = e.value;
    }
  }

  final List<Course> catalog;
  final Map<String, String> names;
  final Map<String, CourseProgress> progress;

  final _book = <String>{};
  final _names = <String, String>{};
  final _courses = <String, Course>{};

  static String _key(String title) =>
      title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  GameReport analyze(ImportedGame game) {
    final sans = game.sans;
    var path = '';
    var depth = 0;
    String? opening;
    var inBook = true;
    // Names can follow a gap, so look a little past the last known line.
    for (var i = 0; i < sans.length && i < 40; i++) {
      path = '$path${sans[i]} ';
      if (inBook && _book.contains(path)) {
        depth = i + 1;
      } else {
        inBook = false;
      }
      opening = _names[path] ?? opening;
    }
    final family = opening == null
        ? 'Other openings'
        : OpeningLibrary.familyOf(opening);
    return GameReport(
      game: game,
      opening: opening ?? 'Unnamed opening',
      family: family,
      bookPlies: depth,
      course: _courses[_key(family)],
      deviation: _deviation(game, sans),
    );
  }

  /// Looks for the learned line that follows the game furthest.
  Deviation? _deviation(ImportedGame game, List<String> sans) {
    var longest = 0;
    Deviation? found;
    var followed = false;
    for (final course in catalog) {
      final state = progress[course.id];
      if (state == null || (state.white ?? course.playsWhite) != game.white) {
        continue;
      }
      for (final line in course.lines) {
        if (!state.line(line.id).learned) continue;
        var same = 0;
        while (same < line.moves.length &&
            same < sans.length &&
            _bare(line.moves[same].san) == sans[same]) {
          same++;
        }
        // Ignore lines that share too little to be what was being played.
        if (same < 2 || same < longest) continue;
        final mine = same.isEven == game.white;
        final left = mine && same < line.moves.length && same < sans.length;
        if (same > longest) {
          longest = same;
          followed = false;
          found = null;
        }
        if (!left) {
          // Another learned line covers what was played at this point.
          followed = true;
        } else {
          found ??= Deviation(
            ply: same,
            played: sans[same],
            expected: line.moves[same].san,
            courseId: course.id,
            courseTitle: course.title,
          );
        }
      }
    }
    return followed ? null : found;
  }

  /// Records by opening and colour, most played first.
  static List<OpeningRecord> records(Iterable<GameReport> reports) {
    final byKey = <(String, bool), OpeningRecord>{};
    for (final r in reports) {
      final record = byKey.putIfAbsent((
        r.family,
        r.game.white,
      ), () => OpeningRecord(r.family, r.game.white, r.course));
      if (r.game.score == 1) {
        record.wins++;
      } else if (r.game.score == 0) {
        record.losses++;
      } else {
        record.draws++;
      }
    }
    return byKey.values.toList()..sort((a, b) => b.games - a.games);
  }
}
