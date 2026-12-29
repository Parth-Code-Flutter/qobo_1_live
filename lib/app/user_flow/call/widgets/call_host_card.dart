import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qobo_one_live/app/user_flow/call/models/call_host.dart';
import 'package:qobo_one_live/services/chat/chat_call_service.dart';
import 'package:qobo_one_live/utils/app_widgets/safe_network_avatar.dart';
import 'package:qobo_one_live/utils/text_utils/app_text.dart';
import 'package:qobo_one_live/utils/text_utils/text_styles.dart';

/// The two colours of a kind of room, on its filter and on its cards.
(Color, Color) callCategoryColors(CallCategory category) => switch (category) {
  CallCategory.all => (const Color(0xFF7A45F2), const Color(0xFFE0309B)),
  CallCategory.audio => (const Color(0xFF4B35DE), const Color(0xFF9A45F5)),
  CallCategory.video => (const Color(0xFF8A2FE0), const Color(0xFFEE2F8B)),
  CallCategory.pk => (const Color(0xFFE0451F), const Color(0xFFC81D86)),
  CallCategory.live => (const Color(0xFFCB1874), const Color(0xFFEE3A58)),
};

/// A live host as a ringing call: a round photo that sends out call rings, a
/// voice wave, and Audio Call and Video Call buttons.
///
/// Anywhere else on the card opens the room; without [onCall] the buttons are
/// greyed out. [flipped] puts the photo on the right.
class CallHostCard extends StatefulWidget {
  const CallHostCard({
    super.key,
    required this.host,
    required this.inBattle,
    required this.onOpen,
    required this.onCall,
    this.flipped = false,
  });

  final CallHost host;
  final bool inBattle;
  final bool flipped;
  final VoidCallback onOpen;
  final ValueChanged<ChatCallType>? onCall;

  @override
  State<CallHostCard> createState() => _CallHostCardState();
}

class _CallHostCardState extends State<CallHostCard>
    with SingleTickerProviderStateMixin {
  late final _ring = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
    // Where it rests when the phone asks for less motion.
    value: 0.35,
  );

  CallHost get host => widget.host;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _ring.stop();
    } else if (!_ring.isAnimating) {
      _ring.repeat();
    }
  }

  @override
  void dispose() {
    _ring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (from, to) = callCategoryColors(
      widget.inBattle ? CallCategory.pk : host.category,
    );
    const round = Radius.circular(66);
    const soft = Radius.circular(34);
    // Round like the photo on its side.
    final shape = widget.flipped
        ? const BorderRadius.horizontal(left: soft, right: round)
        : const BorderRadius.horizontal(left: round, right: soft);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onOpen,
      child: RepaintBoundary(
        child: Container(
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(
            borderRadius: shape,
            gradient: LinearGradient(
              begin: widget.flipped ? Alignment.topRight : Alignment.topLeft,
              end: widget.flipped
                  ? Alignment.bottomLeft
                  : Alignment.bottomRight,
              colors: [from, to],
            ),
            boxShadow: [
              BoxShadow(
                color: Color.lerp(from, to, 0.5)!.withValues(alpha: 0.36),
                blurRadius: 16,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: shape,
            child: LayoutBuilder(
              builder: (_, box) {
                final small = box.maxWidth < 330;
                final photo = small ? 78.0 : 92.0;
                return CustomPaint(
                  painter: _RingsPainter(
                    _ring,
                    photo: photo,
                    flipped: widget.flipped,
                  ),
                  child: _content(small: small, photo: photo, ink: from),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _content({
    required bool small,
    required double photo,
    required Color ink,
  }) {
    final children = [
      const SizedBox(width: _RingsPainter.side),
      _photo(photo, ink),
      SizedBox(width: small ? 10 : 14),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _nameRow(),
            const SizedBox(height: 2),
            _statusRow(small: small),
            const SizedBox(height: 11),
            Row(
              children: [
                _button('Audio', Icons.call_rounded, ChatCallType.voice, ink),
                SizedBox(width: small ? 7 : 9),
                _button(
                  'Video',
                  Icons.videocam_rounded,
                  ChatCallType.video,
                  ink,
                ),
              ],
            ),
          ],
        ),
      ),
      SizedBox(width: small ? 12 : 16),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: widget.flipped ? children.reversed.toList() : children,
      ),
    );
  }

  Widget _nameRow() {
    return Row(
      children: [
        Flexible(
          child: SemiBoldText(
            text: host.name,
            fontSize: TextStyles.k18FontSize,
            color: Colors.white,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (host.isVerified)
          const Padding(
            padding: EdgeInsets.only(left: 5),
            child: Icon(
              Icons.verified_rounded,
              size: 19,
              color: Colors.white,
              semanticLabel: 'Verified',
            ),
          ),
      ],
    );
  }

  Widget _statusRow({required bool small}) {
    return Row(
      children: [
        if (!small) ...[
          CustomPaint(size: const Size(17, 14), painter: _VoicePainter(_ring)),
          const SizedBox(width: 6),
        ],
        Expanded(
          child: AppText(
            text: host.status,
            fontSize: TextStyles.k12FontSize,
            color: Colors.white,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _photo(double size, Color ink) {
    return SizedBox(
      width: size,
      height: size + 8,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Container(
            width: size,
            height: size,
            padding: const EdgeInsets.all(3),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
            ),
            child: ClipOval(
              child: SafeNetworkAvatar(
                url: host.avatar,
                size: size - 6,
                fallback: Container(
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFFFFC2DA),
                        Color(0xFFFF8FC0),
                        Color(0xFFC59BFF),
                      ],
                    ),
                  ),
                  child: SemiBoldText(
                    text: host.name.characters.first.toUpperCase(),
                    fontSize: 38,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
          Positioned(bottom: 0, child: _tag(ink)),
        ],
      ),
    );
  }

  Widget _tag(Color ink) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(11),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.18),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.inBattle)
          const Text('🔥', style: TextStyle(fontSize: 11, height: 1.2))
        else
          const CircleAvatar(radius: 3.5, backgroundColor: Color(0xFF22C568)),
        const SizedBox(width: 4),
        SemiBoldText(
          text: widget.inBattle ? 'PK' : 'LIVE',
          fontSize: TextStyles.k10FontSize,
          color: ink,
        ),
      ],
    ),
  );

  Widget _button(String label, IconData icon, ChatCallType type, Color ink) {
    final isVideo = type == ChatCallType.video;
    final call = (isVideo ? host.acceptsVideo : host.acceptsVoice)
        ? widget.onCall
        : null;
    final rate = isVideo ? host.videoRate : host.voiceRate;
    final amount = rate?.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
    return Expanded(
      child: Semantics(
        label: '$label Call ${host.name}',
        value: amount == null
            ? null
            : '$amount ${rate == 1 ? 'coin' : 'coins'}/sec',
        button: true,
        enabled: call != null,
        excludeSemantics: true,
        child: Opacity(
          opacity: call == null ? 0.45 : 1,
          child: _CallButton(
            label: label,
            icon: icon,
            // Video is the solid one, voice is see-through.
            ink: isVideo ? ink : null,
            // Greyed out, it still must not open the room.
            onTap: () => call?.call(type),
          ),
        ),
      ),
    );
  }
}

/// Call rings spreading from the photo, over soft voice bars.
class _RingsPainter extends CustomPainter {
  _RingsPainter(this.ring, {required this.photo, required this.flipped})
    : super(repaint: ring);

  /// From the edge of the card to the photo.
  static const side = 14.0;

  final Animation<double> ring;
  final double photo;
  final bool flipped;

  @override
  void paint(Canvas canvas, Size size) {
    if (flipped) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    final bars = Paint()
      ..color = Colors.white.withValues(alpha: 0.09)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    final start = side + photo + 22;
    for (var x = start; x < size.width; x += 11) {
      final wave =
          math.sin(x * 0.045 + ring.value * 2 * math.pi) *
          math.sin(x * 0.021 + 1);
      final half = 7 + wave.abs() * size.height * 0.36;
      canvas.drawLine(
        Offset(x, size.height / 2 - half),
        Offset(x, size.height / 2 + half),
        bars,
      );
    }
    // The photo sits 4 above the middle, its tag hangs below.
    final center = Offset(side + photo / 2, size.height / 2 - 4);
    for (var i = 0; i < 3; i++) {
      final t = (ring.value + i / 3) % 1;
      canvas.drawCircle(
        center,
        photo / 2 + t * 58,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.24 * (1 - t) * (1 - t)),
      );
      canvas.drawCircle(
        center,
        photo / 2 + t * 58,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Colors.white.withValues(alpha: 0.5 * (1 - t)),
      );
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) =>
      old.photo != photo || old.flipped != flipped;
}

/// Four small bars that move like a voice.
class _VoicePainter extends CustomPainter {
  _VoicePainter(this.ring) : super(repaint: ring);

  final Animation<double> ring;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final wave = math.sin(ring.value * 6 * math.pi + i * 1.7);
      final height = size.height * (0.55 + 0.4 * wave);
      final x = 1.3 + i * (size.width - 2.6) / 3;
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x, size.height - height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_VoicePainter old) => false;
}

/// A pill that dips while pressed: white with [ink], or see-through without.
class _CallButton extends StatefulWidget {
  const _CallButton({
    required this.label,
    required this.icon,
    required this.ink,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color? ink;
  final VoidCallback onTap;

  @override
  State<_CallButton> createState() => _CallButtonState();
}

class _CallButtonState extends State<_CallButton> {
  var _down = false;

  void _press(bool down) => setState(() => _down = down);

  @override
  Widget build(BuildContext context) {
    final solid = widget.ink != null;
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => _press(true),
      onTapUp: (_) => _press(false),
      onTapCancel: () => _press(false),
      child: AnimatedScale(
        scale: _down ? 0.93 : 1,
        duration: const Duration(milliseconds: 110),
        child: Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(21),
            color: Colors.white.withValues(alpha: solid ? 1 : 0.2),
            border: Border.all(
              color: Colors.white.withValues(alpha: solid ? 1 : 0.75),
              width: 1.3,
            ),
          ),
          child: LayoutBuilder(
            builder: (_, box) => FittedBox(
              fit: BoxFit.scaleDown,
              // "Audio" on a small phone, so the text stays big.
              child: _content(
                box.maxWidth >= 88 ? '${widget.label} Call' : widget.label,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(String label) {
    final color = widget.ink ?? Colors.white;
    return Row(
      children: [
        Icon(widget.icon, size: 19, color: color),
        const SizedBox(width: 6),
        SemiBoldText(
          text: label,
          fontSize: TextStyles.k12FontSize,
          color: color,
        ),
      ],
    );
  }
}

class CallCategoryIcon extends StatelessWidget {
  const CallCategoryIcon(this.category, {super.key, required this.color});

  final CallCategory category;
  final Color color;

  static const _size = 22.0;

  @override
  Widget build(BuildContext context) => switch (category) {
    CallCategory.pk => CustomPaint(
      size: const Size.square(_size),
      painter: _SwordsPainter(color),
    ),
    CallCategory.all => _icon(Icons.grid_view_rounded),
    CallCategory.audio => _icon(Icons.mic_rounded),
    CallCategory.video => _icon(Icons.videocam_rounded),
    CallCategory.live => _icon(Icons.smart_display_rounded),
  };

  Widget _icon(IconData icon) => Icon(icon, size: _size, color: color);
}

/// Two crossed swords; Material has no such icon.
class _SwordsPainter extends CustomPainter {
  const _SwordsPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    _sword(canvas);
    canvas
      ..translate(24, 0)
      ..scale(-1, 1);
    _sword(canvas);
  }

  /// Point at the top left, grip at the bottom right.
  void _sword(Canvas canvas) {
    final paint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawPath(
        Path()
          ..moveTo(3, 3)
          ..lineTo(7, 3.6)
          ..lineTo(17, 13.8)
          ..lineTo(13.8, 17)
          ..lineTo(3.6, 7)
          ..close(),
        paint,
      )
      ..drawLine(
        const Offset(18.6, 13.4),
        const Offset(13.4, 18.6),
        paint..strokeWidth = 2,
      )
      ..drawLine(
        const Offset(16.6, 16.6),
        const Offset(20.6, 20.6),
        paint..strokeWidth = 2.6,
      );
  }

  @override
  bool shouldRepaint(_SwordsPainter oldDelegate) => oldDelegate.color != color;
}
