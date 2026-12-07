import 'package:flutter/material.dart';

import '../../training/engine_review.dart';

/// The vertical bar beside the board: White's share grows with White's chance.
class EvalBar extends StatelessWidget {
  const EvalBar(this.score, {super.key, this.whiteAtBottom = true});

  /// Null before the game has been analysed.
  final Score? score;
  final bool whiteAtBottom;

  @override
  Widget build(BuildContext context) {
    final winning = score?.winning ?? 50;
    final whiteAhead = winning >= 50;
    return Semantics(
      label: score == null
          ? 'Not yet analysed'
          : 'Engine evaluation ${score!.label}',
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: ColoredBox(
          color: const Color(0xFF3A3735),
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedFractionallySizedBox(
                duration: const Duration(milliseconds: 300),
                alignment: whiteAtBottom
                    ? Alignment.bottomCenter
                    : Alignment.topCenter,
                widthFactor: 1,
                heightFactor: winning / 100,
                child: const ColoredBox(color: Color(0xFFF2F0EC)),
              ),
              if (score != null)
                // The number sits at the end of whoever is ahead.
                Align(
                  alignment: whiteAhead == whiteAtBottom
                      ? Alignment.bottomCenter
                      : Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: FittedBox(
                      child: Text(
                        score!.label.replaceFirst(RegExp(r'^[+-]'), ''),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: whiteAhead ? Colors.black : Colors.white,
                        ),
                      ),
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
