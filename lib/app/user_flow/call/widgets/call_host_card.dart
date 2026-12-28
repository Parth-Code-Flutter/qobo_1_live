import 'package:flutter/material.dart';
import 'package:qobo_one_live/app/user_flow/call/models/call_host.dart';
import 'package:qobo_one_live/constants/app_light_theme.dart';
import 'package:qobo_one_live/services/chat/chat_call_service.dart';
import 'package:qobo_one_live/utils/app_widgets/safe_network_avatar.dart';
import 'package:qobo_one_live/utils/text_utils/app_text.dart';
import 'package:qobo_one_live/utils/text_utils/text_styles.dart';

const _violet = Color(0xFF6E5AF7);
const _pink = Color(0xFFFA136F);
const _orange = Color(0xFFFF6A3D);

/// A live host with Audio Call and Video Call buttons.
///
/// Anywhere else on the card opens the room; without [onCall] the buttons are
/// greyed out.
class CallHostCard extends StatelessWidget {
  const CallHostCard({
    super.key,
    required this.host,
    required this.inBattle,
    required this.onOpen,
    required this.onCall,
  });

  final CallHost host;
  final bool inBattle;
  final VoidCallback onOpen;
  final ValueChanged<ChatCallType>? onCall;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onOpen,
      child: _card(),
    );
  }

  Widget _card() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: AppLightUi.cardDecoration(radius: 18),
      child: Row(
        children: [
          _photo(),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: SemiBoldText(
                            text: host.name,
                            fontSize: TextStyles.k14FontSize,
                            color: AppLightUi.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        // Shrinks with large text, so the name keeps room.
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 98),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: _badge(),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const CircleAvatar(
                          radius: 3.5,
                          backgroundColor: Color(0xFFF0365B),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: AppText(
                            text: host.status,
                            fontSize: TextStyles.k12FontSize,
                            color: AppLightUi.body,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _button(
                      'Audio Call',
                      Icons.call_rounded,
                      _violet,
                      ChatCallType.voice,
                    ),
                    const SizedBox(width: 8),
                    _button(
                      'Video Call',
                      Icons.videocam_rounded,
                      _pink,
                      ChatCallType.video,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _photo() {
    const size = 74.0;
    return SizedBox(
      width: size + 6,
      height: size + 14,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_violet, _pink],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(17),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: SafeNetworkAvatar(
                  url: host.avatar,
                  size: size - 4,
                  fallback: Container(
                    width: size - 4,
                    height: size - 4,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      gradient: AppLightUi.ctaGradient,
                    ),
                    child: SemiBoldText(
                      text: host.name.characters.first.toUpperCase(),
                      fontSize: 28,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF9A4DFF), _pink],
                ),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: const SemiBoldText(
                text: 'LIVE',
                fontSize: TextStyles.k10FontSize,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _badge() {
    final (label, icon, color) = inBattle
        ? ('PK Battle', Icons.local_fire_department_rounded, _orange)
        : switch (host.category) {
            CallCategory.audio => ('Audio Room', Icons.mic_rounded, _violet),
            CallCategory.live => ('Live Video', Icons.live_tv_rounded, _pink),
            _ => ('Video Room', Icons.videocam_rounded, _pink),
          };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppText(
            text: label,
            fontSize: TextStyles.k10FontSize,
            color: AppLightUi.title,
          ),
          const SizedBox(width: 3),
          Icon(icon, size: 13, color: color),
        ],
      ),
    );
  }

  Widget _button(String label, IconData icon, Color color, ChatCallType type) {
    final isVideo = type == ChatCallType.video;
    final call = (isVideo ? host.acceptsVideo : host.acceptsVoice)
        ? onCall
        : null;
    final rate = isVideo ? host.videoRate : host.voiceRate;
    final price = rate == null
        ? null
        : '${rate.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}'
              ' ${rate == 1 ? 'coin' : 'coins'}/sec';
    return Expanded(
      child: Semantics(
        label: '$label ${host.name}',
        value: price,
        button: true,
        enabled: call != null,
        excludeSemantics: true,
        child: Material(
          color: call == null ? color.withValues(alpha: 0.45) : color,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            // Greyed out, it still must not open the room.
            onTap: () => call?.call(type),
            child: Container(
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              alignment: Alignment.center,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  children: [
                    Icon(icon, size: 17, color: Colors.white),
                    const SizedBox(width: 5),
                    Column(
                      children: [
                        SemiBoldText(
                          text: label,
                          fontSize: TextStyles.k12FontSize,
                          color: Colors.white,
                        ),
                        if (price != null)
                          AppText(
                            text: price,
                            fontSize: 9,
                            color: Colors.white,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CallCategoryIcon extends StatelessWidget {
  const CallCategoryIcon(this.category, {super.key});

  final CallCategory category;

  @override
  Widget build(BuildContext context) => switch (category) {
    CallCategory.pk => const CustomPaint(
      size: Size.square(24),
      painter: _SwordsPainter(),
    ),
    CallCategory.all => ShaderMask(
      shaderCallback: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [_violet, _pink],
      ).createShader,
      child: const Icon(Icons.grid_view_rounded, size: 24, color: Colors.white),
    ),
    CallCategory.audio => const Icon(
      Icons.mic_rounded,
      size: 24,
      color: _violet,
    ),
    CallCategory.video => const Icon(
      Icons.videocam_rounded,
      size: 24,
      color: _orange,
    ),
    CallCategory.live => const Icon(
      Icons.live_tv_rounded,
      size: 24,
      color: _pink,
    ),
  };
}

/// Two crossed swords; Material has no such icon.
class _SwordsPainter extends CustomPainter {
  const _SwordsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    _sword(canvas, _violet);
    canvas
      ..translate(24, 0)
      ..scale(-1, 1);
    _sword(canvas, _pink);
  }

  /// Point at the top left, grip at the bottom right.
  void _sword(Canvas canvas, Color color) {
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
  bool shouldRepaint(_SwordsPainter oldDelegate) => false;
}
