import 'package:flutter/material.dart';

import '../../training/engine_review.dart';
import '../../training/move_grades.dart';
import 'quality_badge.dart';

/// The game as a timeline: White's chance after each move, with the moves
/// worth looking at marked. Tap or drag to go to a move.
class EvalGraph extends StatelessWidget {
  const EvalGraph({
    super.key,
    required this.review,
    required this.moves,
    required this.ply,
    required this.onSelect,
  });

  final GameReview review;
  final List<MoveInfo> moves;

  /// Moves played in the position now shown.
  final int ply;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      void seek(Offset at) =>
          onSelect((at.dx / box.maxWidth * review.plies).round());
      return Semantics(
        label: 'Timeline of the game',
        child: GestureDetector(
          onTapDown: (d) => seek(d.localPosition),
          onHorizontalDragUpdate: (d) => seek(d.localPosition),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: CustomPaint(
              size: Size(box.maxWidth, 96),
              painter: _GraphPainter(review, moves, ply),
            ),
          ),
        ),
      );
    },
  );
}

class _GraphPainter extends CustomPainter {
  const _GraphPainter(this.review, this.moves, this.ply);

  final GameReview review;
  final List<MoveInfo> moves;
  final int ply;

  static const _marked = {
    MoveQuality.brilliant,
    MoveQuality.great,
    MoveQuality.inaccuracy,
    MoveQuality.mistake,
    MoveQuality.miss,
    MoveQuality.blunder,
  };

  @override
  void paint(Canvas canvas, Size size) {
    final step = size.width / (review.plies == 0 ? 1 : review.plies);
    Offset point(int i) =>
        Offset(i * step, size.height * (1 - review.scores[i].winning / 100));

    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF3A3735),
    );
    final area = Path()..moveTo(0, size.height);
    for (var i = 0; i < review.scores.length; i++) {
      area.lineTo(point(i).dx, point(i).dy);
    }
    area
      ..lineTo(point(review.plies).dx, size.height)
      ..close();
    canvas.drawPath(area, Paint()..color = const Color(0xFFF2F0EC));
    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      Paint()..color = const Color(0x88888888),
    );
    final cursor = ply.clamp(0, review.plies) * step;
    canvas.drawLine(
      Offset(cursor, 0),
      Offset(cursor, size.height),
      Paint()
        ..color = const Color(0xFF2FA572)
        ..strokeWidth = 2,
    );
    for (var i = 0; i < moves.length; i++) {
      if (!_marked.contains(moves[i].quality)) continue;
      // Kept inside the frame at the extremes.
      final at = point(i + 1);
      final dot = Offset(at.dx, at.dy.clamp(4.0, size.height - 4));
      canvas.drawCircle(dot, 4, Paint()..color = moves[i].quality.color);
    }
  }

  @override
  bool shouldRepaint(_GraphPainter old) =>
      old.ply != ply || old.review != review;
}
