import 'package:flutter/material.dart';

import '../../core/theme.dart';
import 'pieces.dart';

/// What the coach says, spoken by the app's knight.
class CoachBubble extends StatelessWidget {
  const CoachBubble(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 42,
          height: 42,
          padding: const EdgeInsets.all(4),
          decoration: const BoxDecoration(
            color: Palette.boxwood,
            shape: BoxShape.circle,
          ),
          child: const CustomPaint(painter: PiecePainter('n', true)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(
              color: Palette.raised,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(3),
                topRight: Radius.circular(14),
                bottomLeft: Radius.circular(14),
                bottomRight: Radius.circular(14),
              ),
            ),
            child: Text(message, style: Theme.of(context).textTheme.bodyLarge),
          ),
        ),
      ],
    ),
  );
}
