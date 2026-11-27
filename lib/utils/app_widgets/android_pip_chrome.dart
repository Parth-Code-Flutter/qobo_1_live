import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/controllers/live_broadcast_controller.dart';
import 'package:qobo_one_live/app/user_flow/messages/chat_voice_call/controllers/chat_voice_call_controller.dart';
import 'package:qobo_one_live/services/pip/android_pip.dart';
import 'package:qobo_one_live/utils/app_widgets/app_user_avatar.dart';
import 'package:qobo_one_live/utils/text_utils/app_text.dart';
import 'package:qobo_one_live/utils/text_utils/text_styles.dart';

/// Hides room or call chrome while Android PiP is showing, and keeps it mounted
/// so coming back restores the same screen.
class PipOffstage extends StatelessWidget {
  const PipOffstage({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Offstage(offstage: AndroidPip.isInPip.value, child: child),
    );
  }
}

/// Arms PiP for the screen that owns this widget. Does not draw anything.
class AndroidPipRouteArm extends StatefulWidget {
  const AndroidPipRouteArm({super.key, required this.video});

  final bool video;

  @override
  State<AndroidPipRouteArm> createState() => _AndroidPipRouteArmState();
}

class _AndroidPipRouteArmState extends State<AndroidPipRouteArm> {
  @override
  void initState() {
    super.initState();
    AndroidPip.armIfCurrent(video: widget.video);
  }

  @override
  void didUpdateWidget(covariant AndroidPipRouteArm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.video != widget.video) {
      AndroidPip.armIfCurrent(video: widget.video);
    }
  }

  @override
  void dispose() {
    AndroidPip.disarmIfLeft();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      const IgnorePointer(child: SizedBox.shrink());
}

/// Square card for an audio room, a video party room, or a voice call.
class AndroidPipCard extends StatelessWidget {
  const AndroidPipCard({
    super.key,
    required this.name,
    this.imageUrl,
    required this.label,
  });

  final String name;
  final String? imageUrl;
  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF4A1868), Color(0xFF140818)],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final avatar = (constraints.biggest.shortestSide * 0.42).clamp(
            36.0,
            88.0,
          );
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppUserAvatar(
                    name: name,
                    imageUrl: imageUrl,
                    size: avatar,
                  ),
                  SizedBox(height: avatar * 0.12),
                  SemiBoldText(
                    text: name.trim().isEmpty ? label : name,
                    fontSize: TextStyles.k14FontSize,
                    color: Colors.white,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    align: TextAlign.center,
                  ),
                  const SizedBox(height: 2),
                  AppText(
                    text: label,
                    fontSize: TextStyles.k10FontSize,
                    color: Colors.white70,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    align: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Sits on top of a party room. Live video stays clear so the camera shows.
class RoomAndroidPipCover extends StatelessWidget {
  const RoomAndroidPipCover({super.key});

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Obx(() {
        if (!Get.isRegistered<LiveBroadcastController>()) {
          return const IgnorePointer(child: SizedBox.shrink());
        }
        final controller = Get.find<LiveBroadcastController>();
        // Live video keeps the camera. Party rooms and audio keep a small card,
        // because their seats are our own overlay and would not fit the window.
        final showCard = AndroidPip.isInPip.value &&
            (controller.isAudioVideoRoom || !controller.isVideoRoom);
        if (!showCard) return const IgnorePointer(child: SizedBox.shrink());
        final label = controller.isAudioRoom ? 'Audio room' : 'Video room';
        return AndroidPipCard(
          name: controller.hostName.value,
          imageUrl: controller.hostAvatarUrl.value,
          label: label,
        );
      }),
    );
  }
}

/// Voice calls have no video surface, so PiP shows the person instead.
class CallAndroidPipCover extends StatelessWidget {
  const CallAndroidPipCover({super.key});

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Obx(() {
        if (!Get.isRegistered<ChatVoiceCallController>()) {
          return const IgnorePointer(child: SizedBox.shrink());
        }
        final controller = Get.find<ChatVoiceCallController>();
        if (!AndroidPip.isInPip.value || controller.isVideo.value) {
          return const IgnorePointer(child: SizedBox.shrink());
        }
        return AndroidPipCard(
          name: controller.peerName.value,
          imageUrl: controller.peerAvatar.value,
          label: 'Voice call',
        );
      }),
    );
  }
}
