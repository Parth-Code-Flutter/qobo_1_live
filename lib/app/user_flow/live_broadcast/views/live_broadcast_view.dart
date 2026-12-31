import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/constants/icon_constants.dart';
import 'package:qobo_one_live/constants/color_constants.dart';
import 'package:qobo_one_live/constants/zego_config.dart';
import 'package:qobo_one_live/services/pip/android_pip.dart';
import 'package:qobo_one_live/services/user_session_controller.dart';
import 'package:qobo_one_live/utils/app_widgets/android_pip_chrome.dart';
import 'package:qobo_one_live/utils/app_widgets/app_coin_icon.dart';
import 'package:qobo_one_live/utils/app_widgets/dock_gift_icon.dart';
import 'package:qobo_one_live/utils/app_widgets/dock_pk_icon.dart';
import 'package:qobo_one_live/utils/app_widgets/dock_svga_icon.dart';
import 'package:qobo_one_live/utils/app_widgets/app_spaces.dart';
import 'package:qobo_one_live/utils/app_widgets/app_text_field.dart';
import 'package:qobo_one_live/utils/app_widgets/app_user_avatar.dart';
import 'package:qobo_one_live/utils/app_widgets/role_badge.dart';
import 'package:qobo_one_live/utils/app_widgets/svip_badge_chip.dart';
import 'package:qobo_one_live/utils/pauses_for_call.dart';
import 'package:qobo_one_live/utils/session_earnings_utils.dart';
import 'package:qobo_one_live/utils/text_utils/app_text.dart';
import 'package:qobo_one_live/utils/text_utils/text_styles.dart';
import 'package:qobo_one_live/utils/ui_utils/live_heart_reaction_overlay.dart';
import 'package:qobo_one_live/utils/zego_engine_utils.dart';
import 'package:qobo_one_live/utils/zego_live_id_utils.dart';
import 'package:zego_express_engine/zego_express_engine.dart' as express;
import 'package:zego_uikit_prebuilt_call/zego_uikit_prebuilt_call.dart' as call;
import 'package:zego_uikit_prebuilt_live_streaming/zego_uikit_prebuilt_live_streaming.dart';
import 'package:zego_uikit_signaling_plugin/zego_uikit_signaling_plugin.dart';

import '../../pk_battle/controllers/pk_v1_controller.dart';
import '../controllers/live_broadcast_controller.dart';
import '../widgets/audio_room_stage_overlay.dart';
import '../widgets/live_room_pk_stage_slot.dart';
import '../widgets/room_options_sheet.dart';

class LiveBroadcastView extends GetView<LiveBroadcastController> {
  const LiveBroadcastView({super.key});

  static const Color _surface = Color(0xE626104F);
  static const Color _surfaceSoft = Color(0xB324103F);
  static const Color _accent = Color(0xFFFF3F7F);
  static const Color _accentPurple = Color(0xFF8E1B85);

  @override
  Widget build(BuildContext context) {
    controller.scheduleMyEntryPlayback();
    _ensureZegoScreenUtil(context);
    if (controller.isAudioVideoRoom) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: _buildGroupCallRoom(),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Obx(() {
            final pkActive = controller.isInRoomPkActive;
            final cameraEnabled = !controller.isCameraOff.value;
            final pip = AndroidPip.isInPip.value;
            return Stack(
              fit: StackFit.expand,
              children: [
                // Keep Zego live engine mounted; hide full-screen host feed during PK.
                // PiP shows that same feed so the window is not an empty PK layout.
                Positioned.fill(
                  child: IgnorePointer(
                    ignoring: pkActive && !pip,
                    child: Opacity(
                      opacity: (pkActive && !pip) ? 0 : 1,
                      child: _buildMainVideoBackground(
                        cameraEnabled: cameraEnabled,
                        yieldCanvasToPk: pkActive && !pip,
                      ),
                    ),
                  ),
                ),
                if (pkActive && !pip)
                  const Positioned.fill(child: LiveRoomPkBattleBackdrop()),
              ],
            );
          }),
          Obx(() {
            if (controller.isVideoRoom || !controller.canOpenZego) {
              return const SizedBox.shrink();
            }
            return Positioned.fill(child: _buildAudioRoomStage());
          }),
          Obx(() {
            if (controller.isInRoomPkActive || AndroidPip.isInPip.value) {
              return const SizedBox.shrink();
            }
            return const Positioned.fill(child: _LiveOverlayScrim());
          }),
          if (controller.isLiveStreamingSession)
            Positioned.fill(
              child: PipOffstage(child: LiveHeartReactionLayer()),
            ),
          PipOffstage(
            child: SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                Obx(() {
                  // During PK the stage owns top chrome (logo / gifters / tug bar).
                  if (controller.isInRoomPkActive) {
                    return const SizedBox(height: 4);
                  }
                  return _buildTopHeader();
                }),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: controller.isLiveStreamingSession
                        ? controller.onLiveVideoTap
                        : null,
                    child: LiveRoomPkStageSlot(
                      minHeight: 280,
                      maxHeightCap: 660,
                    ),
                  ),
                ),
                _buildChatList(),
                _buildBottomControls(context),
              ],
            ),
          ),
          ),
          AndroidPipRouteArm(video: controller.isLiveStreamingSession),
          const RoomAndroidPipCover(),
        ],
      ),
    );
  }

  void _ensureZegoScreenUtil(BuildContext context) {
    if (MediaQuery.maybeOf(context) == null) return;
    try {
      final _ = ZegoScreenUtil().screenWidth;
    } catch (_) {
      try {
        ZegoScreenUtil.init(context);
      } catch (_) {}
    }
  }

  Widget _buildGroupCallRoom() {
    final userSession = Get.find<UserSessionController>();
    final rawUserId = userSession.userId.isNotEmpty
        ? userSession.userId
        : 'user_${userSession.hashCode}';
    final currentUserId = ZegoLiveIdUtils.sanitizeUserId(rawUserId);
    final currentUserName = userSession.displayName.isNotEmpty
        ? userSession.displayName
        : 'User';

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: _StableZegoGroupCall(
            userId: currentUserId,
            userName: currentUserName,
            isVideoRoom: controller.isVideoRoom,
            shouldReportExit: _shouldReportGroupCallExit,
            configBuilder: _buildGroupCallConfig,
          ),
        ),
        // Audio + video party rooms share the same seat grid overlay
        // (host on seat 1, empty seats, invite / request / floor strip).
        // Kept mounted while PiP is up so seats are unchanged on the way back.
        const Positioned.fill(
          child: PipOffstage(child: AudioRoomStageOverlay()),
        ),
        Obx(() {
          if (AndroidPip.isInPip.value) return const SizedBox.shrink();
          final canOpenCall =
              controller.canOpenZego && controller.roomId.value.isNotEmpty;
          if (canOpenCall) return const SizedBox.shrink();
          if (controller.isVideoRoom) {
            return Positioned.fill(child: _buildConnectionIssueState());
          }
          return _buildAudioRoomConnectionBanner();
        }),
        const AndroidPipRouteArm(video: false),
        const RoomAndroidPipCover(),
      ],
    );
  }

  bool _shouldReportGroupCallExit(call.ZegoCallEndReason reason) {
    // Host rooms are ended only after the explicit hang-up confirmation.
    // Zego may emit lifecycle end events during reconnects or internal rebuilds.
    if (controller.isHost.value) return false;

    // Zego can emit `abandoned` when a call auto-closes during connection
    // checks. Do not end backend rooms for that case; it makes new rooms
    // disappear from lists even though the host did not intentionally end them.
    if (reason == call.ZegoCallEndReason.abandoned) return false;

    if (reason == call.ZegoCallEndReason.localHangUp ||
        reason == call.ZegoCallEndReason.kickOut) {
      return true;
    }

    // Viewers should still report leave when the host/room ends remotely.
    return reason == call.ZegoCallEndReason.remoteHangUp;
  }

  Widget _buildAudioRoomConnectionBanner() {
    return Positioned(
      left: 16,
      right: 16,
      bottom: 108,
      child: SafeArea(
        minimum: const EdgeInsets.only(bottom: 4),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: kColorWhite.withValues(alpha: 0.08)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.22),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              const Icon(
                Icons.wifi_tethering_rounded,
                color: _accent,
                size: 18,
              ),
              Spacing.h8,
              Expanded(
                child: AppText(
                  text: controller.connectionIssue.value.isEmpty
                      ? 'Connecting audio...'
                      : controller.connectionIssue.value,
                  fontSize: TextStyles.k12FontSize,
                  color: kColorWhite.withValues(alpha: 0.78),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Spacing.h8,
              TextButton(
                onPressed: controller.leaveRoom,
                style: TextButton.styleFrom(
                  minimumSize: const Size(56, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  backgroundColor: _accentPurple,
                  foregroundColor: kColorWhite,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const SemiBoldText(
                  text: 'Back',
                  fontSize: TextStyles.k12FontSize,
                  color: kColorWhite,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  call.ZegoUIKitPrebuiltCallConfig _buildGroupCallConfig(bool isVideoRoom) {
    // Rooms are backed by the ZEGOCLOUD Voice & Video Call product in group
    // mode. Audio rooms join without camera; video rooms join with camera.
    final config = isVideoRoom
        ? call.ZegoUIKitPrebuiltCallConfig.groupVideoCall()
        : call.ZegoUIKitPrebuiltCallConfig.groupVoiceCall();

    final fallbackTitle = isVideoRoom ? 'Video Room' : 'Audio Room';
    final roomTitle = controller.streamTitle.value.isNotEmpty
        ? controller.streamTitle.value
        : fallbackTitle;

    config
      // Camera stays off until beauty is armed. Starting preview first makes
      // the free filters ignore this device.
      ..turnOnCameraWhenJoining = false
      ..turnOnMicrophoneWhenJoining = !controller.isMicMuted.value
      ..useSpeakerWhenJoining = true
      ..enableAccidentalTouchPrevention = false
      ..duration.isVisible = false
      ..user.requiredUsers.enabled = false
      // Hide Zego's default stacked gallery — we render seats ourselves.
      ..audioVideoView.containerBuilder = _buildHiddenPartyRoomVideoContainer
      ..audioVideoView.showUserNameOnView = false
      ..audioVideoView.showMicrophoneStateOnView = false
      ..audioVideoView.showCameraStateOnView = false
      ..topMenuBar = call.ZegoCallTopMenuBarConfig(
        title: roomTitle,
        style: call.ZegoCallMenuBarStyle.dark,
        hideAutomatically: true,
        isVisible: false,
        buttons: const [],
      )
      ..bottomMenuBar = call.ZegoCallBottomMenuBarConfig(
        style: call.ZegoCallMenuBarStyle.dark,
        hideAutomatically: true,
        isVisible: false,
        maxCount: 5,
        // Custom AudioRoomStageOverlay owns mic / cam / gift / leave.
        buttons: const [],
      );

    // Android PiP is armed by [AndroidPip], not Zego, so party-room chrome
    // can collapse to the small card without Zego also shrinking the activity.
    if (Platform.isAndroid) {
      config.pip.enableWhenBackground = false;
    }

    return config;
  }

  /// Keeps the Zego call engine running while our seat grid shows video tiles.
  Widget? _buildHiddenPartyRoomVideoContainer(
    BuildContext context,
    List<ZegoUIKitUser> allUsers,
    List<ZegoUIKitUser> audioVideoUsers,
    ZegoAudioVideoView Function(ZegoUIKitUser) audioVideoViewCreator,
  ) {
    return const SizedBox.shrink();
  }

  Widget _buildMainVideoBackground({
    required bool cameraEnabled,
    bool yieldCanvasToPk = false,
  }) {
    final userSession = Get.find<UserSessionController>();
    final fallbackUserId = userSession.userId.isNotEmpty
        ? userSession.userId
        : 'user_${userSession.hashCode}';
    final currentUserId = controller.isLiveStreamingSession
        ? controller.liveZegoUserId
        : ZegoLiveIdUtils.sanitizeUserId(fallbackUserId);
    final currentUserName = userSession.displayName.isNotEmpty
        ? userSession.displayName
        : 'Host';
    final liveId = controller.liveZegoRoomId.trim();
    final zegoAppId = controller.liveZegoAppId;
    final zegoAppSign = controller.liveZegoAppSign;
    final zegoToken = controller.liveZegoToken;
    final useAppSignMode = controller.liveZegoUseAppSignMode;
    final useTokenMode = controller.liveZegoUseTokenMode;
    final publishStreamId = controller.livePublishStreamId;
    final playStreamId = controller.livePlayStreamId;
    final liveSessionKey = ValueKey(
      [
        'zego_live_engine',
        controller.isLiveStreamingSession ? 'live' : 'room',
        controller.isHost.value ? 'host' : 'audience',
        useTokenMode ? 'token' : 'app_sign',
        zegoAppId,
        currentUserId,
        liveId,
        controller.isHost.value ? publishStreamId : playStreamId,
      ].join('_'),
    );

    return SizedBox.expand(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (controller.isLiveStreamingSession)
            _StableZegoExpressLiveStreaming(
              key: liveSessionKey,
              userId: currentUserId,
              userName: currentUserName,
              liveId: liveId,
              appId: zegoAppId,
              appSign: zegoAppSign,
              token: zegoToken,
              useAppSignMode: useAppSignMode,
              useTokenMode: useTokenMode,
              isHost: controller.isHost.value,
              cameraEnabled: cameraEnabled,
              yieldCanvasToPk: yieldCanvasToPk,
              publishStreamId: publishStreamId,
              playStreamId: playStreamId,
              hostName: controller.hostName.value,
              hostAvatarUrl: controller.hostAvatarUrl.value,
            )
          else
            _StableZegoLiveStreaming(
              key: liveSessionKey,
              userId: currentUserId,
              userName: currentUserName,
              liveId: liveId,
              appId: zegoAppId,
              appSign: zegoAppSign,
              isHost: controller.isHost.value,
              isAudioVideoRoom: controller.isAudioVideoRoom,
              isVideoRoom: controller.isVideoRoom,
              isLiveStreamingSession: controller.isLiveStreamingSession,
              hostName: controller.hostName.value,
              hostAvatarUrl: controller.hostAvatarUrl.value,
            ),
          if (controller.isLiveStreamingSession &&
              controller.isHost.value &&
              !cameraEnabled)
            Positioned.fill(
              child: _LiveCameraOffCover(
                name: controller.hostName.value,
                avatarUrl: controller.hostAvatarUrl.value,
              ),
            ),
          // Live stream video is rendered inside Zego's containerBuilder.
          // Do not overlay LiveHostVideoFill — that hid the real stream (black).
          Obx(() {
            if (!controller.canOpenZego || liveId.isEmpty) {
              return Positioned.fill(child: _buildConnectionIssueState());
            }
            if (controller.isZegoConnected.value) {
              return const SizedBox.shrink();
            }
            return Positioned.fill(
              child: _LiveConnectingCover(
                name: controller.hostName.value,
                avatarUrl: controller.hostAvatarUrl.value,
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildAudioRoomStage() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF5A0D64), Color(0xFF101E69), Color(0xFF0B143F)],
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 118, 18, 150),
          child: Obx(() {
            final participants = _audioParticipants();
            return GridView.builder(
              physics: const BouncingScrollPhysics(),
              itemCount: participants.length + 1,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 22,
                crossAxisSpacing: 14,
                childAspectRatio: 0.78,
              ),
              itemBuilder: (context, index) {
                if (index == participants.length) {
                  return _AudioRoomPlusTile(onTap: controller.openViewersSheet);
                }
                final participant = participants[index];
                return _AudioRoomParticipantTile(
                  name: participant['name']?.toString() ?? 'Member',
                  avatarUrl: participant['avatarUrl']?.toString(),
                  avatarFrameUrl: participant['avatarFrameUrl']?.toString(),
                  isHost: participant['isHost'] == true,
                  isSpeaking:
                      index == 1 || participant['isCurrentUser'] == true,
                  isMuted: participant['isHost'] != true && index != 1,
                );
              },
            );
          }),
        ),
      ),
    );
  }

  List<Map<String, dynamic>> _audioParticipants() {
    final participants = <Map<String, dynamic>>[];
    participants.add({
      'name': controller.hostName.value,
      'avatarUrl': controller.hostAvatarUrl.value,
      'avatarFrameUrl': controller.hostAvatarFrameUrl.value,
      'isHost': true,
    });

    for (final viewer in controller.liveViewers) {
      final name = viewer['name']?.toString() ?? '';
      final isHost = viewer['isHost'] == true;
      if (isHost || name.trim().isEmpty) continue;
      participants.add(Map<String, dynamic>.from(viewer));
    }

    return participants.take(11).toList();
  }

  Widget _buildConnectionIssueState() {
    return Container(
      color: Colors.black,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Center(
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: kColorWhite.withValues(alpha: 0.08)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.wifi_tethering_error_rounded,
                color: _accent,
                size: 42,
              ),
              Spacing.v12,
              const SemiBoldText(
                text: 'Unable to join live',
                fontSize: TextStyles.k18FontSize,
                color: kColorWhite,
                align: TextAlign.center,
              ),
              Spacing.v8,
              Obx(
                () => AppText(
                  text: controller.connectionIssue.value,
                  fontSize: TextStyles.k12FontSize,
                  color: kColorWhite.withValues(alpha: 0.72),
                  align: TextAlign.center,
                ),
              ),
              Spacing.v16,
              SizedBox(
                width: double.infinity,
                height: 44,
                child: TextButton(
                  onPressed: controller.leaveRoom,
                  style: TextButton.styleFrom(
                    backgroundColor: _accentPurple,
                    foregroundColor: kColorWhite,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const SemiBoldText(
                    text: 'Back',
                    fontSize: TextStyles.k14FontSize,
                    color: kColorWhite,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 390;
          final earningsMaxWidth = (constraints.maxWidth * 0.17).clamp(
            52.0,
            isCompact ? 64.0 : 72.0,
          );
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: _hostSummaryCard(compact: isCompact)),
                  SizedBox(width: isCompact ? 6 : 10),
                  _topActions(
                    compact: isCompact,
                    earningsMaxWidth: earningsMaxWidth,
                  ),
                ],
              ),
              if (controller.isLiveStreamingSession) ...[
                const SizedBox(height: 8),
                Obx(
                  () => Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _coinEarningsPill(compact: true),
                      _liveTimerChip(
                        icon: Icons.fiber_manual_record_rounded,
                        label: 'LIVE',
                        value: controller.liveElapsedLabel.value,
                        compact: isCompact,
                        colors: const [Color(0xFFFF3B5C), Color(0xFFFF7A45)],
                      ),
                      _liveTimerChip(
                        icon: Icons.timer_outlined,
                        label: 'Time spent',
                        value: controller.apiLiveElapsedLabel.value,
                        compact: isCompact,
                        colors: const [Color(0xFF7C5CFF), Color(0xFF29C7FF)],
                      ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _hostSummaryCard({bool compact = false}) {
    return Obx(() {
      final subtitle = compact
          ? controller.likesLabel.value
          : '${controller.likesLabel.value}  •  ${controller.roomType.value}';

      return GestureDetector(
        onTap: controller.openHostProfileSheet,
        behavior: HitTestBehavior.opaque,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(compact ? 20 : 24),
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: EdgeInsets.all(compact ? 6 : 8),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(0xFF2C075C).withValues(alpha: 0.86),
                  const Color(0xFF2C075C).withValues(alpha: 0.8),
                  const Color(0xFF361030).withValues(alpha: 0.78),
                ],
              ),
              borderRadius: BorderRadius.circular(compact ? 20 : 24),
              border: Border.all(
                color: const Color(0xFFFF5CA8).withValues(alpha: 0.24),
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFF3F7F).withValues(alpha: 0.18),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    KeyedSubtree(
                      key: controller.hostGiftFlyKey,
                      child: FramedUserAvatar(
                        name: controller.hostName.value,
                        imageUrl: controller.hostAvatarUrl.value,
                        frameUrl: controller.hostAvatarFrameUrl.value,
                        frameSeed: controller.receiverId.value.isNotEmpty
                            ? controller.receiverId.value
                            : controller.hostName.value,
                        size: compact ? 36 : 40,
                        fontSize: compact
                            ? TextStyles.k10FontSize
                            : TextStyles.k12FontSize,
                      ),
                    ),
                    Positioned(
                      right: compact ? -1 : -2,
                      bottom: compact ? -1 : 0,
                      child: Container(
                        width: 11,
                        height: 11,
                        decoration: BoxDecoration(
                          color: const Color(0xFF35F27A),
                          shape: BoxShape.circle,
                          border: Border.all(color: _surface, width: 2),
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(width: compact ? 7 : 10),
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SemiBoldText(
                        text: controller.hostName.value,
                        fontSize: compact
                            ? TextStyles.k14FontSize
                            : TextStyles.k16FontSize,
                        color: kColorWhite,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Spacing.v2,
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: RoleBadge(
                          role: _liveHostRole(),
                          userId: controller.isHost.value
                              ? Get.find<UserSessionController>().userId
                              : controller.receiverId.value,
                          useMyRole: controller.isHost.value,
                          compact: true,
                        ),
                      ),
                      Spacing.v2,
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.favorite, color: _accent, size: 14),
                          Spacing.h4,
                          Flexible(
                            child: AppText(
                              text: subtitle,
                              fontSize: compact ? 9 : TextStyles.k10FontSize,
                              color: kColorWhite.withValues(alpha: 0.72),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (!controller.isHost.value) ...[Spacing.h8, _followButton()],
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _followButton() {
    return Obx(() {
      final following = controller.isFollowingHost.value;
      return GestureDetector(
        onTap: controller.toggleFollowHost,
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: following
                ? null
                : const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFE12BC5), _accentPurple],
                  ),
            color: following ? Colors.white12 : null,
            border: following
                ? Border.all(color: kColorWhite.withValues(alpha: 0.2))
                : null,
          ),
          child: Icon(
            following ? Icons.check_rounded : Icons.add_rounded,
            color: kColorWhite,
            size: 22,
          ),
        ),
      );
    });
  }

  Widget _topActions({bool compact = false, double? earningsMaxWidth}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _viewerCountPill(compact: compact),
        SizedBox(width: compact ? 5 : 8),
        if (!controller.isLiveStreamingSession) ...[
          _coinEarningsPill(compact: compact, maxWidth: earningsMaxWidth),
          SizedBox(width: compact ? 5 : 8),
        ],
        // Host: end stream (power). Audience on live: close → listing.
        Obx(() {
          final isLiveAudience =
              controller.isLiveStreamingSession && !controller.isHost.value;
          if (isLiveAudience) {
            return _topIconButton(
              Icons.close_rounded,
              compact: compact,
              iconColor: kColorWhite,
              colors: const [Color(0xFF223044), Color(0xFF111827)],
              borderColor: const Color(0xFF8DA2C5).withValues(alpha: 0.22),
              onTap: controller.leaveRoom,
            );
          }
          return _topIconButton(
            Icons.power_settings_new_rounded,
            compact: compact,
            iconColor: const Color(0xFFFF3B5C),
            colors: const [Color(0xFF251227), Color(0xFF111827)],
            borderColor: const Color(0xFFFF3B5C).withValues(alpha: 0.34),
            glowColor: const Color(0xFFFF3B5C).withValues(alpha: 0.22),
            onTap: controller.leaveRoom,
          );
        }),
      ],
    );
  }

  Widget _liveTimerChip({
    required IconData icon,
    required String label,
    required String value,
    required bool compact,
    required List<Color> colors,
  }) {
    return Container(
      height: compact ? 25 : 28,
      padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 10),
      decoration: BoxDecoration(
        color: const Color(0xB323084C),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.first.withValues(alpha: 0.38)),
        boxShadow: [
          BoxShadow(
            color: colors.first.withValues(alpha: 0.20),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ShaderMask(
            shaderCallback: (bounds) => LinearGradient(
              colors: colors,
            ).createShader(Rect.fromLTWH(0, 0, bounds.width, bounds.height)),
            child: Icon(icon, color: kColorWhite, size: compact ? 11 : 13),
          ),
          const SizedBox(width: 5),
          SemiBoldText(
            text: label,
            fontSize: compact ? 8 : TextStyles.k10FontSize,
            color: kColorWhite.withValues(alpha: 0.82),
          ),
          const SizedBox(width: 5),
          SemiBoldText(
            text: value,
            fontSize: compact ? TextStyles.k10FontSize : TextStyles.k12FontSize,
            color: kColorWhite,
          ),
        ],
      ),
    );
  }

  Widget _viewerCountPill({bool compact = false}) {
    return Obx(
      () => GestureDetector(
        onTap: controller.openViewersSheet,
        child: Container(
          height: compact ? 36 : 42,
          padding: EdgeInsets.only(
            left: compact ? 7 : 8,
            right: compact ? 11 : 13,
          ),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF492080), Color(0xFF260B51)],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: const Color(0xFF8DD7FF).withValues(alpha: 0.36),
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF38BDF8).withValues(alpha: 0.22),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _topMiniIconBubble(
                icon: Icons.people_alt_rounded,
                compact: compact,
                colors: const [Color(0xFF90E7FF), Color(0xFF6D7CFF)],
              ),
              SizedBox(width: compact ? 5 : 6),
              SemiBoldText(
                text: controller.viewerCount.value.toString(),
                fontSize: compact
                    ? TextStyles.k12FontSize
                    : TextStyles.k14FontSize,
                color: kColorWhite,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _coinEarningsPill({bool compact = false, double? maxWidth}) {
    return Obx(() {
      final amount = SessionEarningsUtils.formatAmountForPill(
        controller.sessionEarnings.displayCoins,
      );
      final pill = ConstrainedBox(
        key: controller.sessionEarningsBadgeKey,
        constraints: BoxConstraints(
          maxWidth: maxWidth == null
              ? (compact ? 78 : 88)
              : (maxWidth + 14).clamp(68.0, 96.0).toDouble(),
        ),
        child: Container(
          height: compact ? 36 : 42,
          padding: EdgeInsets.only(
            left: compact ? 7 : 8,
            right: compact ? 10 : 12,
          ),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF2A2112), Color(0xFF10141D)],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: const Color(0xFFFFC14A).withValues(alpha: 0.42),
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFFA10A).withValues(alpha: 0.22),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _coinMiniBubble(compact: compact),
              SizedBox(width: compact ? 5 : 6),
              Flexible(
                child: SemiBoldText(
                  text: amount,
                  fontSize: compact
                      ? TextStyles.k12FontSize
                      : TextStyles.k14FontSize,
                  color: kColorWhite,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      );

      if (!controller.isHost.value) return pill;
      return GestureDetector(
        onTap: controller.openSessionEarningsDialog,
        child: pill,
      );
    });
  }

  Widget _topMiniIconBubble({
    required IconData icon,
    required bool compact,
    required List<Color> colors,
  }) {
    final size = compact ? 24.0 : 28.0;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        boxShadow: [
          BoxShadow(
            color: colors.last.withValues(alpha: 0.32),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Icon(icon, color: kColorWhite, size: compact ? 14 : 16),
    );
  }

  Widget _coinMiniBubble({required bool compact}) {
    final size = compact ? 24.0 : 28.0;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFD56A), Color(0xFFFF8A00)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFFA10A).withValues(alpha: 0.34),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: AppCoinIcon(size: compact ? 13 : 15, color: kColorWhite),
    );
  }

  Widget _topIconButton(
    IconData icon, {
    bool compact = false,
    Color iconColor = kColorWhite,
    List<Color> colors = const [Color(0xE6223042), Color(0xD9121720)],
    Color? borderColor,
    Color? glowColor,
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: compact ? 36 : 42,
        height: compact ? 36 : 42,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ),
          shape: BoxShape.circle,
          border: Border.all(
            color: borderColor ?? kColorWhite.withValues(alpha: 0.12),
          ),
          boxShadow: [
            BoxShadow(
              color: glowColor ?? Colors.black.withValues(alpha: 0.22),
              blurRadius: glowColor == null ? 14 : 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Icon(icon, color: iconColor, size: compact ? 19 : 22),
      ),
    );
  }

  /// Chat, with the PK cards beside it while a battle is on.
  Widget _buildChatList() {
    return Obx(() {
      final pkActive =
          controller.isInRoomPkActive && Get.isRegistered<PkV1Controller>();
      return SizedBox(
        height: pkActive ? 146 : 170,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: _buildChatMessages(pkActive: pkActive)),
            if (pkActive)
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: SizedBox(
                  width: 134,
                  child: LiveRoomPkSidePanel(
                    controller: Get.find<PkV1Controller>(),
                    onGift: controller.isHost.value
                        ? null
                        : controller.openLiveStreamGiftSheet,
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }

  static const _chatInitialColors = [
    Color(0xFF2F6BFF),
    Color(0xFF1FAE4B),
    Color(0xFFA02BE0),
    Color(0xFFF08A00),
    Color(0xFFE6309A),
  ];

  /// Coloured circle with the sender's first letter, as on the PK design.
  Widget _chatInitial(String sender) {
    final name = sender.trim();
    return Container(
      width: 20,
      height: 20,
      margin: const EdgeInsets.only(right: 7),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color:
            _chatInitialColors[name.codeUnits.fold(0, (a, b) => a + b) %
                _chatInitialColors.length],
      ),
      child: Text(
        name.isEmpty ? '?' : name.characters.first.toUpperCase(),
        textScaler: TextScaler.noScaling,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 11,
          height: 1,
        ),
      ),
    );
  }

  Widget _buildChatMessages({required bool pkActive}) {
    return SizedBox.expand(
      child: Padding(
        padding: EdgeInsets.only(left: 12, right: pkActive ? 8 : 56),
        child: Obx(
          () => controller.chatMessages.isEmpty
              ? Align(
                  alignment: Alignment.bottomLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: _surfaceSoft,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: AppText(
                      text: controller.isZegoConnected.value
                          ? 'Say hi to everyone...'
                          : 'Connecting to live room...',
                      fontSize: TextStyles.k12FontSize,
                      color: kColorWhite.withValues(alpha: 0.72),
                    ),
                  ),
                )
              : ListView.separated(
                  reverse: true, // Auto-scroll to bottom behavior
                  padding: const EdgeInsets.only(top: 12),
                  itemCount: controller.chatMessages.length,
                  separatorBuilder: (_, __) => Spacing.v6,
                  itemBuilder: (_, index) {
                    // Because list is reversed, we access elements from end
                    final actualIndex =
                        controller.chatMessages.length - 1 - index;
                    final msg = controller.chatMessages[actualIndex];
                    final sender = msg['sender'] ?? '';
                    final text = msg['message'] ?? '';
                    final isSystem = msg['isSystem'] ?? false;
                    final isTranslated = msg['isTranslated'] ?? false;
                    final translation = msg['translation'] ?? '';

                    final displayMessage =
                        isTranslated && translation.isNotEmpty
                        ? translation
                        : text;

                    return Align(
                      alignment: Alignment.centerLeft,
                      child: GestureDetector(
                        onTap: () {
                          if (!isSystem) {
                            controller.translateMessage(actualIndex);
                          }
                        },
                        child: Container(
                          padding: pkActive
                              ? const EdgeInsets.fromLTRB(6, 5, 12, 5)
                              : const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                          decoration: BoxDecoration(
                            color: isSystem
                                ? const Color(0xCC4E2E90)
                                : _surfaceSoft,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: msg['isSvip'] == true
                                  ? const Color(0xFFFFD700)
                                  : isSystem
                                  ? const Color(0xFF9D71EF)
                                  : Colors.white.withValues(alpha: 0.12),
                              width: msg['isSvip'] == true ? 1.4 : 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (pkActive && !isSystem)
                                _chatInitial(sender.toString()),
                              if (msg['isSvip'] == true) ...[
                                const SvipBadgeChip(compact: true),
                                const SizedBox(width: 6),
                              ],
                              Flexible(
                                child: RichText(
                                  text: TextSpan(
                                    children: [
                                      TextSpan(
                                        text: isSystem ? '' : '$sender: ',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: sender == 'You'
                                              ? const Color(0xFFFF8AC0)
                                              : const Color(0xFFFF79B4),
                                          fontSize: 13,
                                        ),
                                      ),
                                      TextSpan(
                                        text: displayMessage,
                                        style: TextStyle(
                                          color: isSystem
                                              ? Colors.amberAccent
                                              : kColorWhite,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (!isSystem && translation.isNotEmpty) ...[
                                Spacing.h6,
                                Icon(
                                  Icons.translate_rounded,
                                  size: 12,
                                  color: isTranslated
                                      ? kColorPrimary
                                      : Colors.white38,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }

  Widget _buildBottomControls(BuildContext context) {
    final isLive = controller.isLiveStreamingSession;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isLive) ...[
            // The PK stage has its own audience strip.
            Obx(
              () => controller.isInRoomPkActive
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _buildLiveAudienceList(context),
                    ),
            ),
            LayoutBuilder(
              builder: (context, constraints) {
                return Obx(() {
                  final actions = _liveStreamActionButtons(
                    context,
                    compact: true,
                    // Share needs the width of a normal phone.
                    showShare:
                        controller.isInRoomPkActive &&
                        constraints.maxWidth >= 360,
                  );
                  // Keep a usable composer on narrow screens and at large text sizes.
                  final inline =
                      constraints.maxWidth >= 120 + actions.length * 48 &&
                      MediaQuery.textScalerOf(context).scale(14) <= 18;
                  if (!inline) {
                    return Column(
                      children: [
                        _buildChatInputField(),
                        const SizedBox(height: 8),
                        Wrap(spacing: 8, runSpacing: 8, children: actions),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: _buildChatInputField()),
                      for (final action in actions) ...[
                        const SizedBox(width: 4),
                        action,
                      ],
                    ],
                  );
                });
              },
            ),
          ] else ...[
            Row(
              children: [
                Expanded(child: _buildChatInputField()),
                Spacing.h10,
                ..._partyRoomActionButtons(context),
              ],
            ),
            Spacing.v10,
            Row(children: [const Spacer(), _bottomViewerStrip(context)]),
          ],
        ],
      ),
    );
  }

  Widget _buildChatInputField() {
    return AppTextField(
      controller: controller.chatTextController,
      hintText: controller.isInRoomPkActive ? 'Say something…' : 'Say hi…',
      fillColor: _surface,
      inputBorderRadius: BorderRadius.circular(24),
      borderColor: kColorWhite.withValues(alpha: 0.06),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      textStyle: TextStyles.kRegularPoppins(colors: kColorWhite, fontSize: 14),
      hintStyle: TextStyles.kRegularPoppins(
        colors: Colors.white54,
        fontSize: 14,
      ),
      // Live-stream comment emoji — temporarily disabled.
      // prefix: IconButton(
      //   tooltip: 'Emoji',
      //   onPressed: controller.openCommentEmojiPicker,
      //   padding: EdgeInsets.zero,
      //   constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      //   icon: Icon(
      //     Icons.emoji_emotions_outlined,
      //     color: kColorWhite.withValues(alpha: 0.85),
      //     size: 22,
      //   ),
      // ),
      suffix: _sendButton(),
      // The keyboard's own send key did nothing.
      textInputAction: TextInputAction.send,
      onSubmitted: (_) => controller.sendMessage(),
    );
  }

  List<Widget> _liveStreamActionButtons(
    BuildContext context, {
    required bool compact,
    bool showShare = false,
  }) {
    return [
      // Audience can gift during live and PK. Hosts cannot.
      if (!controller.isHost.value)
        _bottomActionIcon(
          kGiftIcon,
          color: _accent,
          compact: compact,
          onTap:
              controller.isLiveStreamingSession || controller.isInRoomPkActive
              ? controller.openLiveStreamGiftSheet
              : controller.openGiftsSheet,
        ),
      Tooltip(
        message: 'Lucky',
        child: _bottomActionIcon(
          Icons.auto_awesome_rounded,
          color: const Color(0xFF58D99B),
          compact: compact,
          onTap: controller.openLuckyPreviewSheet,
        ),
      ),
      // Games are hidden for now.
      // Tooltip(
      //   message: 'Games',
      //   child: _bottomActionIcon(
      //     Icons.sports_esports_rounded,
      //     color: const Color(0xFFFF8AD8),
      //     compact: compact,
      //     onTap: controller.openRoomGames,
      //   ),
      // ),
      // PK stays off the bar once a battle is already open.
      if (controller.isHost.value && !controller.isInRoomPkActive)
        _bottomActionIcon(
          Icons.flash_on_rounded,
          color: const Color(0xFFFFC857),
          compact: compact,
          onTap: controller.openPkV1Arena,
        ),
      if (showShare)
        Tooltip(
          message: 'Share',
          child: _bottomActionIcon(
            Icons.reply_rounded,
            compact: compact,
            onTap: controller.shareRoom,
          ),
        ),
      _bottomActionIcon(
        Icons.more_horiz_rounded,
        compact: compact,
        onTap: () {
          Get.bottomSheet(
            RoomOptionsSheet(
              isHost: controller.isHost.value,
              isVideoRoom: controller.isVideoRoom,
            ),
            backgroundColor: Colors.transparent,
          );
        },
      ),
    ];
  }

  List<Widget> _partyRoomActionButtons(BuildContext context) {
    return [
      Obx(() {
        if (controller.isInRoomPkActive && controller.isHost.value) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: _bottomActionIcon(
            kGiftIcon,
            color: _accent,
            onTap: controller.openGiftsSheet,
          ),
        );
      }),
      Tooltip(
        message: 'Lucky',
        child: _bottomActionIcon(
          Icons.auto_awesome_rounded,
          color: const Color(0xFF58D99B),
          onTap: controller.openLuckyPreviewSheet,
        ),
      ),
      Spacing.h8,
      _bottomActionIcon(
        Icons.emoji_emotions_rounded,
        color: const Color(0xFFFFD84D),
        onTap: controller.openEmojiSheet,
      ),
      // Games are hidden for now.
      // Spacing.h8,
      // Tooltip(
      //   message: 'Games',
      //   child: _bottomActionIcon(
      //     Icons.sports_esports_rounded,
      //     color: const Color(0xFFFF8AD8),
      //     onTap: controller.openRoomGames,
      //   ),
      // ),
      Obx(() {
        if (!controller.isHost.value || controller.isInRoomPkActive) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(left: 8),
          child: _bottomActionIcon(
            Icons.flash_on_rounded,
            color: const Color(0xFFFFC857),
            onTap: controller.openPkV1Arena,
          ),
        );
      }),
      Spacing.h8,
      _bottomActionIcon(
        Icons.more_horiz_rounded,
        onTap: () {
          Get.bottomSheet(
            RoomOptionsSheet(
              isHost: controller.isHost.value,
              isVideoRoom: controller.isVideoRoom,
            ),
            backgroundColor: Colors.transparent,
          );
        },
      ),
    ];
  }

  Widget _sendButton() {
    return IconButton(
      icon: const Icon(Icons.send_rounded, color: kColorWhite, size: 22),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      onPressed: controller.sendMessage,
    );
  }

  String _liveHostRole() {
    if (controller.isHost.value &&
        Get.isRegistered<UserSessionController>()) {
      return Get.find<UserSessionController>().effectiveRole;
    }
    for (final viewer in controller.liveViewers) {
      if (viewer['isHost'] == true) {
        final role = viewer['role']?.toString().trim() ?? '';
        if (role.isNotEmpty && role != 'null') return role;
      }
    }
    return 'host';
  }

  Widget _buildLiveAudienceList(BuildContext context) {
    return Obx(() {
      final viewers = controller.liveViewers
          .where((viewer) => viewer['isHost'] != true)
          .take(4)
          .toList(growable: false);
      if (viewers.isEmpty) return const SizedBox.shrink();

      return Align(
        alignment: Alignment.centerRight,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final viewer in viewers) ...[
              _LiveAudienceAvatarButton(
                viewer: viewer,
                onTap: () => controller.openViewerProfile(viewer),
              ),
              if (viewer != viewers.last) const SizedBox(width: 8),
            ],
          ],
        ),
      );
    });
  }

  Widget _bottomActionIcon(
    IconData icon, {
    Color? color,
    bool active = true,
    bool compact = false,
    VoidCallback? onTap,
  }) {
    final size = compact ? 44.0 : 50.0;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: active
                ? (icon == kGiftIcon
                      ? const [Color(0xFFCE2BCB), Color(0xFF7C24CA)]
                      : icon == Icons.sports_esports_rounded
                      ? const [Color(0xFFFF6AD5), Color(0xFF7B5CFF)]
                      : const [Color(0xFF51218A), Color(0xFF2A0B58)])
                : const [Color(0xCC54253E), Color(0xCC351D2B)],
          ),
          shape: BoxShape.circle,
          border: Border.all(color: kColorWhite.withValues(alpha: 0.18)),
        ),
        child: icon == kGiftIcon
            ? DockGiftIcon(size: compact ? 30 : 36)
            : icon == Icons.flash_on_rounded
            ? Center(child: DockPkIcon(size: compact ? 32 : 38))
            : icon == Icons.auto_awesome_rounded
            ? Center(
                child: DockSvgaIcon(
                  asset: DockSvgaIcon.lucky,
                  size: compact ? 32 : 38,
                  fallback: Icons.auto_awesome_rounded,
                  fallbackColor: color ?? const Color(0xFF58D99B),
                ),
              )
            : icon == Icons.emoji_emotions_rounded
            ? Center(
                child: DockSvgaIcon(
                  asset: DockSvgaIcon.emoji,
                  size: compact ? 32 : 38,
                  fallback: Icons.emoji_emotions_rounded,
                  fallbackColor: color ?? const Color(0xFFFFD84D),
                ),
              )
            : icon == Icons.sports_esports_rounded
            ? Center(
                child: DockSvgaIcon(
                  asset: DockSvgaIcon.games,
                  size: compact ? 40 : 46,
                  fallback: Icons.sports_esports_rounded,
                  fallbackColor: color ?? const Color(0xFFFF8AD8),
                ),
              )
            : Icon(
                icon,
                color: color ?? kColorWhite,
                size: compact ? 22 : 24,
              ),
      ),
    );
  }

  Widget _bottomViewerStrip(BuildContext context) {
    return Obx(() {
      final viewers = controller.liveViewers
          .where((viewer) => viewer['isHost'] != true)
          .toList();
      final chatViewers = viewers
          .where((viewer) => viewer['isCurrentUser'] != true)
          .take(4)
          .toList();
      final visibleViewers = chatViewers.isNotEmpty
          ? chatViewers
          : viewers.take(3).toList();

      if (visibleViewers.isEmpty) {
        return GestureDetector(
          onTap: controller.openViewersSheet,
          child: _ViewerOvalShell(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.people_alt_rounded,
                  color: kColorWhite.withValues(alpha: 0.86),
                  size: 18,
                ),
                Spacing.h6,
                const SemiBoldText(
                  text: 'Viewers',
                  fontSize: TextStyles.k10FontSize,
                  color: kColorWhite,
                ),
              ],
            ),
          ),
        );
      }

      return _ViewerOvalShell(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var index = 0; index < visibleViewers.length; index++) ...[
              _ViewerAvatarButton(
                viewer: visibleViewers[index],
                onTap: () {
                  final viewer = visibleViewers[index];
                  if (viewer['isCurrentUser'] == true) {
                    controller.openViewersSheet();
                    return;
                  }
                  controller.openChatWithViewer(context, viewer);
                },
              ),
              if (index != visibleViewers.length - 1) Spacing.h6,
            ],
            if (controller.liveViewers.length > visibleViewers.length) ...[
              Spacing.h8,
              GestureDetector(
                onTap: controller.openViewersSheet,
                child: Container(
                  height: 30,
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: kColorWhite.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(
                      color: kColorWhite.withValues(alpha: 0.08),
                    ),
                  ),
                  child: SemiBoldText(
                    text:
                        '+${controller.liveViewers.length - visibleViewers.length}',
                    fontSize: TextStyles.k10FontSize,
                    color: kColorWhite,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    });
  }
}

class _LiveAudienceAvatarButton extends StatelessWidget {
  const _LiveAudienceAvatarButton({required this.viewer, required this.onTap});

  final Map<String, dynamic> viewer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = viewer['name']?.toString().trim().isNotEmpty == true
        ? viewer['name'].toString().trim()
        : 'Viewer';
    final avatarUrl = viewer['avatarUrl']?.toString();
    final frameUrl = viewer['avatarFrameUrl']?.toString();

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xD9141B29),
          border: Border.all(color: kColorWhite.withValues(alpha: 0.08)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.22),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: FramedUserAvatar(
          name: name,
          imageUrl: avatarUrl,
          frameUrl: frameUrl,
          frameSeed: viewer['targetId']?.toString() ?? name,
          size: 32,
          fontSize: TextStyles.k10FontSize,
        ),
      ),
    );
  }
}

class _ViewerOvalShell extends StatelessWidget {
  const _ViewerOvalShell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 190),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xD9141B29),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: kColorWhite.withValues(alpha: 0.10)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _ViewerAvatarButton extends StatelessWidget {
  const _ViewerAvatarButton({required this.viewer, required this.onTap});

  final Map<String, dynamic> viewer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = viewer['name']?.toString().trim().isNotEmpty == true
        ? viewer['name'].toString()
        : 'Viewer';
    final avatarUrl = viewer['avatarUrl']?.toString();

    return GestureDetector(
      onTap: onTap,
      child: FramedUserAvatar(
        name: name,
        imageUrl: avatarUrl,
        frameUrl: viewer['avatarFrameUrl']?.toString(),
        frameSeed: viewer['targetId']?.toString() ?? name,
        size: 28,
        fontSize: TextStyles.k10FontSize,
      ),
    );
  }
}

class _LiveOverlayScrim extends StatelessWidget {
  const _LiveOverlayScrim();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFF260850).withValues(alpha: 0.55),
              Colors.transparent,
              Colors.transparent,
              const Color(0xFF1B0738).withValues(alpha: 0.72),
            ],
            stops: const [0, 0.22, 0.56, 1],
          ),
        ),
      ),
    );
  }
}

class _AudioRoomParticipantTile extends StatelessWidget {
  const _AudioRoomParticipantTile({
    required this.name,
    required this.avatarUrl,
    this.avatarFrameUrl,
    required this.isHost,
    required this.isSpeaking,
    required this.isMuted,
  });

  final String name;
  final String? avatarUrl;
  final String? avatarFrameUrl;
  final bool isHost;
  final bool isSpeaking;
  final bool isMuted;

  @override
  Widget build(BuildContext context) {
    final badgeColor = isSpeaking
        ? const Color(0xFF14D96B)
        : const Color(0xFF8E1B85);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: 70,
              height: 70,
              child: FramedUserAvatar(
                name: name,
                imageUrl: avatarUrl,
                frameUrl: avatarFrameUrl,
                frameSeed: name,
                size: 52,
              ),
            ),
            Positioned(
              right: 2,
              bottom: -2,
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: badgeColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF20104A), width: 2),
                ),
                child: Icon(
                  isMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                  color: kColorWhite,
                  size: 14,
                ),
              ),
            ),
          ],
        ),
        Spacing.v8,
        SemiBoldText(
          text: name,
          fontSize: TextStyles.k12FontSize,
          color: isSpeaking ? const Color(0xFF12F287) : kColorWhite,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          align: TextAlign.center,
        ),
        Spacing.v2,
        AppText(
          text: isHost
              ? 'Host'
              : isSpeaking
              ? 'Speaking'
              : 'Member Listen...',
          fontSize: TextStyles.k10FontSize,
          color: kColorWhite.withValues(alpha: 0.68),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          align: TextAlign.center,
        ),
      ],
    );
  }
}

class _AudioRoomPlusTile extends StatelessWidget {
  const _AudioRoomPlusTile({this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(
              color: kColorWhite.withValues(alpha: 0.12),
              shape: BoxShape.circle,
              border: Border.all(color: kColorWhite.withValues(alpha: 0.10)),
            ),
            child: const Icon(Icons.add_rounded, color: kColorWhite, size: 34),
          ),
          Spacing.v8,
          const SemiBoldText(
            text: 'Invite',
            fontSize: TextStyles.k12FontSize,
            color: kColorWhite,
            align: TextAlign.center,
          ),
          Spacing.v2,
          AppText(
            text: 'Add member',
            fontSize: TextStyles.k10FontSize,
            color: kColorWhite.withValues(alpha: 0.68),
            align: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// Mounts PrebuiltCall once so Obx rebuilds (login, titles, banners) cannot
/// dispose the native engine and leave a black canvas.
class _StableZegoGroupCall extends StatefulWidget {
  const _StableZegoGroupCall({
    required this.userId,
    required this.userName,
    required this.isVideoRoom,
    required this.shouldReportExit,
    required this.configBuilder,
  });

  final String userId;
  final String userName;
  final bool isVideoRoom;
  final bool Function(call.ZegoCallEndReason reason) shouldReportExit;
  final call.ZegoUIKitPrebuiltCallConfig Function(bool isVideoRoom)
  configBuilder;

  @override
  State<_StableZegoGroupCall> createState() => _StableZegoGroupCallState();
}

class _StableZegoGroupCallState extends State<_StableZegoGroupCall>
    with PausesForCall {
  Widget? _engine;

  /// Removed while a call has the engine, then built again.
  @override
  void onCallTookEngine() {
    Get.find<LiveBroadcastController>().pauseForCall();
    setState(() => _engine = null);
  }

  @override
  void onCallReturnedEngine() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<LiveBroadcastController>();
    return Obx(() {
      final conferenceId = controller.roomId.value;
      final canOpen =
          controller.canOpenZego &&
          conferenceId.isNotEmpty &&
          !ZegoEngineUtils.callHoldsEngine;
      if (_engine == null && canOpen) {
        _engine = call.ZegoUIKitPrebuiltCall(
          key: ValueKey('group_call_$conferenceId'),
          appID: ZegoConfig.roomAppId,
          appSign: ZegoConfig.roomAppSign,
          userID: widget.userId,
          userName: widget.userName,
          callID: conferenceId,
          config: widget.configBuilder(widget.isVideoRoom),
          events: call.ZegoUIKitPrebuiltCallEvents(
            onError: controller.handleGroupCallRoomError,
            room: call.ZegoCallRoomEvents(
              onStateChanged: (state) {
                if (state.reason == ZegoRoomStateChangedReason.Logined ||
                    state.reason == ZegoRoomStateChangedReason.Reconnected) {
                  controller.onGroupCallRoomConnected();
                } else if (state.reason ==
                    ZegoRoomStateChangedReason.LoginFailed) {
                  controller.handleGroupCallRoomLoginFailed(state.errorCode);
                }
              },
            ),
            onHangUpConfirmation: (event, defaultAction) async {
              final confirmed = await defaultAction.call();
              if (!confirmed || !controller.isHost.value) {
                return confirmed;
              }
              return controller.endRoomAfterConfirmedHangUp();
            },
            onCallEnd: (event, defaultAction) {
              // A one-to-one call opened on top. The room is still on.
              if (ZegoEngineUtils.callHoldsEngine) return;
              if (!controller.canProcessGroupCallEnd) return;
              // Everybody else left. The admin still runs this room.
              if (event.reason == call.ZegoCallEndReason.remoteHangUp &&
                  controller.staysWhenAlone) {
                return;
              }
              if (widget.shouldReportExit(event.reason)) {
                controller.reportRoomExit();
              }
              defaultAction.call();
            },
          ),
        );
      }
      return _engine ?? const ColoredBox(color: Colors.black);
    });
  }
}

/// Standalone live streaming renderer backed by Zego Express.
///
/// Live streams use backend-issued `zegoStreaming` payloads:
/// roomId + token + publish/play stream IDs. Keeping this separate from the
/// audio/video room prebuilt widgets prevents room APIs/roles from leaking into
/// the one-to-many live flow.
class _StableZegoExpressLiveStreaming extends StatefulWidget {
  const _StableZegoExpressLiveStreaming({
    super.key,
    required this.userId,
    required this.userName,
    required this.liveId,
    required this.appId,
    required this.appSign,
    required this.token,
    required this.useAppSignMode,
    required this.useTokenMode,
    required this.isHost,
    required this.cameraEnabled,
    required this.yieldCanvasToPk,
    required this.publishStreamId,
    required this.playStreamId,
    required this.hostName,
    this.hostAvatarUrl,
  });

  final String userId;
  final String userName;
  final String liveId;
  final int appId;
  final String appSign;
  final String token;
  final bool useAppSignMode;
  final bool useTokenMode;
  final bool isHost;
  final bool cameraEnabled;

  /// PK panes are showing this camera. Do not bind the hidden full-screen view.
  final bool yieldCanvasToPk;
  final String publishStreamId;
  final String playStreamId;
  final String hostName;
  final String? hostAvatarUrl;

  @override
  State<_StableZegoExpressLiveStreaming> createState() =>
      _StableZegoExpressLiveStreamingState();
}

class _StableZegoExpressLiveStreamingState
    extends State<_StableZegoExpressLiveStreaming>
    with PausesForCall {
  Widget? _canvasView;
  int? _canvasViewId;
  var _starting = false;
  var _loggedIn = false;
  var _mediaStarted = false;
  String? _activePlayStreamId;
  String _status = 'Connecting live stream...';
  Timer? _reconnectTimer;
  var _reconnectAttempts = 0;
  var _stopping = false;
  static const _maxReconnectAttempts = 5;

  LiveBroadcastController get _controller =>
      Get.find<LiveBroadcastController>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_start());
    });
  }

  /// Without this, the closed room looked like a lost network: the reconnect
  /// two seconds later destroyed the engine of the call.
  @override
  void onCallTookEngine() {
    _stopping = true;
    _reconnectTimer?.cancel();
    _unbindExpressCallbacks();
    _loggedIn = false;
    _controller.pauseForCall();
    setState(() {
      _mediaStarted = false;
      _status = 'Paused for your call';
    });
  }

  @override
  void onCallReturnedEngine() {
    _reconnectAttempts = 0;
    unawaited(_restart());
  }

  void _unbindExpressCallbacks() {
    express.ZegoExpressEngine.onRoomStateUpdate = null;
    express.ZegoExpressEngine.onPublisherStateUpdate = null;
    express.ZegoExpressEngine.onPlayerStateUpdate = null;
    express.ZegoExpressEngine.onRoomStreamUpdate = null;
    express.ZegoExpressEngine.onIMRecvBroadcastMessage = null;
    express.ZegoExpressEngine.onPlayerRecvSEI = null;
    express.ZegoExpressEngine.onRoomUserUpdate = null;
  }

  @override
  void didUpdateWidget(covariant _StableZegoExpressLiveStreaming oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changed =
        oldWidget.liveId != widget.liveId ||
        oldWidget.appId != widget.appId ||
        oldWidget.appSign != widget.appSign ||
        oldWidget.token != widget.token ||
        oldWidget.useAppSignMode != widget.useAppSignMode ||
        oldWidget.useTokenMode != widget.useTokenMode ||
        oldWidget.userId != widget.userId ||
        oldWidget.isHost != widget.isHost ||
        oldWidget.publishStreamId != widget.publishStreamId ||
        oldWidget.playStreamId != widget.playStreamId;
    if (changed) {
      unawaited(_restart());
      return;
    }
    if (widget.isHost &&
        oldWidget.cameraEnabled != widget.cameraEnabled &&
        _loggedIn) {
      unawaited(_applyCameraState(widget.cameraEnabled));
    }
    if (oldWidget.yieldCanvasToPk != widget.yieldCanvasToPk &&
        _loggedIn &&
        _canvasViewId != null) {
      if (widget.yieldCanvasToPk) return;
      unawaited(_bindLiveCanvas(_canvasViewId!));
    }
  }

  @override
  void dispose() {
    _reconnectTimer?.cancel();
    unawaited(_stop());
    super.dispose();
  }

  Future<void> _restart() async {
    if (ZegoEngineUtils.callHoldsEngine) return;
    await _stop();
    if (ZegoEngineUtils.callHoldsEngine) return;
    if (mounted) {
      setState(() {
        _canvasView = null;
        _canvasViewId = null;
        _mediaStarted = false;
        _status = 'Connecting live stream...';
      });
    }
    _stopping = false;
    await _start();
  }

  Future<void> _start() async {
    if (_starting || !mounted || _stopping) return;
    _starting = true;

    final roomId = widget.liveId.trim();
    final publishStream = widget.publishStreamId.trim();
    final playStream = widget.playStreamId.trim();

    if (roomId.isEmpty) {
      _fail('Live room id is missing.');
      return;
    }
    if (widget.isHost && publishStream.isEmpty) {
      _fail('Live publish stream id is missing.');
      return;
    }
    if (!widget.isHost && playStream.isEmpty) {
      _fail('Live play stream id is missing.');
      return;
    }

    try {
      _controller.isZegoConnected.value = false;
      _bindExpressCallbacks();

      final loginResult = await _loginRoomWithAuthFallback(roomId);
      if (loginResult != 0) return;
      _loggedIn = true;
      _reconnectAttempts = 0;
      _controller.onExpressLiveRoomLogined();

      final view = await express.ZegoExpressEngine.instance.createCanvasView((
        viewId,
      ) {
        _canvasViewId = viewId;
        unawaited(_startMedia(viewId));
      });

      if (!mounted) return;
      setState(() {
        _canvasView = view;
        _status = widget.isHost
            ? 'Starting camera...'
            : 'Opening host video...';
      });
    } catch (error) {
      _fail('Unable to open live stream: $error');
    } finally {
      _starting = false;
    }
  }

  Future<int> _loginRoomWithAuthFallback(String roomId) async {
    final token = widget.token.trim();
    final appSign = widget.appSign.trim();
    final initialTokenMode = widget.useTokenMode && token.isNotEmpty;
    final canTryToken = token.isNotEmpty;
    final canTryAppSign = appSign.isNotEmpty;

    final attempts = <bool>[initialTokenMode];
    if (initialTokenMode && canTryAppSign) {
      attempts.add(false);
    } else if (!initialTokenMode && widget.useTokenMode && canTryToken) {
      attempts.add(true);
    }

    var lastError = 0;
    final triedModes = <String>[];
    // Stay in single-room mode. This Zego project does not have multi-room
    // enabled, and trying it first returns 1002036, which opens the
    // "Unable to join live" dialog before the host is actually live.
    for (final useTokenMode in attempts) {
      if (ZegoEngineUtils.callHoldsEngine) return -1;
      final mode = useTokenMode ? 'token' : 'appSign';
      triedModes.add(mode);
      final result = await _loginRoomOnce(
        roomId: roomId,
        useTokenMode: useTokenMode,
        multiRoom: false,
      );
      if (ZegoEngineUtils.callHoldsEngine) return -1;
      if (result == 0) {
        debugPrint(
          'Zego live login succeeded: mode=$mode room=$roomId '
          'user=${widget.userId} stream=${widget.isHost ? widget.publishStreamId : widget.playStreamId}',
        );
        _controller.clearConnectionIssue();
        return 0;
      }

      lastError = result;
      debugPrint(
        'Zego live login failed: mode=$mode error=$result room=$roomId '
        'user=${widget.userId} appId=${widget.appId} hasToken=$canTryToken '
        'hasAppSign=$canTryAppSign',
      );

      if (useTokenMode && canTryAppSign) {
        await _resetExpressEngineForRetry();
        continue;
      }
      if (result != 1001004) break;
      await _resetExpressEngineForRetry();
    }

    _fail(
      'Zego room login failed ($lastError). Tried ${triedModes.join(' -> ')}.',
    );
    return lastError;
  }

  Future<int> _loginRoomOnce({
    required String roomId,
    required bool useTokenMode,
    required bool multiRoom,
  }) async {
    final appSign = widget.appSign.trim();
    final token = widget.token.trim();
    try {
      await express.ZegoExpressEngine.destroyEngine();
    } catch (_) {}
    _controller.liveExpressMultiRoom = false;

    // Room mode must be set before the engine starts. Multi-room is only
    // kept when this Zego project allows it; otherwise live stays single-room.
    try {
      await express.ZegoExpressEngine.setRoomMode(
        multiRoom
            ? express.ZegoRoomMode.MultiRoom
            : express.ZegoRoomMode.SingleRoom,
      );
      _controller.liveExpressMultiRoom = multiRoom;
    } catch (_) {}

    final profile = express.ZegoEngineProfile(
      widget.appId,
      // ignore: deprecated_member_use
      express.ZegoScenario.General,
      // Use only one auth method per Zego login attempt.
      appSign: useTokenMode
          ? ''
          : appSign.isEmpty
          ? null
          : appSign,
      enablePlatformView: false,
    );
    await express.ZegoExpressEngine.createEngineWithProfile(profile);

    final roomConfig = express.ZegoRoomConfig.defaultConfig()
      ..isUserStatusNotify = true;
    if (useTokenMode && token.isNotEmpty) {
      roomConfig.token = token;
    }

    final result = await express.ZegoExpressEngine.instance.loginRoom(
      roomId,
      express.ZegoUser(widget.userId, widget.userName),
      config: roomConfig,
    );
    return result.errorCode;
  }

  Future<void> _resetExpressEngineForRetry() async {
    try {
      if (_loggedIn && widget.liveId.trim().isNotEmpty) {
        await express.ZegoExpressEngine.instance.logoutRoom(
          widget.liveId.trim(),
        );
      }
    } catch (_) {}

    try {
      await express.ZegoExpressEngine.destroyEngine();
    } catch (_) {}

    _loggedIn = false;
  }

  Future<void> _startMedia(int viewId) async {
    if (!mounted) return;
    _controller.attachLiveExpressCanvas(viewId, () => _bindLiveCanvas(viewId));
    try {
      await _bindLiveCanvas(viewId);
    } catch (error) {
      _fail('Unable to attach live video: $error');
    }
  }

  /// Points the existing publish/play at [viewId] without logging in again.
  /// PK panes call this to hand the camera back when the battle ends.
  Future<void> _bindLiveCanvas(int viewId) async {
    if (ZegoEngineUtils.callHoldsEngine) return;
    final pkHoldsCanvas =
        widget.yieldCanvasToPk || _controller.isInRoomPkActive;
    final canvas = express.ZegoCanvas.view(viewId)
      ..viewMode = express.ZegoViewMode.AspectFill;
    final roomId = widget.liveId.trim();

    if (widget.isHost) {
      // Free beauty must be armed before preview, or the camera ignores it.
      await _controller.applyExpressBeautyAfterEngineReady();
      await express.ZegoExpressEngine.instance.enableCamera(
        widget.cameraEnabled,
      );
      await express.ZegoExpressEngine.instance.muteMicrophone(
        _controller.isMicMuted.value,
      );
      await express.ZegoExpressEngine.instance.useFrontCamera(
        _controller.isFrontCamera.value,
      );
      // Keep publishing, but let the PK panes own the visible preview.
      if (!pkHoldsCanvas) {
        await express.ZegoExpressEngine.instance.startPreview(canvas: canvas);
      }
      await express.ZegoExpressEngine.instance.startPublishingStream(
        widget.publishStreamId.trim(),
        config: express.ZegoPublisherConfig(roomID: roomId),
      );
      return;
    }

    if (pkHoldsCanvas) return;

    final streamId = widget.playStreamId.trim();
    _activePlayStreamId = streamId;
    if (streamId.isEmpty) return;
    await express.ZegoExpressEngine.instance.startPlayingStream(
      streamId,
      canvas: canvas,
      config: express.ZegoPlayerConfig(
        express.ZegoStreamResourceMode.OnlyRTC,
        roomID: roomId,
      ),
    );
  }

  Future<void> _applyCameraState(bool enabled) async {
    try {
      await express.ZegoExpressEngine.instance.enableCamera(enabled);
    } catch (_) {
      if (!mounted) return;
      _controller.isCameraOff.value = enabled;
    }
  }

  void _bindExpressCallbacks() {
    express.ZegoExpressEngine.onRoomStateUpdate =
        (roomID, state, errorCode, extendedData) {
          if (roomID != widget.liveId) return;
          // 1002036 means multi-room is not enabled on this project. Do not
          // treat that, or any error during the first login, as a failed live.
          if (errorCode == 1002036) return;
          if (_starting &&
              (errorCode != 0 || state == express.ZegoRoomState.Disconnected)) {
            return;
          }
          if (errorCode != 0 || state == express.ZegoRoomState.Disconnected) {
            _controller.onExpressLiveRoomDisconnected(
              'Live room connection failed ($errorCode). Reconnecting…',
            );
            _scheduleExpressReconnect();
          } else if (state == express.ZegoRoomState.Connected ||
              state == express.ZegoRoomState.Connecting) {
            if (_loggedIn) {
              _reconnectAttempts = 0;
              _controller.onExpressLiveRoomLogined();
            }
          } else if (_loggedIn) {
            _controller.onExpressLiveRoomLogined();
          }
        };

    express.ZegoExpressEngine.onPublisherStateUpdate =
        (streamID, state, errorCode, extendedData) {
          if (streamID != widget.publishStreamId.trim()) return;
          if (!mounted) return;
          if (state == express.ZegoPublisherState.Publishing) {
            setState(() {
              _mediaStarted = true;
              _status = 'Live';
            });
            _controller.onExpressLiveRoomLogined();
            unawaited(_controller.reapplyLiveBeauty());
            unawaited(_controller.playHostEntryWhenLive());
          } else if (errorCode != 0) {
            _fail('Publishing failed ($errorCode).', roomLost: false);
            _scheduleExpressReconnect();
          } else {
            setState(() => _status = 'Starting broadcast...');
          }
        };

    express.ZegoExpressEngine.onPlayerStateUpdate =
        (streamID, state, errorCode, extendedData) {
          _controller.noteExpressPlayerState(
            streamId: streamID,
            state: state,
            errorCode: errorCode,
          );
          if (streamID != _activePlayStreamId) return;
          if (!mounted) return;
          if (state == express.ZegoPlayerState.Playing) {
            setState(() {
              _mediaStarted = true;
              _status = 'Live';
            });
            _controller.onExpressLiveRoomLogined();
          } else if (errorCode != 0) {
            // During PK the panes own this stream and play it again themselves.
            // Reconnecting here restarted Zego: chat, gifts and both cameras
            // stopped for the rest of the battle.
            if (_controller.isInRoomPkActive) return;
            _fail('Playback failed ($errorCode).', roomLost: false);
            _scheduleExpressReconnect();
          } else {
            setState(() => _status = 'Waiting for host video...');
          }
        };

    express.ZegoExpressEngine.onRoomStreamUpdate =
        (roomID, updateType, streamList, extendedData) {
          _controller.noteExpressRoomStreamUpdate(
            roomId: roomID,
            updateType: updateType,
            streamIds: streamList
                .map((item) => item.streamID)
                .toList(growable: false),
          );
          if (widget.isHost || roomID != widget.liveId) return;
          if (widget.yieldCanvasToPk || _controller.isInRoomPkActive) return;
          if (updateType != express.ZegoUpdateType.Add) return;
          final viewId = _canvasViewId;
          if (viewId == null) return;

          final expected = widget.playStreamId.trim();
          final stream = streamList
              .map((item) => item.streamID.trim())
              .firstWhere(
                (id) => expected.isEmpty || id == expected,
                orElse: () => '',
              );
          if (stream.isEmpty) return;

          _activePlayStreamId = stream;
          final canvas = express.ZegoCanvas.view(viewId)
            ..viewMode = express.ZegoViewMode.AspectFill;
          unawaited(
            express.ZegoExpressEngine.instance.startPlayingStream(
              stream,
              canvas: canvas,
              config: express.ZegoPlayerConfig(
                express.ZegoStreamResourceMode.OnlyRTC,
                roomID: widget.liveId.trim(),
              ),
            ),
          );
        };

    express.ZegoExpressEngine.onIMRecvBroadcastMessage = (roomID, messageList) {
      if (roomID.trim() != widget.liveId.trim()) return;
      _controller.receiveExpressLiveMessages(messageList);
    };

    // Chat of the other PK host's room comes in on their camera stream.
    express.ZegoExpressEngine.onPlayerRecvSEI = (streamID, data) =>
        _controller.receiveExpressStreamData(data);

    express.ZegoExpressEngine.onRoomUserUpdate =
        (roomID, updateType, userList) {
          if (roomID != widget.liveId) return;
          final users = userList
              .map((user) => (id: user.userID, name: user.userName))
              .toList(growable: false);
          if (updateType == express.ZegoUpdateType.Delete) {
            _controller.removeExpressLiveUsers(users.map((user) => user.id));
            return;
          }
          _controller.syncExpressLiveUsers(users: users, replaceAll: false);
        };
  }

  Future<void> _stop() async {
    _stopping = true;
    _reconnectTimer?.cancel();
    // The engine and its callbacks belong to the call on top.
    if (ZegoEngineUtils.callHoldsEngine) return;
    _controller.liveExpressMultiRoom = false;
    try {
      if (widget.isHost) {
        await express.ZegoExpressEngine.instance.stopPublishingStream();
        await express.ZegoExpressEngine.instance.stopPreview();
      } else {
        final streamId = _activePlayStreamId ?? widget.playStreamId.trim();
        if (streamId.isNotEmpty) {
          await express.ZegoExpressEngine.instance.stopPlayingStream(streamId);
        }
      }
    } catch (_) {}

    try {
      if (_loggedIn && widget.liveId.trim().isNotEmpty) {
        await express.ZegoExpressEngine.instance.logoutRoom(
          widget.liveId.trim(),
        );
      }
    } catch (_) {}

    final viewId = _canvasViewId;
    if (viewId != null) {
      _controller.detachLiveExpressCanvas(viewId);
      try {
        await express.ZegoExpressEngine.instance.destroyCanvasView(viewId);
      } catch (_) {}
    }

    _loggedIn = false;
    _mediaStarted = false;
    _activePlayStreamId = null;
    _unbindExpressCallbacks();

    try {
      await express.ZegoExpressEngine.destroyEngine();
    } catch (_) {}
  }

  /// [roomLost] is false when only a camera stream failed: the room, and so the
  /// chat, still works.
  void _fail(String message, {bool roomLost = true}) {
    _starting = false;
    if (ZegoEngineUtils.callHoldsEngine) return;
    if (roomLost) {
      _controller.onExpressLiveRoomDisconnected(message);
    } else {
      _controller.setConnectionIssue(message);
    }
    if (!mounted) return;
    setState(() => _status = message);
  }

  void _scheduleExpressReconnect() {
    if (_stopping || !mounted || _starting) return;
    if (_reconnectAttempts >= _maxReconnectAttempts) {
      _controller.onExpressLiveRoomDisconnected(
        'Unable to reconnect to the live room. Check your network and rejoin.',
      );
      return;
    }
    _reconnectTimer?.cancel();
    final attempt = ++_reconnectAttempts;
    final delaySeconds = (attempt * 2).clamp(2, 10);
    if (mounted) {
      setState(
        () => _status = 'Reconnecting… ($attempt/$_maxReconnectAttempts)',
      );
    }
    _reconnectTimer = Timer(Duration(seconds: delaySeconds), () {
      if (!mounted || _stopping) return;
      unawaited(_restart());
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: const Color(0xFF0B0714), child: _canvasView),
        if (!_mediaStarted)
          Positioned.fill(
            child: _LiveConnectingCover(
              name: widget.hostName,
              avatarUrl: widget.hostAvatarUrl,
            ),
          ),
        if (!_mediaStarted)
          Positioned(
            left: 20,
            right: 20,
            bottom: 150,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.42),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: kColorWhite.withValues(alpha: 0.08),
                    ),
                  ),
                  child: AppText(
                    text: _status,
                    fontSize: TextStyles.k12FontSize,
                    color: kColorWhite.withValues(alpha: 0.86),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The engine of a live stream on its own, without the screen around it.
@visibleForTesting
Widget liveStreamEngineForTest({
  required bool isHost,
  bool cameraEnabled = true,
}) => _StableZegoExpressLiveStreaming(
  userId: 'me',
  userName: 'Me',
  liveId: 'ls_1',
  appId: 1,
  appSign: 'sign',
  token: '',
  useAppSignMode: true,
  useTokenMode: false,
  isHost: isHost,
  cameraEnabled: cameraEnabled,
  yieldCanvasToPk: false,
  publishStreamId: 'mine',
  playStreamId: 'theirs',
  hostName: 'Host',
);

/// Mounts PrebuiltLiveStreaming once. Login/wallet Obx rebuilds used to recreate
/// the widget (new config + signaling plugin) and tear down the camera.
class _StableZegoLiveStreaming extends StatefulWidget {
  const _StableZegoLiveStreaming({
    super.key,
    required this.userId,
    required this.userName,
    required this.liveId,
    required this.appId,
    required this.appSign,
    required this.isHost,
    required this.isAudioVideoRoom,
    required this.isVideoRoom,
    required this.isLiveStreamingSession,
    required this.hostName,
    this.hostAvatarUrl,
  });

  final String userId;
  final String userName;
  final String liveId;
  final int appId;
  final String appSign;
  final bool isHost;
  final bool isAudioVideoRoom;
  final bool isVideoRoom;
  final bool isLiveStreamingSession;
  final String hostName;
  final String? hostAvatarUrl;

  @override
  State<_StableZegoLiveStreaming> createState() =>
      _StableZegoLiveStreamingState();
}

class _StableZegoLiveStreamingState extends State<_StableZegoLiveStreaming>
    with PausesForCall {
  Widget? _engine;

  /// Removed while a call has the engine, then built again.
  @override
  void onCallTookEngine() {
    Get.find<LiveBroadcastController>().pauseForCall();
    setState(() => _engine = null);
  }

  @override
  void onCallReturnedEngine() => setState(() {});

  @override
  void didUpdateWidget(covariant _StableZegoLiveStreaming oldWidget) {
    super.didUpdateWidget(oldWidget);
    final mustRemount =
        oldWidget.liveId != widget.liveId ||
        oldWidget.appId != widget.appId ||
        oldWidget.appSign != widget.appSign ||
        oldWidget.userId != widget.userId ||
        oldWidget.isHost != widget.isHost ||
        oldWidget.isAudioVideoRoom != widget.isAudioVideoRoom ||
        oldWidget.isLiveStreamingSession != widget.isLiveStreamingSession;
    if (mustRemount) {
      // Zego's prebuilt widget owns engine state internally. If a user joins a
      // live from another path while this route is alive, remount the engine so
      // audience devices attach to the current liveID instead of a stale room.
      _engine = null;
    }
  }

  ZegoUIKitPrebuiltLiveStreamingConfig _buildConfig() {
    final signalingPlugins = ZegoConfig.useSignalingPlugin
        ? [ZegoUIKitSignalingPlugin()]
        : null;
    final config = widget.isHost
        ? ZegoUIKitPrebuiltLiveStreamingConfig.host(plugins: signalingPlugins)
        : ZegoUIKitPrebuiltLiveStreamingConfig.audience(
            plugins: signalingPlugins,
          );

    if (widget.isAudioVideoRoom) {
      config.layout = ZegoLayout.gallery(
        margin: const EdgeInsets.fromLTRB(8, 116, 8, 120),
        addBorderRadiusAndSpacingBetweenView: true,
      );
      if (!widget.isHost) {
        config.role = ZegoLiveStreamingRole.coHost;
      }
    }

    config.bottomMenuBar = ZegoLiveStreamingBottomMenuBarConfig(
      hostButtons: [],
      audienceButtons: [],
    );
    config.topMenuBar = ZegoLiveStreamingTopMenuBarConfig(
      showCloseButton: false,
      height: 0,
      hostAvatarBuilder: (_) => const SizedBox.shrink(),
    );
    config.memberButton = ZegoLiveStreamingMemberButtonConfig(
      builder: (_) => const SizedBox.shrink(),
    );
    config.inRoomMessage = ZegoLiveStreamingInRoomMessageConfig(visible: false);
    config.preview.showPreviewForHost = false;
    config.showBackgroundTips = false;
    config.background = const ColoredBox(color: Colors.transparent);
    config.duration.isVisible = false;
    config.pip.enableWhenBackground = false;
    config.audioVideoView.showAvatarInAudioMode = true;
    config.audioVideoView.showSoundWavesInAudioMode = true;
    config.audioVideoView.useVideoViewAspectFill = true;
    config.audioVideoView.backgroundBuilder = (context, size, user, extraInfo) {
      return ColoredBox(
        color: const Color(0xFF12081C),
        child: Center(
          child: AppUserAvatar(
            name: widget.hostName,
            imageUrl: widget.hostAvatarUrl,
            size: size.shortestSide * 0.28,
          ),
        ),
      );
    };

    if (widget.isLiveStreamingSession) {
      // Instagram-style: one host feed — no co-host / audience camera tiles.
      config.coHost.maxCoHostCount = 0;
      config.coHost.turnOnCameraWhenCohosted = () => false;
      config.audioVideoView.playCoHostVideo = (_, __, ___) => false;
      config.audioVideoView.playCoHostAudio = (_, __, ___) => false;
      config.audioVideoView.visible =
          (localUser, localRole, targetUser, targetUserRole) {
            return targetUserRole == ZegoLiveStreamingRole.host;
          };
      // Critical: never return SizedBox.shrink() here — that kills playback and
      // leaves a black canvas. Use Zego's view creator so the stream attaches.
      config.audioVideoView.containerBuilder =
          (context, allUsers, audioVideoUsers, audioVideoViewCreator) {
            return _LiveStreamHostFill(
              isHost: widget.isHost,
              localUserId: widget.userId,
              hostName: widget.hostName,
              hostAvatarUrl: widget.hostAvatarUrl,
              audioVideoUsers: audioVideoUsers,
              audioVideoViewCreator: audioVideoViewCreator,
            );
          };
    } else if (!widget.isAudioVideoRoom) {
      config.layout = ZegoLayout.gallery(
        margin: EdgeInsets.zero,
        addBorderRadiusAndSpacingBetweenView: false,
      );
    }

    if (widget.isLiveStreamingSession) {
      config.turnOnCameraWhenJoining = widget.isHost;
      config.turnOnMicrophoneWhenJoining = widget.isHost;
      config.useFrontFacingCamera = true;
    } else if (widget.isVideoRoom) {
      config.turnOnCameraWhenJoining = widget.isHost || widget.isAudioVideoRoom;
      config.turnOnMicrophoneWhenJoining =
          widget.isHost || widget.isAudioVideoRoom;
      config.useFrontFacingCamera = true;
    } else {
      config.turnOnCameraWhenJoining = false;
      config.turnOnMicrophoneWhenJoining =
          widget.isHost || widget.isAudioVideoRoom;
    }

    return config;
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<LiveBroadcastController>();
    return Obx(() {
      final liveId = widget.liveId;
      final canOpen =
          controller.canOpenZego &&
          liveId.isNotEmpty &&
          !ZegoEngineUtils.callHoldsEngine;
      if (_engine == null && canOpen) {
        _engine = ZegoUIKitPrebuiltLiveStreaming(
          key: ValueKey('zego_$liveId'),
          appID: widget.appId,
          appSign: widget.appSign,
          userID: widget.userId,
          userName: widget.userName,
          liveID: liveId,
          config: _buildConfig(),
          events: ZegoUIKitPrebuiltLiveStreamingEvents(
            room: ZegoLiveStreamingRoomEvents(
              onStateChanged: (state) {
                if (state.reason == ZegoRoomStateChangedReason.Logined &&
                    state.errorCode == 0) {
                  controller.clearConnectionIssue();
                  controller.onZegoRoomLogined();
                }
              },
              onLoginFailed: (event, defaultAction) {
                controller.handleZegoLoginFailed(event.errorCode);
              },
            ),
            onEnded: (event, defaultAction) {
              if (ZegoEngineUtils.callHoldsEngine) return;
              if (controller.isAudioVideoRoom &&
                  event.reason == ZegoLiveStreamingEndReason.hostEnd) {
                return;
              }
              controller.leaveRoom();
              defaultAction.call();
            },
          ),
        );
      }
      return _engine ?? const ColoredBox(color: Color(0xFF0B0714));
    });
  }
}

class _LiveConnectingCover extends StatefulWidget {
  const _LiveConnectingCover({required this.name, this.avatarUrl});

  final String name;
  final String? avatarUrl;

  @override
  State<_LiveConnectingCover> createState() => _LiveConnectingCoverState();
}

class _LiveConnectingCoverState extends State<_LiveConnectingCover> {
  bool _timedOut = false;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 3500), () {
      if (mounted) setState(() => _timedOut = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_timedOut) return const SizedBox.shrink();
    return IgnorePointer(
      child: ColoredBox(
        color: const Color(0xFF0B0714),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppUserAvatar(
                name: widget.name,
                imageUrl: widget.avatarUrl,
                size: 96,
              ),
              const SizedBox(height: 16),
              const CircularProgressIndicator(
                color: Color(0xFFFF3F7F),
                strokeWidth: 2.4,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LiveCameraOffCover extends StatelessWidget {
  const _LiveCameraOffCover({required this.name, this.avatarUrl});

  final String name;
  final String? avatarUrl;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ColoredBox(
        color: const Color(0xFF0B0714),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AppUserAvatar(name: name, imageUrl: avatarUrl, size: 104),
                  Positioned(
                    right: -4,
                    bottom: -4,
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF3F7F),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFF0B0714),
                          width: 3,
                        ),
                      ),
                      child: const Icon(
                        Icons.videocam_off_rounded,
                        color: kColorWhite,
                        size: 19,
                      ),
                    ),
                  ),
                ],
              ),
              Spacing.v16,
              const SemiBoldText(
                text: 'Camera is off',
                fontSize: TextStyles.k16FontSize,
                color: kColorWhite,
              ),
              Spacing.v4,
              AppText(
                text: 'Your live audio is still active',
                fontSize: TextStyles.k12FontSize,
                color: kColorWhite.withValues(alpha: 0.68),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-bleed host camera using Zego's [audioVideoViewCreator] so the stream
/// actually attaches (unlike a blank [SizedBox.shrink] container).
class _LiveStreamHostFill extends StatelessWidget {
  const _LiveStreamHostFill({
    required this.isHost,
    required this.localUserId,
    required this.hostName,
    required this.audioVideoUsers,
    required this.audioVideoViewCreator,
    this.hostAvatarUrl,
  });

  final bool isHost;
  final String localUserId;
  final String hostName;
  final String? hostAvatarUrl;
  final List<ZegoUIKitUser> audioVideoUsers;
  final ZegoAudioVideoView Function(ZegoUIKitUser) audioVideoViewCreator;

  ZegoUIKitUser? _resolveFocusUser() {
    final local = ZegoLiveIdUtils.sanitizeUserId(localUserId);

    if (isHost) {
      for (final user in audioVideoUsers) {
        if (ZegoLiveIdUtils.sanitizeUserId(user.id) == local) return user;
      }
      try {
        final me = ZegoUIKit().getLocalUser();
        if (!me.isEmpty()) return me;
      } catch (_) {}
      return null;
    }

    for (final user in audioVideoUsers) {
      if (ZegoLiveIdUtils.sanitizeUserId(user.id) == local) continue;
      return user;
    }
    // Audience devices must wait for the host to appear in Zego's media list.
    // Rendering a user that is only in the member list can produce a black
    // texture before the host camera stream has actually attached.
    return null;
  }

  Widget _waiting() {
    return ColoredBox(
      color: const Color(0xFF12081C),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppUserAvatar(name: hostName, imageUrl: hostAvatarUrl, size: 96),
            const SizedBox(height: 14),
            Text(
              isHost ? 'Starting camera…' : 'Waiting for host video…',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.72),
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final focus = _resolveFocusUser();
    if (focus == null || focus.isEmpty()) {
      return _waiting();
    }
    return SizedBox.expand(child: audioVideoViewCreator(focus));
  }
}
