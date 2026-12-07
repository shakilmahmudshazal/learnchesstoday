import 'package:flutter/material.dart';

import 'board_colors.dart';

/// The room the app is set in: tournament cloth, ivory and boxwood.
abstract final class Palette {
  static const cloth = Color(0xFF16302A);
  static const raised = Color(0xFF1F3D35);
  static const higher = Color(0xFF2A4B42);
  static const ivory = Color(0xFFF3EDDF);
  static const sage = Color(0xFFA8C0B4);
  static const boxwood = Color(0xFFE8BD6B);
  static const ink = Color(0xFF2B1E08);
  static const line = Color(0xFF37594F);
}

ThemeData appTheme(BoardStyle board) {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: Palette.cloth,
        brightness: Brightness.dark,
      ).copyWith(
        primary: Palette.boxwood,
        onPrimary: Palette.ink,
        primaryContainer: const Color(0xFF5B4720),
        onPrimaryContainer: Palette.ivory,
        secondary: Palette.sage,
        onSecondary: Palette.cloth,
        secondaryContainer: Palette.higher,
        onSecondaryContainer: Palette.ivory,
        surface: Palette.cloth,
        onSurface: Palette.ivory,
        onSurfaceVariant: Palette.sage,
        surfaceContainerLowest: Palette.cloth,
        surfaceContainerLow: Palette.raised,
        surfaceContainer: Palette.raised,
        surfaceContainerHigh: Palette.higher,
        surfaceContainerHighest: Palette.higher,
        outline: const Color(0xFF6D8F83),
        outlineVariant: Palette.line,
      );
  final base = ThemeData(colorScheme: scheme);
  TextStyle? heavy(TextStyle? s, [double spacing = -0.3]) =>
      s?.copyWith(fontWeight: FontWeight.w700, letterSpacing: spacing);
  final text = base.textTheme.copyWith(
    headlineMedium: heavy(base.textTheme.headlineMedium, -0.8),
    headlineSmall: heavy(base.textTheme.headlineSmall, -0.5),
    titleLarge: heavy(base.textTheme.titleLarge),
    titleMedium: heavy(base.textTheme.titleMedium, 0),
  );
  const button = Size(64, 44);
  final corners = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(10),
  );

  return base.copyWith(
    extensions: [BoardColors(board)],
    textTheme: text,
    scaffoldBackgroundColor: Palette.cloth,
    appBarTheme: AppBarTheme(
      backgroundColor: Palette.cloth,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      // The base styles carry no size until the app is localised.
      titleTextStyle: text.titleLarge?.copyWith(
        fontSize: 20,
        color: Palette.ivory,
      ),
      shape: const Border(bottom: BorderSide(color: Palette.line)),
    ),
    cardTheme: CardThemeData(
      color: Palette.raised,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: button, shape: corners),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: button,
        shape: corners,
        foregroundColor: Palette.ivory,
        side: const BorderSide(color: Palette.line),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      side: const BorderSide(color: Palette.line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      showCheckmark: false,
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        side: const WidgetStatePropertyAll(BorderSide(color: Palette.line)),
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Palette.boxwood : null,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Palette.ink : Palette.ivory,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Palette.raised,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Palette.line),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: Palette.boxwood,
      linearTrackColor: Palette.higher,
      linearMinHeight: 6,
      borderRadius: BorderRadius.all(Radius.circular(3)),
    ),
    dividerTheme: const DividerThemeData(color: Palette.line),
  );
}
