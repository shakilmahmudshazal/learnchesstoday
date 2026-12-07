import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Room kept for the column left of the board.
abstract final class EvalBarSpace {
  static const width = 28.0;
}

/// Board beside the panel on wide screens, above it on narrow ones.
class BoardLayout extends StatelessWidget {
  const BoardLayout({
    super.key,
    required this.board,
    required this.panel,
    this.side,
    this.top,
    this.above,
    this.below,
  });
  final Widget board;
  final Widget panel;

  /// A narrow column left of the board, as tall as it.
  final Widget? side;

  /// Controls that head the panel, or sit over the board on a narrow screen.
  final Widget? top;

  /// Strips over and under the board, each [stripHeight] tall.
  final Widget? above, below;

  static const stripHeight = 28.0;
  static const _gap = 6.0;

  Widget _framed(double size) {
    final extra = side == null ? 0.0 : EvalBarSpace.width + _gap;
    Widget strip(Widget child) => Padding(
      padding: EdgeInsets.only(left: extra),
      child: SizedBox(width: size - extra, height: stripHeight, child: child),
    );
    return SizedBox(
      width: size,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (above != null) strip(above!),
          SizedBox(
            height: size - extra,
            child: Row(
              children: [
                if (side != null) ...[
                  SizedBox(width: EvalBarSpace.width, child: side),
                  const SizedBox(width: _gap),
                ],
                SizedBox.square(dimension: size - extra, child: board),
              ],
            ),
          ),
          if (below != null) strip(below!),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (box.maxWidth >= 760) {
        final strips =
            (above == null ? 0 : stripHeight) +
            (below == null ? 0 : stripHeight);
        final extra = side == null ? 0.0 : EvalBarSpace.width + _gap;
        // Width of the board with its side column.
        final size = math.max(
          240.0,
          math.min(box.maxHeight - 32 - strips + extra, box.maxWidth - 392),
        );
        return Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: _framed(size),
              ),
              const SizedBox(width: 24),
              SizedBox(
                width: 336,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: top == null
                      ? panel
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [top!, panel],
                        ),
                ),
              ),
            ],
          ),
        );
      }
      return SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            if (top != null) SizedBox(width: double.infinity, child: top),
            _framed(box.maxWidth - 24),
            const SizedBox(height: 12),
            panel,
          ],
        ),
      );
    },
  );
}
