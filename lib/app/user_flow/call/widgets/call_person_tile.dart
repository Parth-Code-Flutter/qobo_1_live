import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/app/user_flow/call/controllers/calls_tab_controller.dart';
import 'package:qobo_one_live/constants/app_light_theme.dart';
import 'package:qobo_one_live/services/chat/chat_call_service.dart';
import 'package:qobo_one_live/utils/app_widgets/app_user_avatar.dart';
import 'package:qobo_one_live/utils/text_utils/app_text.dart';
import 'package:qobo_one_live/utils/text_utils/text_styles.dart';

/// Green of voice calls and of people who are online.
const callGreen = Color(0xFF16B877);

/// A person with voice and video call buttons; the rest opens their profile.
class CallPersonTile extends GetView<CallsTabController> {
  const CallPersonTile({
    super.key,
    required this.name,
    required this.seed,
    required this.avatar,
    required this.online,
    required this.details,
    required this.onCall,
    this.nameColor = AppLightUi.title,
    this.voice = true,
    this.video = true,
  });

  final String name;
  final String seed;
  final String avatar;
  final bool online;
  final List<Widget> details;
  final ValueChanged<ChatCallType> onCall;
  final Color nameColor;
  final bool voice;
  final bool video;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => controller.openProfile(seed),
      child: _tile(),
    );
  }

  Widget _tile() {
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(9),
      decoration: AppLightUi.cardDecoration(),
      child: Row(
        children: [
          Stack(
            children: [
              FramedUserAvatar(
                name: name,
                imageUrl: avatar.isEmpty ? null : avatar,
                frameSeed: seed,
                size: 42,
                fontSize: TextStyles.k12FontSize,
              ),
              if (online)
                Positioned(
                  right: 3,
                  bottom: 3,
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: callGreen,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SemiBoldText(
                  text: name,
                  fontSize: TextStyles.k14FontSize,
                  color: nameColor,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                ...details,
              ],
            ),
          ),
          _callButton(
            'Voice call $name',
            Icons.call_rounded,
            voice ? callGreen : null,
            () => onCall(ChatCallType.voice),
          ),
          _callButton(
            'Video call $name',
            Icons.videocam_rounded,
            video ? AppLightUi.violet : null,
            () => onCall(ChatCallType.video),
          ),
        ],
      ),
    );
  }

  /// Greyed out without a [color].
  Widget _callButton(
    String label,
    IconData icon,
    Color? color,
    VoidCallback onTap,
  ) {
    return Obx(
      // Greyed out, it still must not open the profile.
      () => GestureDetector(
        onTap: () {},
        child: IconButton(
          tooltip: label,
          onPressed: controller.isStartingCall.value || color == null
              ? null
              : onTap,
          icon: CircleAvatar(
            radius: 20,
            backgroundColor: (color ?? AppLightUi.muted).withValues(
              alpha: 0.12,
            ),
            child: Icon(icon, size: 20, color: color ?? AppLightUi.muted),
          ),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 46, height: 48),
        ),
      ),
    );
  }
}

class CallDetailText extends StatelessWidget {
  const CallDetailText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => AppText(
    text: text,
    fontSize: TextStyles.k10FontSize,
    color: AppLightUi.subtitle,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
  );
}

class CallSpinner extends StatelessWidget {
  const CallSpinner({super.key});

  @override
  Widget build(BuildContext context) => const Center(
    child: CircularProgressIndicator(color: AppLightUi.pink, strokeWidth: 2),
  );
}

/// Shown in place of an empty list.
class CallMessage extends StatelessWidget {
  const CallMessage(this.icon, this.title, this.text, {super.key});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 36),
    child: Column(
      children: [
        // Rings around the icon, like a phone that rings.
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppLightUi.violet.withValues(alpha: 0.07),
          ),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppLightUi.violet.withValues(alpha: 0.13),
            ),
            child: Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppLightUi.ctaGradient,
              ),
              child: Icon(icon, size: 32, color: Colors.white),
            ),
          ),
        ),
        const SizedBox(height: 16),
        SemiBoldText(
          text: title,
          fontSize: TextStyles.k16FontSize,
          color: AppLightUi.title,
          align: TextAlign.center,
        ),
        const SizedBox(height: 4),
        AppText(
          text: text,
          fontSize: TextStyles.k12FontSize,
          color: AppLightUi.subtitle,
          align: TextAlign.center,
        ),
      ],
    ),
  );
}
