// Regenerates the web and Android icons from the app's own knight.
// Run with: flutter test tool/make_icons_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:chesspro/features/trainer/pieces.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _icon(String path, int size, double inset) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final side = size.toDouble();
  canvas.drawRect(
    Rect.fromLTWH(0, 0, side, side),
    Paint()..color = const Color(0xFF2FA572),
  );
  final piece = side * (1 - 2 * inset);
  canvas.translate(side * inset, side * inset);
  const PiecePainter('n', true).paint(canvas, Size.square(piece));
  final image = await recorder.endRecording().toImage(size, size);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  testWidgets('write icons', (tester) async {
    await tester.runAsync(() async {
      await _icon('web/favicon.png', 32, 0.02);
      for (final (density, size) in [
        ('mdpi', 48),
        ('hdpi', 72),
        ('xhdpi', 96),
        ('xxhdpi', 144),
        ('xxxhdpi', 192),
      ]) {
        await _icon(
          'android/app/src/main/res/mipmap-$density/ic_launcher.png',
          size,
          0.08,
        );
      }
      for (final size in [192, 512]) {
        await _icon('web/icons/Icon-$size.png', size, 0.08);
        // Maskable icons are cropped to a circle, so keep a wide margin.
        await _icon('web/icons/Icon-maskable-$size.png', size, 0.18);
      }
    });
  });
}
