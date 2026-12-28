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

/// The winner's crown: velvet cap, tall jewelled points, and a shine that runs
/// across the gold.
class PkRoyalCrownPainter extends CustomPainter {
  PkRoyalCrownPainter({required this.clock}) : super(repaint: clock);

  /// Seconds.
  final Animation<double> clock;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    Offset at(double x, double y) => Offset(w * x, h * y);

    // Velvet behind the points.
    final cap = Path()
      ..moveTo(w * 0.14, h * 0.78)
      ..cubicTo(w * 0.06, h * 0.34, w * 0.32, h * 0.24, w * 0.5, h * 0.3)
      ..cubicTo(w * 0.68, h * 0.24, w * 0.94, h * 0.34, w * 0.86, h * 0.78)
      ..close();
    canvas.drawPath(
      cap,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.3),
          radius: 0.9,
          colors: [Color(0xFFFF5C7F), Color(0xFFC2103F), Color(0xFF5E0420)],
        ).createShader(Offset.zero & size),
    );

    const tips = [
      (0.03, 0.27),
      (0.25, 0.15),
      (0.5, 0.06),
      (0.75, 0.15),
      (0.97, 0.27),
    ];
    const dips = [(0.17, 0.52), (0.38, 0.46), (0.62, 0.46), (0.83, 0.52)];
    final body = Path()..moveTo(w * 0.13, h * 0.8);
    for (var i = 0; i < tips.length; i++) {
      body.lineTo(w * tips[i].$1, h * tips[i].$2);
      if (i < dips.length) body.lineTo(w * dips[i].$1, h * dips[i].$2);
    }
    body
      ..lineTo(w * 0.87, h * 0.8)
      ..quadraticBezierTo(w * 0.5, h * 0.92, w * 0.13, h * 0.8)
      ..close();
    canvas.drawPath(
      body.shift(Offset(0, h * 0.035)),
      Paint()..color = const Color(0x80431400),
    );
    canvas.drawPath(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFFFFBE0),
            PkArenaColors.gold,
            PkArenaColors.goldDeep,
            Color(0xFFFFE08A),
          ],
          stops: [0.05, 0.42, 0.76, 0.95],
        ).createShader(Offset.zero & size),
    );
    // Lit left face of every point, for depth.
    for (var i = 0; i < tips.length; i++) {
      final foot = i == 0 ? (0.13, 0.8) : dips[i - 1];
      canvas.drawPath(
        Path()
          ..moveTo(w * tips[i].$1, h * tips[i].$2)
          ..lineTo(w * foot.$1, h * foot.$2)
          ..lineTo(w * (tips[i].$1 * 0.8 + 0.1), h * 0.76)
          ..close(),
        Paint()..color = const Color(0x4DFFFFFF),
      );
    }

    final band = Path()
      ..moveTo(w * 0.12, h * 0.73)
      ..quadraticBezierTo(w * 0.5, h * 0.86, w * 0.88, h * 0.73)
      ..lineTo(w * 0.87, h * 0.9)
      ..quadraticBezierTo(w * 0.5, h * 1.03, w * 0.13, h * 0.9)
      ..close();
    canvas.drawPath(
      band,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFC25E00), Color(0xFFFFC23D), Color(0xFFC25E00)],
        ).createShader(Offset.zero & size),
    );

    // The shine crosses in 0.8 s, then rests.
    final run = (clock.value % 2.4) / 0.8;
    if (run < 1) {
      final x = w * (-0.25 + 1.5 * run);
      canvas.save();
      canvas.clipPath(Path.combine(PathOperation.union, body, band));
      canvas.drawPath(
        Path()
          ..moveTo(x, 0)
          ..lineTo(x + w * 0.13, 0)
          ..lineTo(x - w * 0.02, h)
          ..lineTo(x - w * 0.15, h)
          ..close(),
        Paint()..color = const Color(0xB3FFFFFF),
      );
      canvas.restore();
    }

    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.014
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFFFFF6CF);
    canvas.drawPath(body, edge);
    canvas.drawPath(band, edge);

    void gem(double x, double y, double r, Color color) {
      final c = at(x, y);
      canvas.drawCircle(c, w * (r + 0.012), Paint()..color = Colors.white);
      canvas.drawCircle(
        c,
        w * r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.4, -0.5),
            colors: [Color.lerp(color, Colors.white, 0.65)!, color],
          ).createShader(Rect.fromCircle(center: c, radius: w * r)),
      );
    }

    for (final (i, tip) in tips.indexed) {
      gem(tip.$1, tip.$2, i == 2 ? 0.05 : 0.034, const Color(0xFFFFE9A8));
    }
    gem(0.5, 0.55, 0.06, PkArenaColors.red);
    gem(0.27, 0.6, 0.034, PkArenaColors.blueIce);
    gem(0.73, 0.6, 0.034, PkArenaColors.blueIce);
    for (final (i, x) in const [0.2, 0.35, 0.5, 0.65, 0.8].indexed) {
      final dip = 0.055 * (1 - math.pow((x - 0.5) / 0.38, 2));
      gem(
        x,
        0.82 + dip,
        0.028,
        i.isEven ? const Color(0xFFFF4FB0) : const Color(0xFF39D98A),
      );
    }
  }

  @override
  bool shouldRepaint(PkRoyalCrownPainter old) => false;
}

/// Light turning behind the crown, twinkles around it, gold dust below.
class PkCrownAuraPainter extends CustomPainter {
  PkCrownAuraPainter({required this.clock}) : super(repaint: clock);

  /// Seconds.
  final Animation<double> clock;

  static const _twinkles = [
    (0.1, 0.3, 0.0),
    (0.24, 0.08, 1.3),
    (0.76, 0.06, 2.1),
    (0.92, 0.34, 0.7),
    (0.84, 0.7, 2.8),
    (0.16, 0.72, 1.9),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xB3FFD56A), Color(0x4DFF9F1C), Color(0x00FF9F1C)],
          stops: [0, 0.5, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(t * 0.35);
    final ray = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0xCCFFF0B8), Color(0x00FFD56A)],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: r));
    for (var i = 0; i < 12; i++) {
      final long = r * (i.isEven ? 1 : 0.76);
      final half = i.isEven ? 0.085 : 0.05;
      canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..lineTo(long * math.cos(-half), long * math.sin(-half))
          ..lineTo(long * math.cos(half), long * math.sin(half))
          ..close(),
        ray,
      );
      canvas.rotate(math.pi / 6);
    }
    canvas.restore();

    for (final (x, y, phase) in _twinkles) {
      final glow = math.max(0.0, math.sin(t * 3 + phase));
      if (glow <= 0.05) continue;
      final p = Offset(size.width * x, size.height * y);
      final s = r * 0.13 * glow;
      canvas.drawPath(
        Path()
          ..moveTo(p.dx, p.dy - s)
          ..quadraticBezierTo(p.dx, p.dy, p.dx + s, p.dy)
          ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy + s)
          ..quadraticBezierTo(p.dx, p.dy, p.dx - s, p.dy)
          ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy - s)
          ..close(),
        Paint()..color = Colors.white.withValues(alpha: glow),
      );
    }
    for (var i = 0; i < 9; i++) {
      final fall = (t * 0.45 + i * 0.37) % 1.0;
      final x = c.dx + r * 0.75 * math.sin(i * 2.4 + fall * 1.5);
      canvas.drawCircle(
        Offset(x, c.dy + r * (0.15 + fall)),
        r * 0.022,
        Paint()
          ..color = PkArenaColors.gold.withValues(alpha: (1 - fall) * 0.95),
      );
    }
  }

  @override
  bool shouldRepaint(PkCrownAuraPainter old) => false;
}

/// Gold frame around the winning camera with light running along it.
class PkWinnerFramePainter extends CustomPainter {
  PkWinnerFramePainter({required this.turn}) : super(repaint: turn);

  /// One round from 0 to 1.
  final Animation<double> turn;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(2);
    canvas.drawRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..shader = SweepGradient(
          transform: GradientRotation(turn.value * 2 * math.pi),
          colors: const [
            PkArenaColors.goldDeep,
            PkArenaColors.gold,
            Colors.white,
            PkArenaColors.gold,
            PkArenaColors.goldDeep,
            PkArenaColors.gold,
            PkArenaColors.goldDeep,
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(PkWinnerFramePainter old) => false;
}
