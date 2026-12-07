import 'course.dart';
import 'position.dart';

class _Node {
  _Node(this.san);
  final String san;
  String? note;
  String? name;
  final List<_Node> children = [];
}

final _token = RegExp(r'\{[^}]*\}|\(|\)|[^\s(){}]+');
final _name = RegExp(r'\[name:\s*([^\]]*)\]');
final _moveNumber = RegExp(r'^\d+\.+');
const _results = ['*', '1-0', '0-1', '1/2-1/2'];

/// Parses PGN movetext with {comments} and (variations) into one line per leaf,
/// main line first. A `[name: ...]` tag in a comment names the branch.
/// Several games (ended by a result such as `*`) merge into one tree.
List<CourseLine> parseLines(String pgn) {
  final body = pgn
      .split('\n')
      .where((l) => !RegExp(r'^\s*\[\w+ "').hasMatch(l))
      .join('\n');
  final root = _Node('');
  var current = root;
  var parent = root;
  final stack = <(_Node, _Node)>[];

  for (final match in _token.allMatches(body)) {
    var t = match[0]!;
    if (t.startsWith('{')) {
      var text = t.substring(1, t.length - 1);
      final name = _name.firstMatch(text);
      if (name != null) {
        current.name = name[1]!.trim();
        text = text.replaceFirst(_name, '');
      }
      // Drop engine and clock tags such as [%eval 0.3].
      text = text
          .replaceAll(RegExp(r'\[%[^\]]*\]'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      if (text.isNotEmpty) current.note = text;
    } else if (t == '(') {
      // A variation replaces the last move, so it branches from its parent.
      if (current == root) throw const FormatException('Variation before move');
      stack.add((current, parent));
      current = parent;
    } else if (t == ')') {
      if (stack.isEmpty) throw const FormatException('Unbalanced ")"');
      (current, parent) = stack.removeLast();
    } else if (_results.contains(t)) {
      if (stack.isEmpty) current = parent = root;
    } else {
      t = t
          .replaceFirst(_moveNumber, '')
          .replaceAll(RegExp(r'[!?]+$'), '')
          .replaceAll('0-0-0', 'O-O-O')
          .replaceAll('0-0', 'O-O');
      if (t.isEmpty || t.startsWith(r'$')) continue;
      var next = current.children.where((n) => n.san == t).firstOrNull;
      if (next == null) {
        next = _Node(t);
        current.children.add(next);
      }
      parent = current;
      current = next;
    }
  }
  if (stack.isNotEmpty) throw const FormatException('Unclosed "("');

  final lines = <CourseLine>[];
  void walk(_Node node, List<MoveStep> path, String name) {
    final here = node.name ?? name;
    if (node.children.isEmpty) {
      if (path.isNotEmpty) {
        lines.add(CourseLine(name: here, moves: List.unmodifiable(path)));
      }
      return;
    }
    for (final child in node.children) {
      walk(child, [...path, MoveStep(child.san, child.note)], here);
    }
  }

  walk(root, const [], 'Main line');
  return lines;
}

const maxPgnLength = 40000;
const maxLines = 150;
const maxPlies = 80;

/// Parses PGN written by a user. Throws [FormatException] with a readable
/// message if it is too big, empty or contains an illegal move.
List<CourseLine> parseUserPgn(String pgn) {
  if (pgn.length > maxPgnLength) {
    throw const FormatException('The PGN is too long.');
  }
  if (RegExp(r'\(').allMatches(pgn).length > maxLines) {
    throw const FormatException('Too many variations.');
  }
  // Check length before parsing builds a very deep tree.
  if (pgn.split(RegExp(r'\s+')).length > 8000) {
    throw const FormatException('The PGN has too many moves.');
  }
  final lines = parseLines(pgn);
  if (lines.isEmpty) throw const FormatException('No moves found.');
  if (lines.length > maxLines) {
    throw const FormatException('A course can hold $maxLines lines at most.');
  }
  for (final line in lines) {
    if (line.moves.length > maxPlies) {
      throw const FormatException('A line is longer than 40 moves.');
    }
    final position = Position();
    for (final step in line.moves) {
      if (position.play(step.san) == null) {
        throw FormatException('Illegal or unreadable move: ${step.san}');
      }
    }
  }
  return lines;
}
