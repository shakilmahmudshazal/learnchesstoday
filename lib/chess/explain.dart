import 'position.dart';

/// A short reason for the move at [ply], worked out from the board alone. It
/// states what the move does (captures, attacks, develops), not the strategy
/// behind it. Used where a course has no written note.
String explainMove(List<String> moves, int ply) {
  final before = Position();
  final after = Position();
  MoveSquares? previous;
  for (var i = 0; i < ply; i++) {
    previous = before.play(moves[i]);
    after.play(moves[i]);
  }
  final previousCapture = ply > 0 && moves[ply - 1].contains('x');
  final squares = after.play(moves[ply]);
  if (squares == null) return '';
  final white = before.whiteToMove;
  final (:from, :to) = squares;
  final san = moves[ply];

  if (after.isCheckmate) return 'Checkmate.';
  if (san.startsWith('O-O')) {
    return 'Castles: the king goes to safety and the rook comes into play.';
  }

  final was = _board(before);
  final now = _board(after);
  final mover = was[from]!;
  final piece = now[to]!;
  // En passant lands on an empty square.
  final victim =
      was[to] ?? (san.contains('x') ? was['${to[0]}${from[1]}'] : null);
  // What the opponent can win back by capturing the moved piece.
  final risk = after.exchangeGain(to);
  final safe = risk <= (victim == null ? 0 : _value[victim.type]!);

  final reasons = <String>[];
  if (piece.type != mover.type) {
    reasons.add('promotes to a ${_names[piece.type]}');
  }
  if (victim != null) {
    final name = _names[victim.type]!;
    final gain = _value[victim.type]! - risk;
    if (previousCapture && previous?.to == to) {
      reasons.add('takes back on $to');
    } else if (gain > 0) {
      reasons.add('wins material by taking the $name on $to');
    } else if (gain == 0) {
      reasons.add('captures the $name on $to in an even trade');
    } else {
      reasons.add('gives up material to take the $name on $to');
    }
  } else if (mover.type != 'p' &&
      mover.type != 'k' &&
      safe &&
      _inDanger(was, from)) {
    reasons.add('moves the ${_names[mover.type]} out of danger');
  }

  if (mover.type == 'n' || mover.type == 'b') {
    if (from[1] == (white ? '1' : '8') && victim == null) {
      reasons.add('develops the ${_names[mover.type]}');
    }
  }
  if (after.inCheck) reasons.add('gives check');

  if (safe) {
    final pin = _pinned(now, to);
    if (pin != null) {
      reasons.add('pins the ${_names[now[pin]!.type]} on $pin');
    }
    // Something worth more than the attacker, or left undefended.
    final targets = [
      for (final square in _attacks(now, to))
        if (square != pin &&
            now[square] != null &&
            now[square]!.white != white &&
            now[square]!.type != 'k' &&
            (_value[now[square]!.type]! > _value[piece.type]! ||
                _attackers(now, square, !white).isEmpty))
          square,
    ]..sort((a, b) => _value[now[b]!.type]! - _value[now[a]!.type]!);
    if (targets.isNotEmpty) {
      final square = targets.first;
      reasons.add('attacks the ${_names[now[square]!.type]} on $square');
    }
    final guarded = [
      for (final square in _attacks(now, to))
        if (now[square] != null &&
            now[square]!.white == white &&
            now[square]!.type != 'k' &&
            _attackers(now, square, !white).isNotEmpty &&
            _attackers(was, square, white).length <
                _attackers(now, square, white).length)
          square,
    ]..sort((a, b) => _value[now[b]!.type]! - _value[now[a]!.type]!);
    if (guarded.isNotEmpty) {
      final square = guarded.first;
      reasons.add('defends the ${_names[now[square]!.type]} on $square');
    }
  }

  if (reasons.length < 2 && victim == null) {
    final extra = _positional(now, from, to, white, mover.type);
    // "Gains space" is only worth saying when there is nothing better.
    if (extra != null && (reasons.isEmpty || !extra.startsWith('gains'))) {
      reasons.add(extra);
    }
  }
  if (reasons.isEmpty) {
    reasons.add('moves the ${_names[mover.type]} to $to');
  }

  final text = reasons.take(2).join(' and ');
  final caution = safe || victim != null
      ? ''
      : ' The ${_names[piece.type]} can be taken, so know the follow-up.';
  return '${text[0].toUpperCase()}${text.substring(1)}.$caution';
}

String? _positional(
  Map<String, BoardPiece> board,
  String from,
  String to,
  bool white,
  String type,
) {
  const centre = ['d4', 'e4', 'd5', 'e5'];
  if (type == 'p') {
    if (centre.contains(to)) return 'takes space in the centre';
    final bishopHome = {'g3': 'g2', 'b3': 'b2', 'g6': 'g7', 'b6': 'b7'}[to];
    if (bishopHome != null && from[0] == to[0]) {
      return 'makes room for a bishop on $bishopHome';
    }
  }
  if (type == 'r' && from[0] != to[0]) {
    final file = to[0];
    bool pawn(bool side) => board.entries.any(
      (e) => e.key[0] == file && e.value.type == 'p' && e.value.white == side,
    );
    if (!pawn(white)) {
      return 'puts the rook on the ${pawn(!white) ? 'half-open' : 'open'} '
          '$file-file';
    }
  }
  if (type == 'k') return 'moves the king';
  final controlled = [
    for (final square in _attacks(board, to))
      if (centre.contains(square) && board[square]?.white != white) square,
  ]..sort();
  if (controlled.isNotEmpty) return 'controls ${controlled.join(' and ')}';
  if (type == 'p') {
    final covered = _attacks(board, to).toList()..sort();
    return 'gains space and covers ${covered.join(' and ')}';
  }
  return null;
}

const _names = {
  'p': 'pawn',
  'n': 'knight',
  'b': 'bishop',
  'r': 'rook',
  'q': 'queen',
  'k': 'king',
};

const _value = {'p': 1, 'n': 3, 'b': 3, 'r': 5, 'q': 9, 'k': 100};

const _files = 'abcdefgh';

Map<String, BoardPiece> _board(Position position) => {
  for (final file in _files.split(''))
    for (var rank = 1; rank <= 8; rank++)
      '$file$rank': ?position.pieceAt('$file$rank'),
};

String? _offset(String square, int dx, int dy) {
  final x = _files.indexOf(square[0]) + dx;
  final y = int.parse(square[1]) + dy;
  return x < 0 || x > 7 || y < 1 || y > 8 ? null : '${_files[x]}$y';
}

const _straight = [(1, 0), (-1, 0), (0, 1), (0, -1)];
const _diagonal = [(1, 1), (1, -1), (-1, 1), (-1, -1)];
const _jumps = [
  (1, 2),
  (2, 1),
  (2, -1),
  (1, -2),
  (-1, -2),
  (-2, -1),
  (-2, 1),
  (-1, 2),
];

List<(int, int)> _rays(String type) => switch (type) {
  'r' => _straight,
  'b' => _diagonal,
  'q' => [..._straight, ..._diagonal],
  _ => const [],
};

/// Squares the piece on [from] attacks or guards, ignoring pins.
Iterable<String> _attacks(Map<String, BoardPiece> board, String from) sync* {
  final piece = board[from]!;
  final steps = switch (piece.type) {
    'p' => piece.white ? const [(-1, 1), (1, 1)] : const [(-1, -1), (1, -1)],
    'n' => _jumps,
    'k' => const [..._straight, ..._diagonal],
    _ => const <(int, int)>[],
  };
  for (final (dx, dy) in steps) {
    final square = _offset(from, dx, dy);
    if (square != null) yield square;
  }
  for (final (dx, dy) in _rays(piece.type)) {
    var square = _offset(from, dx, dy);
    while (square != null) {
      yield square;
      if (board[square] != null) break;
      square = _offset(square, dx, dy);
    }
  }
}

List<String> _attackers(
  Map<String, BoardPiece> board,
  String target,
  bool white,
) => [
  for (final e in board.entries)
    if (e.value.white == white &&
        e.key != target &&
        _attacks(board, e.key).contains(target))
      e.key,
];

bool _inDanger(Map<String, BoardPiece> board, String square) {
  final piece = board[square]!;
  final enemies = _attackers(board, square, !piece.white);
  if (enemies.isEmpty) return false;
  return _attackers(board, square, piece.white).isEmpty ||
      enemies.any((e) => _value[board[e]!.type]! < _value[piece.type]!);
}

/// An enemy piece the one on [from] holds in front of its king or queen.
String? _pinned(Map<String, BoardPiece> board, String from) {
  final piece = board[from]!;
  for (final (dx, dy) in _rays(piece.type)) {
    String? first;
    var square = _offset(from, dx, dy);
    while (square != null) {
      final here = board[square];
      if (here != null) {
        if (here.white == piece.white) break;
        if (first == null) {
          first = square;
        } else {
          final front = _value[board[first]!.type]!;
          final back = _value[here.type]!;
          // Pawns pinned to a queen are too minor to mention.
          if (back > front &&
              back >= _value['q']! &&
              (board[first]!.type != 'p' || here.type == 'k')) {
            return first;
          }
          break;
        }
      }
      square = _offset(square, dx, dy);
    }
  }
  return null;
}
