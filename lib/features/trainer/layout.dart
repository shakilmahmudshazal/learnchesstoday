import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Board beside the panel on wide screens, above it on narrow ones.
class BoardLayout extends StatelessWidget {
  const BoardLayout({super.key, required this.board, required this.panel});
  final Widget board;
  final Widget panel;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (box.maxWidth >= 760) {
        final side = math.max(
          240.0,
          math.min(box.maxHeight - 32, box.maxWidth - 392),
        );
        return Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: SizedBox.square(dimension: side, child: board),
              ),
              const SizedBox(width: 24),
              SizedBox(
                width: 336,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: panel,
                ),
              ),
            ],
          ),
        );
      }
      return SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(children: [board, const SizedBox(height: 12), panel]),
      );
    },
  );
}
