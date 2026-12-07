import 'package:flutter/material.dart';

import '../../training/engine_review.dart';

extension QualityStyle on MoveQuality {
  String get label => '${name[0].toUpperCase()}${name.substring(1)}';

  Color get color => switch (this) {
    MoveQuality.brilliant => const Color(0xFF1FB5A8),
    MoveQuality.great => const Color(0xFF4F86C6),
    MoveQuality.best => const Color(0xFF6AA84F),
    MoveQuality.excellent => const Color(0xFF8DBB5A),
    MoveQuality.good => const Color(0xFF8A9E86),
    MoveQuality.book => const Color(0xFFB08968),
    MoveQuality.inaccuracy => const Color(0xFFE5B93C),
    MoveQuality.mistake => const Color(0xFFE58A2E),
    MoveQuality.miss => const Color(0xFFE0675F),
    MoveQuality.blunder => const Color(0xFFD13B34),
  };

  /// The usual annotation, where there is one.
  String? get symbol => switch (this) {
    MoveQuality.brilliant => '!!',
    MoveQuality.great => '!',
    MoveQuality.inaccuracy => '?!',
    MoveQuality.mistake => '?',
    MoveQuality.blunder => '??',
    _ => null,
  };

  IconData? get icon => switch (this) {
    MoveQuality.best => Icons.star,
    MoveQuality.excellent => Icons.thumb_up,
    MoveQuality.good => Icons.check,
    MoveQuality.book => Icons.menu_book,
    MoveQuality.miss => Icons.close,
    _ => null,
  };
}

class QualityBadge extends StatelessWidget {
  const QualityBadge(this.quality, {super.key, this.size = 20});
  final MoveQuality quality;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: quality.label,
    excludeSemantics: true,
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: quality.color, shape: BoxShape.circle),
      child: quality.symbol != null
          ? Text(
              quality.symbol!,
              style: TextStyle(
                color: Colors.white,
                fontSize: size * 0.55,
                height: 1,
                fontWeight: FontWeight.w900,
              ),
            )
          : Icon(quality.icon, color: Colors.white, size: size * 0.65),
    ),
  );
}
