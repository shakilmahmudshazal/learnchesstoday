import 'dart:math';

import 'package:chess/chess.dart' as c;

/// A piece on the board: [type] is one of p n b r q k.
typedef BoardPiece = ({String type, bool white});

typedef MoveSquares = ({String from, String to});

/// The only place the app talks to the rules package.
class Position {
  final c.Chess _game = c.Chess();

  bool get whiteToMove => _game.turn == c.Color.WHITE;
  bool get inCheck => _game.in_check;
  String get fen => _game.fen;
  bool get isCheckmate => _game.in_checkmate;
  bool get isDraw => _game.in_stalemate || _game.insufficient_material;

  BoardPiece? pieceAt(String square) {
    final p = _game.get(square);
    if (p == null) return null;
    return (type: p.type.name, white: p.color == c.Color.WHITE);
  }

  List<c.Move> get _legal => _game.generate_moves();

  static const _values = {'p': 1, 'n': 3, 'b': 3, 'r': 5, 'q': 9, 'k': 0};

  /// The usual worth of the piece on [square]; zero if it is empty.
  int valueAt(String square) => _values[pieceAt(square)?.type] ?? 0;

  /// Both sides' queens, rooks, bishops and knights added together.
  int get pieceMaterial {
    var total = 0;
    for (final file in 'abcdefgh'.split('')) {
      for (var rank = 1; rank <= 8; rank++) {
        final piece = pieceAt('$file$rank');
        if (piece != null && piece.type != 'p') total += _values[piece.type]!;
      }
    }
    return total;
  }

  /// The most material the side to move can win by capturing on [square],
  /// taking with the cheapest piece first.
  int exchangeGain(String square) {
    final victim = valueAt(square);
    if (victim == 0) return 0;
    final captures =
        [
          for (final m in _legal)
            if (m.toAlgebraic == square) m,
        ]..sort(
          // The king counts as the last resort.
          (a, b) => (a.piece.name == 'k' ? 100 : _values[a.piece.name]!)
              .compareTo(b.piece.name == 'k' ? 100 : _values[b.piece.name]!),
        );
    if (captures.isEmpty) return 0;
    _game.make_move(captures.first);
    final gain = victim - exchangeGain(square);
    _game.undo_move();
    return max(0, gain);
  }

  Set<String> targetsFrom(String square) => {
    for (final m in _legal)
      if (m.fromAlgebraic == square) m.toAlgebraic,
  };

  static String _bare(String san) => san.replaceAll(RegExp(r'[+#!?]+$'), '');

  c.Move? _find(String san) {
    final wanted = _bare(san);
    for (final m in _legal) {
      if (_bare(_game.move_to_san(m)) == wanted) return m;
    }
    return null;
  }

  /// Origin and destination of [san], or null if it is not legal here.
  MoveSquares? squaresFor(String san) {
    final m = _find(san);
    return m == null ? null : (from: m.fromAlgebraic, to: m.toAlgebraic);
  }

  /// Plays [san]. Returns the squares moved, or null if illegal.
  MoveSquares? play(String san) {
    final m = _find(san);
    if (m == null) return null;
    _game.make_move(m);
    return (from: m.fromAlgebraic, to: m.toAlgebraic);
  }

  /// SAN of the legal move [from]-[to], or null. [promotion] is q r b or n.
  String? sanFor(String from, String to, {String promotion = 'q'}) {
    for (final m in _legal) {
      if (m.fromAlgebraic == from &&
          m.toAlgebraic == to &&
          (m.promotion == null || m.promotion!.name == promotion)) {
        return _game.move_to_san(m);
      }
    }
    return null;
  }
}
