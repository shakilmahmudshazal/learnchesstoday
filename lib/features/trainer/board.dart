import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../chess/position.dart';
import '../../chess/slides.dart';
import '../../core/board_colors.dart';
import 'pieces.dart';

const _files = 'abcdefgh';

/// Tap-to-move and drag-and-drop board. It only reports attempted moves;
/// the owner decides whether they happen.
class ChessBoard extends StatefulWidget {
  const ChessBoard({
    super.key,
    required this.position,
    this.whiteAtBottom = true,
    this.lastMove,
    this.arrow,
    this.hintSquare,
    this.wrongSquare,
    this.badge,
    this.showCoordinates = true,
    this.onMove,
  });

  final Position position;
  final bool whiteAtBottom;
  final MoveSquares? lastMove;
  final MoveSquares? arrow;
  final String? hintSquare;
  final String? wrongSquare;

  /// A mark shown at the corner of one square.
  final ({String square, Widget child})? badge;
  final bool showCoordinates;

  /// Null makes the board read-only.
  final void Function(String from, String to)? onMove;

  @override
  State<ChessBoard> createState() => _ChessBoardState();
}

class _ChessBoardState extends State<ChessBoard>
    with SingleTickerProviderStateMixin {
  String? _selected;
  String? _fen;

  late final _motion =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 220),
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          setState(() => _slides = const []);
        }
      });

  /// The pieces as last drawn. Positions are changed in place, so a copy is
  /// the only way to tell what moved.
  Map<String, BoardPiece>? _shown;
  List<Slide> _slides = const [];

  /// A move the user dragged into place, which needs no animation.
  (String, String)? _dragged;

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  Map<String, BoardPiece> _pieces() => {
    for (var row = 0; row < 8; row++)
      for (var col = 0; col < 8; col++)
        _square(row, col): ?widget.position.pieceAt(_square(row, col)),
  };

  void _animateChanges() {
    final now = _pieces();
    final before = _shown;
    _shown = now;
    if (before == null) return;
    var slides = slidesBetween(before, now);
    final unchanged = slides.isEmpty && _samePieces(before, now);
    if (unchanged) return;
    final dragged = _dragged;
    _dragged = null;
    if (dragged != null) {
      slides = [
        for (final s in slides)
          if ((s.from, s.to) != dragged) s,
      ];
    }
    if (MediaQuery.disableAnimationsOf(context)) slides = const [];
    _slides = slides;
    if (slides.isNotEmpty) _motion.forward(from: 0);
  }

  static bool _samePieces(
    Map<String, BoardPiece> a,
    Map<String, BoardPiece> b,
  ) => a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

  String _square(int row, int col) {
    final file = widget.whiteAtBottom ? col : 7 - col;
    final rank = widget.whiteAtBottom ? 8 - row : row + 1;
    return '${_files[file]}$rank';
  }

  Offset _center(String square, double size) {
    var col = _files.indexOf(square[0]);
    var row = 8 - int.parse(square[1]);
    if (!widget.whiteAtBottom) (col, row) = (7 - col, 7 - row);
    return Offset((col + 0.5) * size, (row + 0.5) * size);
  }

  bool _own(String square) =>
      widget.position.pieceAt(square)?.white == widget.position.whiteToMove;

  void _tap(String square) {
    if (widget.onMove == null) return;
    final from = _selected;
    if (from != null && widget.position.targetsFrom(from).contains(square)) {
      setState(() => _selected = null);
      widget.onMove!(from, square);
    } else {
      setState(
        () => _selected = _own(square) && square != from ? square : null,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Forget the selection when the position changes underneath it.
    if (_fen != widget.position.fen) {
      _fen = widget.position.fen;
      _selected = null;
    }
    _animateChanges();
    final targets = _selected == null
        ? const <String>{}
        : widget.position.targetsFrom(_selected!);

    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, box) {
          final size = box.maxWidth / 8;
          return Stack(
            children: [
              Column(
                children: [
                  for (var row = 0; row < 8; row++)
                    Row(
                      children: [
                        for (var col = 0; col < 8; col++)
                          _buildSquare(row, col, size, targets),
                      ],
                    ),
                ],
              ),
              for (final slide in _slides) ..._moving(slide, size),
              if (widget.arrow != null)
                IgnorePointer(
                  child: CustomPaint(
                    size: Size.square(box.maxWidth),
                    painter: _ArrowPainter(
                      _center(widget.arrow!.from, size),
                      _center(widget.arrow!.to, size),
                      size,
                    ),
                  ),
                ),
              if (widget.badge != null)
                Builder(
                  builder: (_) {
                    final at = _center(widget.badge!.square, size);
                    final mark = size * 0.42;
                    // Over the top right corner, but never off the board.
                    return Positioned(
                      left: math.min(
                        at.dx + size / 2 - mark * 0.6,
                        box.maxWidth - mark,
                      ),
                      top: math.max(at.dy - size / 2 - mark * 0.4, 0),
                      width: mark,
                      height: mark,
                      child: IgnorePointer(
                        child: FittedBox(child: widget.badge!.child),
                      ),
                    );
                  },
                ),
            ],
          );
        },
      ),
    );
  }

  /// The piece in flight, above whatever it is about to take.
  List<Widget> _moving(Slide slide, double size) {
    Widget art(BoardPiece piece) => IgnorePointer(
      child: CustomPaint(
        size: Size.square(size),
        painter: PiecePainter(piece.type, piece.white),
      ),
    );
    final half = Offset(size / 2, size / 2);
    final from = _center(slide.from, size) - half;
    final to = _center(slide.to, size) - half;
    return [
      if (slide.captured != null)
        Positioned(left: to.dx, top: to.dy, child: art(slide.captured!)),
      AnimatedBuilder(
        animation: _motion,
        child: art(slide.piece),
        builder: (context, child) {
          final at = Offset.lerp(
            from,
            to,
            Curves.easeInOutCubic.transform(_motion.value),
          )!;
          return Positioned(left: at.dx, top: at.dy, child: child!);
        },
      ),
    ];
  }

  Widget _buildSquare(int row, int col, double size, Set<String> targets) {
    final square = _square(row, col);
    final piece = widget.position.pieceAt(square);
    final isLight = (row + col).isEven;
    final style =
        Theme.of(context).extension<BoardColors>()?.style ?? BoardStyle.green;
    var color = isLight ? style.light : style.dark;
    void tint(Color c) => color = Color.alphaBlend(c, color);
    if (square == widget.lastMove?.from || square == widget.lastMove?.to) {
      tint(const Color(0x66F5D547));
    }
    if (square == _selected) tint(const Color(0x992F80ED));
    if (square == widget.hintSquare) tint(const Color(0xAAFF9F1C));
    if (square == widget.wrongSquare) tint(const Color(0xAAE5484D));

    // Drawn by the overlay while it is still on its way.
    final art = piece == null || _slides.any((s) => s.to == square)
        ? null
        : CustomPaint(
            size: Size.square(size),
            painter: PiecePainter(piece.type, piece.white),
          );
    final label = TextStyle(
      fontSize: size * 0.18,
      fontWeight: FontWeight.w700,
      color: isLight ? style.dark : style.light,
    );
    final draggable = widget.onMove != null && piece != null && _own(square);

    return DragTarget<String>(
      onWillAcceptWithDetails: (d) =>
          widget.position.targetsFrom(d.data).contains(square),
      onAcceptWithDetails: (d) {
        _dragged = (d.data, square);
        setState(() => _selected = null);
        widget.onMove?.call(d.data, square);
      },
      builder: (context, _, _) => GestureDetector(
        key: ValueKey('square-$square'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _tap(square),
        child: Container(
          width: size,
          height: size,
          color: color,
          child: Stack(
            children: [
              if (widget.showCoordinates && col == 0)
                Positioned(
                  left: 2,
                  top: 1,
                  child: Text(square[1], style: label),
                ),
              if (widget.showCoordinates && row == 7)
                Positioned(
                  right: 2,
                  bottom: 0,
                  child: Text(square[0], style: label),
                ),
              if (art != null)
                draggable
                    ? Draggable<String>(
                        data: square,
                        feedback: art,
                        childWhenDragging: const SizedBox.shrink(),
                        onDragStarted: () => setState(() => _selected = square),
                        child: art,
                      )
                    : art,
              if (targets.contains(square))
                Center(
                  child: Container(
                    width: size * 0.3,
                    height: size * 0.3,
                    decoration: const BoxDecoration(
                      color: Color(0x55000000),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter(this.from, this.to, this.square);

  final Offset from, to;
  final double square;

  @override
  void paint(Canvas canvas, Size size) {
    const color = Color(0xCCE8871E);
    final angle = (to - from).direction;
    final head = square * 0.4;
    Offset back(double a) => to - Offset(math.cos(a), math.sin(a)) * head;
    canvas.drawLine(
      from,
      back(angle),
      Paint()
        ..color = color
        ..strokeWidth = square * 0.16
        ..strokeCap = StrokeCap.round,
    );
    final left = back(angle - 0.55);
    final right = back(angle + 0.55);
    canvas.drawPath(
      Path()
        ..moveTo(to.dx, to.dy)
        ..lineTo(left.dx, left.dy)
        ..lineTo(right.dx, right.dy)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_ArrowPainter old) =>
      old.from != from || old.to != to || old.square != square;
}
