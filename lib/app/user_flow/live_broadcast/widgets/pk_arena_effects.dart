import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Colours and painted effects for the PK battle stage.
abstract final class PkArenaColors {
  static const red = Color(0xFFFF2D55);
  static const redHot = Color(0xFFFF7A45);
  static const redDeep = Color(0xFFB3002D);
  static const blue = Color(0xFF2F6BFF);
  static const blueIce = Color(0xFF35D0FF);
  static const blueDeep = Color(0xFF0B2FB8);
  static const gold = Color(0xFFFFD56A);
  static const goldDeep = Color(0xFFFF9F1C);

  /// Team A sits on the left in blue, Team B on the right in red.
  static const sideA = blue;
  static const sideB = red;
}

/// Blue corner against red corner over a concert crowd.
class PkArenaBackdropPainter extends CustomPainter {
  const PkArenaBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final w = size.width;
    final h = size.height;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF0A1C7A), Color(0xFF2A0C5E), Color(0xFF7A0A2E)],
        ).createShader(rect),
    );

    void glow(Offset center, double radius, Color color) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: center, radius: radius)),
      );
    }

    glow(Offset(0, h * 0.35), w * 0.95, const Color(0xB31B4DFF));
    glow(Offset(w, h * 0.35), w * 0.95, const Color(0xB3E0123F));
    glow(Offset(w / 2, h * 0.68), w * 0.6, const Color(0x80C63BFF));

    // Stage lights.
    for (var i = 0; i < 10; i++) {
      final x = w * (i + 0.5) / 10;
      final lean = (i - 4.5) * w * 0.05;
      canvas.drawPath(
        Path()
          ..moveTo(x, h * 0.42)
          ..lineTo(x + lean - 16, h)
          ..lineTo(x + lean + 16, h)
          ..close(),
        Paint()..color = Colors.white.withValues(alpha: 0.03),
      );
    }

    // The room text sits on the lower part, so it fades to dark.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00000000), Color(0x00000000), Color(0xD90B0420)],
          stops: [0, 0.6, 0.86],
        ).createShader(rect),
    );
    _crowd(canvas, size, h * 0.72, 0.8, const Color(0x99180A4A), 3);
    _crowd(canvas, size, h * 0.79, 1.25, const Color(0xCC0D0530), 8);
  }

  void _crowd(
    Canvas canvas,
    Size size,
    double top,
    double scale,
    Color color,
    int seed,
  ) {
    final random = math.Random(seed);
    final fill = Paint()..color = color;
    const sticks = [
      PkArenaColors.blueIce,
      Color(0xFFFF6AD5),
      Color(0xFFB06BFF),
    ];
    final path = Path()
      ..addRect(Rect.fromLTRB(0, top + 14 * scale, size.width, size.height));
    for (var x = -6.0; x < size.width + 12; x += 15 * scale) {
      final y = top + random.nextDouble() * 9 * scale;
      final r = (4.6 + random.nextDouble() * 1.6) * scale;
      path
        ..addOval(Rect.fromCircle(center: Offset(x, y), radius: r))
        ..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x - r * 1.7, y + r * 0.8, r * 3.4, 30 * scale),
            Radius.circular(r * 1.4),
          ),
        );
      if (random.nextDouble() < 0.4) {
        final hand = Offset(x + r * 1.8, y - (8 + random.nextInt(8)) * scale);
        canvas.drawLine(
          Offset(x + r, y + r * 2),
          hand,
          Paint()
            ..color = color
            ..strokeWidth = 2.6 * scale
            ..strokeCap = StrokeCap.round,
        );
        final tip = hand + Offset((random.nextDouble() - 0.5) * 7, -9 * scale);
        final stick = sticks[random.nextInt(sticks.length)];
        canvas.drawLine(
          hand,
          tip,
          Paint()
            ..color = stick.withValues(alpha: 0.5)
            ..strokeWidth = 5
            ..strokeCap = StrokeCap.round
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
        canvas.drawLine(
          hand,
          tip,
          Paint()
            ..color = stick
            ..strokeWidth = 1.8
            ..strokeCap = StrokeCap.round,
        );
      }
    }
    canvas.drawPath(path, fill);
  }

  @override
  bool shouldRepaint(PkArenaBackdropPainter oldDelegate) => false;
}

/// Tug-of-war bar: two energies pushing at a slanted, glowing joint.
class PkPowerBarPainter extends CustomPainter {
  PkPowerBarPainter({required this.split, required this.motion})
    : super(repaint: motion);

  final double split;
  final Animation<double> motion;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    const radius = Radius.circular(3);
    final shape = RRect.fromRectAndRadius(rect, radius);
    final h = size.height;
    final x = size.width * split;
    final slant = h * 0.32;

    canvas.drawRRect(
      shape,
      Paint()
        ..color = PkArenaColors.gold.withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.save();
    canvas.clipRRect(shape);

    final left = Path()
      ..moveTo(0, 0)
      ..lineTo(x + slant, 0)
      ..lineTo(x - slant, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          colors: [
            PkArenaColors.redHot,
            PkArenaColors.red,
            PkArenaColors.redDeep,
          ],
        ).createShader(Rect.fromLTRB(x, 0, size.width, h)),
    );
    canvas.drawPath(
      left,
      Paint()
        ..shader = const LinearGradient(
          colors: [
            PkArenaColors.blueDeep,
            PkArenaColors.blue,
            PkArenaColors.blueIce,
          ],
        ).createShader(Rect.fromLTRB(0, 0, x, h)),
    );

    // Arrows drift from each side towards the joint.
    final stripe = Paint()
      ..color = Colors.white.withValues(alpha: 0.13)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    const gap = 20.0;
    final shift = motion.value * 4 % 1 * gap;
    void chevron(double cx, double dir) {
      canvas.drawPath(
        Path()
          ..moveTo(cx - 5 * dir, -2)
          ..lineTo(cx + 5 * dir, h / 2)
          ..lineTo(cx - 5 * dir, h + 2),
        stripe,
      );
    }

    canvas.save();
    canvas.clipPath(left);
    for (var cx = shift - gap; cx < x + gap; cx += gap) {
      chevron(cx, 1);
    }
    canvas.restore();
    canvas.save();
    canvas.clipPath(
      Path()
        ..moveTo(x + slant, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width, h)
        ..lineTo(x - slant, h)
        ..close(),
    );
    for (var cx = size.width + gap - shift; cx > x - gap; cx -= gap) {
      chevron(cx, -1);
    }
    canvas.restore();

    // Glass highlight along the top half.
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, h * 0.45),
      Paint()..color = Colors.white.withValues(alpha: 0.16),
    );
    canvas.restore();

    canvas.drawRRect(
      shape.deflate(0.7),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Colors.white.withValues(alpha: 0.55),
    );

    // Hot joint.
    final pulse = 0.75 + 0.25 * math.sin(motion.value * math.pi * 8);
    final top = Offset(x + slant, -3);
    final bottom = Offset(x - slant, h + 3);
    canvas.drawLine(
      top,
      bottom,
      Paint()
        ..color = PkArenaColors.gold.withValues(alpha: 0.9 * pulse)
        ..strokeWidth = 11
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.drawLine(
      top,
      bottom,
      Paint()
        ..color = Colors.white
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(PkPowerBarPainter oldDelegate) =>
      oldDelegate.split != split || oldDelegate.motion != motion;
}

/// Neon outline of a crown, in the top corner of each camera.
class PkNeonCrownPainter extends CustomPainter {
  PkNeonCrownPainter({required this.color, required this.motion})
    : super(repaint: motion);

  final Color color;
  final Animation<double> motion;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.1, h * 0.28)
      ..lineTo(w * 0.3, h * 0.55)
      ..lineTo(w * 0.5, h * 0.12)
      ..lineTo(w * 0.7, h * 0.55)
      ..lineTo(w * 0.9, h * 0.28)
      ..lineTo(w * 0.82, h * 0.76)
      ..lineTo(w * 0.18, h * 0.76)
      ..close()
      ..moveTo(w * 0.18, h * 0.9)
      ..lineTo(w * 0.82, h * 0.9);
    final pulse = 0.75 + 0.25 * math.sin(motion.value * math.pi * 4);
    Paint line(Color c, double width, [double blur = 0]) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width
      ..color = c
      ..maskFilter = blur > 0 ? MaskFilter.blur(BlurStyle.normal, blur) : null;
    canvas.drawPath(path, line(color.withValues(alpha: 0.9 * pulse), 6, 6));
    canvas.drawPath(path, line(Color.lerp(color, Colors.white, 0.75)!, 1.8));
  }

  @override
  bool shouldRepaint(PkNeonCrownPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.motion != motion;
}

/// Glowing pink gift box with a gold bow.
class PkGiftBoxPainter extends CustomPainter {
  const PkGiftBoxPainter({this.glow = true});

  final bool glow;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.save();
    canvas.translate((size.width - s) / 2, (size.height - s) / 2);
    if (glow) {
      final centre = Offset(s * 0.5, s * 0.58);
      canvas.drawCircle(
        centre,
        s * 0.72,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0xCCFF5CC8), Color(0x66B04BFF), Color(0x00B04BFF)],
          ).createShader(Rect.fromCircle(center: centre, radius: s * 0.72)),
      );
    }

    Paint fill(Rect r, List<Color> colors) => Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ).createShader(r);
    const goldRamp = [
      Color(0xFFFFF3C4),
      PkArenaColors.gold,
      PkArenaColors.goldDeep,
    ];

    final box = Rect.fromLTRB(s * 0.17, s * 0.48, s * 0.83, s * 0.95);
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, Radius.circular(s * 0.05)),
      fill(box, const [
        Color(0xFFFF7AD0),
        Color(0xFFE8309F),
        Color(0xFF9A1C9E),
      ]),
    );
    final lid = Rect.fromLTRB(s * 0.11, s * 0.36, s * 0.89, s * 0.53);
    final lidShape = RRect.fromRectAndRadius(lid, Radius.circular(s * 0.045));
    canvas.drawRRect(
      lidShape.shift(Offset(0, s * 0.02)),
      Paint()..color = const Color(0x4D3A004A),
    );
    canvas.drawRRect(
      lidShape,
      fill(lid, const [Color(0xFFFF9ADC), Color(0xFFF0409F)]),
    );
    final ribbon = Rect.fromLTRB(s * 0.42, s * 0.36, s * 0.58, s * 0.95);
    canvas.drawRect(ribbon, fill(ribbon, goldRamp));
    canvas.drawRect(
      Rect.fromLTRB(s * 0.42, s * 0.53, s * 0.58, s * 0.555),
      Paint()..color = const Color(0x66A85A00),
    );

    for (final side in const [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(s * 0.5, s * 0.36);
      canvas.scale(side, 1);
      final loop = Path()
        ..moveTo(0, 0)
        ..cubicTo(s * 0.06, -s * 0.3, s * 0.38, -s * 0.36, s * 0.34, -s * 0.14)
        ..cubicTo(s * 0.32, -s * 0.02, s * 0.14, 0, 0, 0)
        ..close();
      canvas.drawPath(loop, fill(loop.getBounds(), goldRamp));
      final hole = Path()
        ..moveTo(s * 0.08, -s * 0.05)
        ..cubicTo(s * 0.12, -s * 0.19, s * 0.28, -s * 0.23, s * 0.27, -s * 0.13)
        ..cubicTo(s * 0.26, -s * 0.06, s * 0.16, -s * 0.05, s * 0.08, -s * 0.05)
        ..close();
      canvas.drawPath(hole, Paint()..color = const Color(0xFFD97A00));
      canvas.restore();
    }
    canvas.drawCircle(
      Offset(s * 0.5, s * 0.34),
      s * 0.06,
      Paint()..color = const Color(0xFFFFE9A8),
    );
    final spark = Paint()..color = Colors.white;
    for (final (x, y, r) in const [
      (0.27, 0.66, 0.018),
      (0.7, 0.78, 0.022),
      (0.74, 0.62, 0.013),
      (0.3, 0.85, 0.014),
    ]) {
      canvas.drawCircle(Offset(s * x, s * y), s * r, spark);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PkGiftBoxPainter oldDelegate) => oldDelegate.glow != glow;
}

/// Purple ribbon under the PK emblem.
class PkRibbonPainter extends CustomPainter {
  const PkRibbonPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final tails = Path()
      ..moveTo(0, h * 0.34)
      ..lineTo(w * 0.22, h * 0.3)
      ..lineTo(w * 0.22, h)
      ..lineTo(0, h)
      ..lineTo(w * 0.07, h * 0.68)
      ..close()
      ..moveTo(w, h * 0.34)
      ..lineTo(w * 0.78, h * 0.3)
      ..lineTo(w * 0.78, h)
      ..lineTo(w, h)
      ..lineTo(w * 0.93, h * 0.68)
      ..close();
    canvas.drawPath(tails, Paint()..color = const Color(0xFF3B0A78));
    final band = Path()
      ..moveTo(w * 0.09, h * 0.14)
      ..quadraticBezierTo(w * 0.5, -h * 0.06, w * 0.91, h * 0.14)
      ..lineTo(w * 0.91, h * 0.88)
      ..quadraticBezierTo(w * 0.5, h * 0.7, w * 0.09, h * 0.88)
      ..close();
    canvas.drawPath(
      band,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF9B3BFF), Color(0xFF5312B8)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      band,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = PkArenaColors.gold,
    );
  }

  @override
  bool shouldRepaint(PkRibbonPainter oldDelegate) => false;
}
