import 'dart:convert';

import 'package:flutter/services.dart';

import '../chess/course.dart';
import 'levels.dart';

/// Every named line from the open lichess-org/chess-openings data.
class OpeningLibrary {
  const OpeningLibrary(this.courses, this.names);

  final List<Course> courses;

  /// Space-separated SAN moves to the name of the position they reach.
  final Map<String, String> names;

  static List<String> _moves(String pgn) => [
    for (final t in pgn.split(' '))
      if (t.isNotEmpty && !t.endsWith('.')) t,
  ];

  /// The course a name belongs to: "King's Gambit Accepted" and
  /// "London System, with Bd3" join their parent openings.
  static String familyOf(String name) {
    final base = name
        .split(':')
        .first
        .split(',')
        .first
        .replaceFirst(RegExp(r' (Accepted|Declined)$'), '');
    return const {
          'Vienna Gambit': 'Vienna Game',
          "Queen's Pawn": "Queen's Pawn Game",
        }[base] ??
        base;
  }

  /// What distinguishes a line within its course.
  static String _lineName(String name, String family) {
    var rest = name.startsWith(family) ? name.substring(family.length) : name;
    rest = rest.replaceFirst(RegExp(r'^[ ,:]+'), '');
    return rest.isEmpty ? 'Main line' : rest;
  }

  static String _slug(String name) => name
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-|-$'), '');

  factory OpeningLibrary.parse(Iterable<String> files) {
    final names = <String, String>{};
    final families = <String, Map<String, String>>{};
    for (final file in files) {
      for (final row in file.split('\n').skip(1)) {
        final cells = row.trimRight().split('\t');
        if (cells.length != 3) continue;
        final id = _moves(cells[2]).join(' ');
        final name = cells[1];
        names[id] = name;
        families.putIfAbsent(familyOf(name), () => {})[id] = name;
      }
    }

    final courses = <Course>[];
    for (final entry in families.entries) {
      final ids = entry.value.keys.toList()..sort();
      final lines = <CourseLine>[];
      for (var i = 0; i < ids.length; i++) {
        // A line that a longer one starts with is already covered by it.
        // Sorting puts such an extension directly after its prefix.
        if (i + 1 < ids.length && ids[i + 1].startsWith('${ids[i]} ')) continue;
        final name = entry.value[ids[i]]!;
        lines.add(
          CourseLine(
            name: _lineName(name, entry.key),
            moves: [for (final san in ids[i].split(' ')) MoveStep(san)],
          ),
        );
      }
      lines.sort((a, b) => a.moves.length.compareTo(b.moves.length));
      final black = RegExp(r'Defen[sc]e|Countergambit').hasMatch(entry.key);
      courses.add(
        Course(
          id: 'lib-${_slug(entry.key)}',
          title: entry.key,
          playsWhite: !black,
          level: levelFor(entry.key),
          summary:
              '${lines.length} named '
              '${lines.length == 1 ? 'line' : 'lines'}, moves and names only.',
          intro:
              'Learn the moves of the ${entry.key}. The coach names each '
              'position as you reach it.',
          essentialCount: 12,
          lines: lines,
          source: CourseSource.library,
        ),
      );
    }
    courses.sort((a, b) => b.lines.length.compareTo(a.lines.length));
    return OpeningLibrary(courses, names);
  }

  static Future<OpeningLibrary> load(AssetBundle bundle) async {
    final files = <String>[];
    for (final f in ['a', 'b', 'c', 'd', 'e']) {
      // Decoded here: loadString would hand files this size to an isolate.
      final bytes = await bundle.load('assets/library/$f.tsv');
      files.add(
        utf8.decode(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        ),
      );
    }
    return OpeningLibrary.parse(files);
  }
}
