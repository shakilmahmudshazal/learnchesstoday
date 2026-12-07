import 'package:flutter/material.dart';

/// Original vector pieces drawn on a 100x100 grid, so no third-party artwork
/// or fonts are needed.
class PiecePainter extends CustomPainter {
  const PiecePainter(this.type, this.white);

  final String type;
  final bool white;

  static Path _poly(List<double> p) {
    final path = Path()..moveTo(p[0], p[1]);
    for (var i = 2; i < p.length; i += 2) {
      path.lineTo(p[i], p[i + 1]);
    }
    return path..close();
  }

  static Path _dot(double x, double y, double r) =>
      Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: r));

  static Path _base() =>
      Path()
        ..addRRect(RRect.fromLTRBR(22, 78, 78, 90, const Radius.circular(4)));

  static List<Path> _shapes(String type) => switch (type) {
    'p' => [
      _poly([36, 78, 44, 48, 56, 48, 64, 78]),
      _dot(50, 37, 14),
    ],
    'r' => [
      _poly([34, 78, 37, 40, 63, 40, 66, 78]),
      _poly([
        28,
        40,
        28,
        18,
        39,
        18,
        39,
        27,
        45,
        27,
        45,
        18,
        55,
        18,
        55,
        27,
        61,
        27,
        61,
        18,
        72,
        18,
        72,
        40,
      ]),
    ],
    'n' => [
      _poly([
        34,
        78,
        38,
        60,
        52,
        46,
        38,
        52,
        24,
        54,
        20,
        44,
        36,
        30,
        42,
        22,
        42,
        10,
        52,
        20,
        66,
        26,
        74,
        44,
        72,
        62,
        68,
        78,
      ]),
    ],
    'b' => [
      _poly([37, 78, 44, 60, 56, 60, 63, 78]),
      Path()
        ..moveTo(50, 18)
        ..cubicTo(72, 34, 70, 56, 58, 64)
        ..lineTo(42, 64)
        ..cubicTo(30, 56, 28, 34, 50, 18)
        ..close(),
      _dot(50, 14, 6),
    ],
    'q' => [
      _poly([
        32,
        78,
        20,
        30,
        36,
        52,
        38,
        22,
        50,
        48,
        62,
        22,
        64,
        52,
        80,
        30,
        68,
        78,
      ]),
      _dot(20, 28, 6),
      _dot(38, 20, 6),
      _dot(62, 20, 6),
      _dot(80, 28, 6),
    ],
    _ => [
      _poly([
        46,
        6,
        54,
        6,
        54,
        14,
        62,
        14,
        62,
        22,
        54,
        22,
        54,
        34,
        46,
        34,
        46,
        22,
        38,
        22,
        38,
        14,
        46,
        14,
      ]),
      _poly([
        32,
        78,
        20,
        48,
        28,
        34,
        42,
        34,
        50,
        44,
        58,
        34,
        72,
        34,
        80,
        48,
        68,
        78,
      ]),
    ],
  };

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100, size.height / 100);
    final fill = Paint()
      ..color = white ? Colors.white : const Color(0xFF3A3735);
    final edge = Paint()
      ..color = const Color(0xFF161412)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeJoin = StrokeJoin.round;
    for (final shape in [..._shapes(type), _base()]) {
      canvas.drawPath(shape, fill);
      canvas.drawPath(shape, edge);
    }
    if (type == 'n') {
      canvas.drawPath(
        _dot(44, 33, 3.5),
        Paint()..color = white ? const Color(0xFF161412) : Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(PiecePainter old) =>
      old.type != type || old.white != white;
}
