import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/widgets/pk_arena_effects.dart';

/// Moments of the victory show, in seconds from the reveal.
abstract final class PkVictoryBeats {
  static const clash = 0.35;
  static const takeover = 0.45;
  static const portrait = 0.6;
  static const wings = 0.9;
  static const crown = 1.15;
  static const crownLands = 1.5;
  static const title = 1.45;
  static const name = 2.0;
  static const scores = 2.2;
  static const supporters = 2.8;

  /// 0..1 progress of a beat that starts at [from] and lasts [length].
  static double at(double t, double from, double length) =>
      ((t - from) / length).clamp(0.0, 1.0).toDouble();
}

/// Blue and red slam together, then the winner's colour takes the screen.
class PkVictoryBackdropPainter extends CustomPainter {
  PkVictoryBackdropPainter({required this.clock, required this.winner})
    : super(repaint: clock);

  /// Seconds since the reveal.
  final Animation<double> clock;

  /// 1 when blue (Team A) wins, -1 when red wins, 0 when nobody does.
  final int winner;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;

    final dim = PkVictoryBeats.at(t, 0, 0.3);
    canvas.drawRect(
      rect,
      Paint()..color = const Color(0xFF07040F).withValues(alpha: 0.94 * dim),
    );

    final rush = Curves.easeInCubic.transform(
      PkVictoryBeats.at(t, 0, PkVictoryBeats.clash),
    );
    final sweep = Curves.easeInOutCubic.transform(
      PkVictoryBeats.at(t, PkVictoryBeats.takeover, 0.45),
    );
    final slant = w * 0.13;
    final seam = w / 2 + winner * sweep * (w / 2 + slant * 2);

    void slab(bool left) {
      final shift = (1 - rush) * (w / 2 + slant * 2) * (left ? -1 : 1);
      final path = Path();
      if (left) {
        path
          ..moveTo(-w, 0)
          ..lineTo(seam + slant + shift, 0)
          ..lineTo(seam - slant + shift, h)
          ..lineTo(-w, h)
          ..close();
      } else {
        path
          ..moveTo(w * 2, 0)
          ..lineTo(seam + slant + shift, 0)
          ..lineTo(seam - slant + shift, h)
          ..lineTo(w * 2, h)
          ..close();
      }
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: !left
                ? const [
                    Color(0xF0B3002D),
                    Color(0xF05A0A2C),
                    Color(0xF5120414),
                  ]
                : const [
                    Color(0xF01440C8),
                    Color(0xF00C2370),
                    Color(0xF5040A1E),
                  ],
            stops: const [0, 0.5, 1],
          ).createShader(rect),
      );
    }

    slab(true);
    slab(false);

    final hub = Offset(w / 2, h * 0.36);
    final accent = winner > 0
        ? PkArenaColors.blueIce
        : winner < 0
        ? PkArenaColors.red
        : PkArenaColors.gold;

    // Spotlight rays turning behind the winner.
    final rays = Curves.easeOut.transform(PkVictoryBeats.at(t, 0.55, 0.6));
    if (rays > 0) {
      final reach = size.longestSide * rays;
      final paint = Paint()
        ..shader =
            RadialGradient(
              colors: [
                PkArenaColors.gold.withValues(alpha: 0.5 * rays),
                accent.withValues(alpha: 0.22 * rays),
                accent.withValues(alpha: 0),
              ],
              stops: const [0, 0.45, 1],
            ).createShader(
              Rect.fromCircle(center: hub, radius: size.longestSide * 0.72),
            );
      final path = Path();
      for (var i = 0; i < 14; i++) {
        final angle = i * math.pi / 7 + t * 0.28;
        final spread = i.isEven ? 0.11 : 0.06;
        path
          ..moveTo(hub.dx, hub.dy)
          ..lineTo(
            hub.dx + math.cos(angle - spread) * reach,
            hub.dy + math.sin(angle - spread) * reach,
          )
          ..lineTo(
            hub.dx + math.cos(angle + spread) * reach,
            hub.dy + math.sin(angle + spread) * reach,
          )
          ..close();
      }
      canvas.drawPath(path, paint);

      final bloom = w * (0.62 + 0.03 * math.sin(t * 3.4));
      canvas.drawCircle(
        hub,
        bloom,
        Paint()
          ..shader = RadialGradient(
            colors: [
              PkArenaColors.gold.withValues(alpha: 0.55 * rays),
              PkArenaColors.goldDeep.withValues(alpha: 0.16 * rays),
              PkArenaColors.goldDeep.withValues(alpha: 0),
            ],
            stops: const [0, 0.5, 1],
          ).createShader(Rect.fromCircle(center: hub, radius: bloom)),
      );
    }

    // Shockwaves: one from the clash, one when the crown lands.
    void wave(double from, Color color, double width) {
      final p = PkVictoryBeats.at(t, from, 0.8);
      if (p <= 0 || p >= 1) return;
      canvas.drawCircle(
        hub,
        Curves.easeOutCubic.transform(p) * w * 0.95,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width * (1 - p) + 0.5
          ..color = color.withValues(alpha: 1 - p),
      );
    }

    wave(PkVictoryBeats.clash, Colors.white, 16);
    wave(PkVictoryBeats.clash + 0.12, accent, 10);
    wave(PkVictoryBeats.crownLands, PkArenaColors.gold, 14);

    // White flash at the clash.
    if (t >= PkVictoryBeats.clash) {
      final flash = 1 - PkVictoryBeats.at(t, PkVictoryBeats.clash, 0.4);
      if (flash > 0) {
        canvas.drawRect(
          rect,
          Paint()..color = Colors.white.withValues(alpha: 0.85 * flash * flash),
        );
      }
    }
  }

  @override
  bool shouldRepaint(PkVictoryBackdropPainter old) => old.winner != winner;
}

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
      PkVictoryBeats.at(t, PkVictoryBeats.wings, 0.6),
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

/// Fireworks in the sky, drawn behind the winner.
class PkFireworksPainter extends CustomPainter {
  PkFireworksPainter({required this.clock, required this.tint})
    : super(repaint: clock);

  final Animation<double> clock;
  final Color tint;

  /// Launch second, x and y as a share of the screen, and size.
  static const _shells = [
    (1.5, 0.18, 0.16, 1.0),
    (1.8, 0.84, 0.12, 0.85),
    (2.5, 0.12, 0.58, 0.8),
    (2.8, 0.88, 0.5, 1.0),
    (3.4, 0.5, 0.08, 1.1),
    (3.9, 0.2, 0.2, 0.9),
    (4.3, 0.82, 0.2, 1.0),
    (4.9, 0.14, 0.62, 0.9),
    (5.2, 0.86, 0.6, 0.85),
    (5.6, 0.5, 0.1, 1.0),
  ];

  /// First launch to last spark; then the display starts over.
  static const _round = 5.6 + 1.25 - 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final now = clock.value;
    final t = now < 1.5 ? now : 1.5 + (now - 1.5) % _round;
    final paint = Paint()..strokeCap = StrokeCap.round;
    for (var s = 0; s < _shells.length; s++) {
      final (start, x, y, scale) = _shells[s];
      final p = PkVictoryBeats.at(t, start, 1.25);
      if (p <= 0 || p >= 1) continue;
      final grow = Curves.easeOutQuart.transform(p);
      final fade = 1 - Curves.easeInCubic.transform(p);
      final center = Offset(size.width * x, size.height * y);
      final radius = size.width * 0.3 * scale;
      final colors = [
        s.isEven ? PkArenaColors.gold : tint,
        Colors.white,
        s.isEven ? tint : PkArenaColors.gold,
      ];
      for (var i = 0; i < 26; i++) {
        final angle = i * math.pi * 2 / 26 + s;
        final reach = radius * (i % 3 == 0 ? 0.62 : 1) * grow;
        final dir = Offset(math.cos(angle), math.sin(angle));
        final drop = Offset(0, 46 * p * p);
        final tip = center + dir * reach + drop;
        final tail = center + dir * reach * (0.62 + 0.3 * p) + drop * 0.7;
        paint
          ..color = colors[i % 3].withValues(alpha: fade)
          ..strokeWidth = 2.6 * (1 - p * 0.6);
        canvas.drawLine(tail, tip, paint);
        canvas.drawCircle(tip, 2.4 * (1 - p * 0.5), paint);
      }
      final flash = 1 - PkVictoryBeats.at(t, start, 0.25);
      if (flash > 0) {
        canvas.drawCircle(
          center,
          radius * 0.3 * flash,
          Paint()..color = Colors.white.withValues(alpha: flash * 0.7),
        );
      }
    }
  }

  @override
  bool shouldRepaint(PkFireworksPainter old) => old.tint != tint;
}

/// Paper confetti shot from both bottom corners that flutters back down.
class PkConfettiPainter extends CustomPainter {
  PkConfettiPainter({required this.clock, required this.tint})
    : super(repaint: clock);

  final Animation<double> clock;
  final Color tint;

  static final List<_Paper> _papers = _makePapers();

  static List<_Paper> _makePapers() {
    final rng = math.Random(21);
    return List.generate(110, (i) {
      // Three volleys; the last one keeps the air full until the end.
      final volley = i % 3;
      return _Paper(
        left: i.isEven,
        start: PkVictoryBeats.title + volley * 1.1 + rng.nextDouble() * 0.25,
        vx: 0.25 + rng.nextDouble() * 1.5,
        vy: 2.0 + rng.nextDouble() * 1.9,
        fall: 0.13 + rng.nextDouble() * 0.12,
        size: 5 + rng.nextDouble() * 6,
        spin: 3 + rng.nextDouble() * 7,
        phase: rng.nextDouble() * math.pi * 2,
        color: rng.nextInt(5),
        round: rng.nextInt(5) == 0,
      );
    });
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    final colors = [
      PkArenaColors.gold,
      tint,
      Colors.white,
      const Color(0xFFFF7AC8),
      const Color(0xFF7CFFB2),
    ];
    final paint = Paint();
    const drag = 2.1;
    for (final p in _papers) {
      var age = t - p.start;
      if (age <= 0) continue;
      // Thrown up again once it has fallen below the screen.
      age %= (p.vy + p.fall) / (drag * p.fall) + 0.6;
      final slow = (1 - math.exp(-drag * age)) / drag;
      final dx = p.vx * slow * size.width;
      final x =
          (p.left ? -10 + dx : size.width + 10 - dx) +
          math.sin(age * 2.6 + p.phase) * 12;
      final y = size.height * (1 + p.fall * age - (p.vy + p.fall) * slow);
      if (y > size.height + 20) continue;
      final flip = math.cos(age * p.spin + p.phase);
      final base = colors[p.color];
      paint.color = flip < 0 ? Color.lerp(base, Colors.black, 0.28)! : base;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.phase + age * 1.4);
      canvas.scale(1, 0.15 + flip.abs() * 0.85);
      if (p.round) {
        canvas.drawCircle(Offset.zero, p.size * 0.5, paint);
      } else {
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: p.size,
            height: p.size * 1.5,
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(PkConfettiPainter old) => old.tint != tint;
}

class _Paper {
  const _Paper({
    required this.left,
    required this.start,
    required this.vx,
    required this.vy,
    required this.fall,
    required this.size,
    required this.spin,
    required this.phase,
    required this.color,
    required this.round,
  });

  final bool left;
  final double start;
  final double vx;
  final double vy;
  final double fall;
  final double size;
  final double spin;
  final double phase;
  final int color;
  final bool round;
}
