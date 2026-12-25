import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/widgets/pk_arena_effects.dart';

/// Golden wings that open behind the winner and keep beating softly.
class PkVictoryWingsPainter extends CustomPainter {
  PkVictoryWingsPainter({required this.clock, required this.tint})
    : super(repaint: clock);

  final Animation<double> clock;
  final Color tint;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    final open = Curves.easeOutBack.transform(
      ((t - 0.9) / 0.6).clamp(0.0, 1.0),
    );
    if (open <= 0) return;
    final beat = math.sin(t * 3) * 0.045;
    final unit = size.width / 2;
    for (final side in const [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(size.width / 2 + side * unit * 0.24, size.height * 0.62);
      canvas.scale(side, 1);
      // Back row first, so the short front feathers overlap the long ones.
      for (var row = 0; row < 2; row++) {
        final count = row == 0 ? 8 : 6;
        for (var i = 0; i < count; i++) {
          final f = i / (count - 1);
          final spread = -1.12 + f * 1.42;
          final angle = -1.5 + (spread + 1.5) * open + beat * (1 - f);
          final long = unit * (row == 0 ? 0.78 : 0.5) * (1 - 0.46 * f);
          _feather(canvas, angle, long * open.clamp(0.0, 1.1), row, f);
        }
      }
      canvas.restore();
    }
  }

  void _feather(Canvas canvas, double angle, double length, int row, double f) {
    if (length < 2) return;
    canvas.save();
    canvas.rotate(angle);
    final wide = length * (row == 0 ? 0.13 : 0.17);
    final path = Path()
      ..moveTo(0, 0)
      ..cubicTo(length * 0.3, -wide, length * 0.8, -wide, length, -wide * 0.1)
      ..cubicTo(length * 0.86, wide * 0.9, length * 0.35, wide, 0, 0)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          colors: row == 0
              ? [
                  Color.lerp(PkArenaColors.goldDeep, tint, 0.55)!,
                  PkArenaColors.gold,
                  Colors.white,
                ]
              : const [PkArenaColors.goldDeep, Color(0xFFFFE9A8), Colors.white],
        ).createShader(Rect.fromLTWH(0, -wide, length, wide * 2)),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = const Color(0x66A85A00),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(PkVictoryWingsPainter old) => old.tint != tint;
}

/// A jewelled gold crown.
class PkCrownPainter extends CustomPainter {
  const PkCrownPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    final body = Path()
      ..moveTo(w * 0.04, h * 0.3)
      ..lineTo(w * 0.27, h * 0.56)
      ..lineTo(w * 0.5, h * 0.12)
      ..lineTo(w * 0.73, h * 0.56)
      ..lineTo(w * 0.96, h * 0.3)
      ..lineTo(w * 0.86, h * 0.82)
      ..quadraticBezierTo(w * 0.5, h * 0.94, w * 0.14, h * 0.82)
      ..close();
    canvas.drawPath(
      body.shift(Offset(0, h * 0.04)),
      Paint()..color = const Color(0x66000000),
    );
    canvas.drawPath(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFFFF6CF),
            PkArenaColors.gold,
            PkArenaColors.goldDeep,
            Color(0xFFFFE08A),
          ],
          stops: [0, 0.35, 0.72, 1],
        ).createShader(rect),
    );
    final band = Path()
      ..moveTo(w * 0.12, h * 0.72)
      ..quadraticBezierTo(w * 0.5, h * 0.84, w * 0.88, h * 0.72)
      ..lineTo(w * 0.86, h * 0.88)
      ..quadraticBezierTo(w * 0.5, h, w * 0.14, h * 0.88)
      ..close();
    canvas.drawPath(band, Paint()..color = const Color(0xFFE07A00));
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.018
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFFFFF6CF),
    );

    void gem(double x, double y, double r, Color color) {
      final c = Offset(w * x, h * y);
      canvas.drawCircle(c, w * r, Paint()..color = color);
      canvas.drawCircle(
        c - Offset(w * r * 0.3, w * r * 0.35),
        w * r * 0.32,
        Paint()..color = const Color(0xCCFFFFFF),
      );
    }

    gem(0.04, 0.27, 0.05, const Color(0xFFFFF0B8));
    gem(0.5, 0.09, 0.065, const Color(0xFFFFF0B8));
    gem(0.96, 0.27, 0.05, const Color(0xFFFFF0B8));
    gem(0.5, 0.6, 0.075, PkArenaColors.red);
    gem(0.27, 0.71, 0.045, PkArenaColors.blueIce);
    gem(0.73, 0.71, 0.045, PkArenaColors.blueIce);
  }

  @override
  bool shouldRepaint(PkCrownPainter old) => false;
}
