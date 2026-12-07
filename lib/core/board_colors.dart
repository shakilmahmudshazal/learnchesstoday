import 'package:flutter/material.dart';

enum BoardStyle {
  green('Green', Color(0xFFE8E4D3), Color(0xFF6E9172)),
  brown('Brown', Color(0xFFEBD9B4), Color(0xFFA97A5B)),
  blue('Blue', Color(0xFFDEE5EC), Color(0xFF6F8CA8));

  const BoardStyle(this.label, this.light, this.dark);
  final String label;
  final Color light, dark;
}

class BoardColors extends ThemeExtension<BoardColors> {
  const BoardColors(this.style);
  final BoardStyle style;

  @override
  BoardColors copyWith({BoardStyle? style}) => BoardColors(style ?? this.style);

  @override
  BoardColors lerp(BoardColors? other, double t) =>
      t < 0.5 ? this : other ?? this;
}
