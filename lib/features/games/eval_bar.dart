import 'package:flutter/material.dart';

import '../../training/engine_review.dart';

/// Who stands better: the white part grows with White's winning chance.
class EvalBar extends StatelessWidget {
  const EvalBar(this.score, {super.key});
  final Score score;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Engine evaluation ${score.label}',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            minHeight: 14,
            value: score.winning / 100,
            color: Colors.white,
            backgroundColor: const Color(0xFF3A3735),
          ),
        ),
        const SizedBox(height: 4),
        Text(score.label, textAlign: TextAlign.center),
      ],
    ),
  );
}
