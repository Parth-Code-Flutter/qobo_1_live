import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/constants/icon_constants.dart';
import 'package:qobo_one_live/constants/color_constants.dart';
import 'package:qobo_one_live/services/user_session_controller.dart';
import 'package:qobo_one_live/utils/api_image_utils.dart';
import 'package:qobo_one_live/utils/app_widgets/app_spaces.dart';
import 'package:qobo_one_live/utils/app_widgets/app_text_field.dart';
import 'package:qobo_one_live/utils/app_widgets/app_user_avatar.dart';
import 'package:qobo_one_live/utils/app_widgets/dock_gift_icon.dart';
import 'package:qobo_one_live/utils/app_widgets/dock_pk_icon.dart';
import 'package:qobo_one_live/utils/app_widgets/dock_svga_icon.dart';
import 'package:qobo_one_live/utils/app_widgets/role_badge.dart';
import 'package:qobo_one_live/utils/app_widgets/svip_badge_chip.dart';
import 'package:qobo_one_live/utils/app_widgets/session_earnings_badge.dart';
import 'package:qobo_one_live/utils/text_utils/app_text.dart';
import 'package:qobo_one_live/utils/text_utils/text_styles.dart';
import 'package:qobo_one_live/utils/toast_utils/app_toast.dart';
import 'package:qobo_one_live/utils/ui_utils/emoji_celebration_overlay.dart';
import 'package:zego_uikit/zego_uikit.dart';

import 'package:qobo_one_live/utils/ui_utils/vip_entrance_overlay.dart';
import 'package:qobo_one_live/utils/zego_live_id_utils.dart';
import '../controllers/live_broadcast_controller.dart';
import '../models/audio_room_models.dart';
import '../utils/audio_room_seat_layout.dart';
import 'in_room_pk_stage_overlay.dart';
import 'pk_audience_sheet.dart';
import 'room_options_sheet.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/controllers/pk_v1_controller.dart';

/// Opens floor-audience user profile (Message / Gift / optional Kick).
void openFloorAudienceProfileSheet(FloorAudienceUser user) {
  if (user.userId.trim().isEmpty) return;
  Get.bottomSheet(
    FloorAudienceProfileSheet(user: user),
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    isScrollControlled: true,
  );
}

class AudioRoomStageOverlay extends GetView<LiveBroadcastController> {
  const AudioRoomStageOverlay({super.key});

  static const _ink = Color(0xFFFFFFFF);
  static const _roomTop = Color(0xFF4A073F);
  static const _roomMid = Color(0xFF30105F);
  static const _roomBottom = Color(0xFF07103F);
  static const _seatGold = Color(0xFFFFA10A);
  static const _micStart = Color(0xFF2FE56E);
  static const _micEnd = Color(0xFF12B845);
  static const _neonPink = Color(0xFFFF4FD8);
  static const _neonViolet = Color(0xFF8B5CF6);
  static const _neonCyan = Color(0xFF38E1FF);

  /// The room header already has follow and close.
  PkStageActions _pkStageActions() => PkStageActions(
    onGift: controller.isHost.value
        ? null
        : (side) => controller.openGiftsSheet(pkGiftSide: side),
    onMoreFans: () => PkAudienceSheet.open(Get.find<PkV1Controller>()),
    onEarnings: controller.openSessionEarningsDialog,
  );

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final bgUrl = controller.roomBackgroundUrl.value;
      // Prime Zego ScreenUtil before any seat video tile mounts — avoids the
      // brief LateInitializationError flash on brand-new video rooms.
      if (controller.isVideoRoom && MediaQuery.maybeOf(context) != null) {
        try {
          ZegoScreenUtil().screenWidth;
        } catch (_) {
          try {
            ZegoScreenUtil.init(context);
          } catch (_) {}
        }
      }
      return Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_roomTop, _roomMid, _roomBottom],
                stops: [0, 0.46, 1],
              ),
            ),
          ),
          // Soft neon glows give the plain room colour some depth.
          const Positioned(
            top: -120,
            left: -90,
            child: _GlowBlob(color: _neonPink, size: 320),
          ),
          const Positioned(
            top: 220,
            right: -130,
            child: _GlowBlob(color: _neonViolet, size: 360),
          ),
          const Positioned(
            bottom: -140,
            left: -60,
            child: _GlowBlob(color: _neonCyan, size: 300, opacity: 0.18),
          ),
          if (!controller.isVideoRoom)
            const Positioned.fill(child: IgnorePointer(child: _StageSparkle())),
          // Video rooms only: deepen the stage behind rectangular tiles.
          if (controller.isVideoRoom)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                ),
              ),
            ),
          if (bgUrl != null && bgUrl.isNotEmpty)
            Positioned.fill(
              child: Image.network(
                bgUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          if (bgUrl != null && bgUrl.isNotEmpty)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    // Light in the middle so the backdrop shows; darker at the
                    // top and bottom so the header and chat stay readable.
                    colors: [
                      const Color(0xFF14051F).withValues(alpha: 0.62),
                      const Color(0xFF14051F).withValues(alpha: 0.30),
                      const Color(0xFF14051F).withValues(alpha: 0.38),
                      const Color(0xFF07031A).withValues(alpha: 0.86),
                    ],
                    stops: const [0, 0.30, 0.58, 1],
                  ),
                ),
              ),
            ),
          SafeArea(
            bottom: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 390;
                final isVideo = controller.isVideoRoom;
                // Keep audio padding identical to the previous working UI.
                final side = isVideo
                    ? (compact ? 8.0 : 10.0)
                    : (compact ? 6.0 : 8.0);
                final top = isVideo
                    ? (compact ? 8.0 : 10.0)
                    : (compact ? 12.0 : 14.0);
                final bottomPad = isVideo
                    ? (compact ? 236.0 : 252.0)
                    : (compact ? 264.0 : 280.0);
                final gridGap = isVideo
                    ? (compact ? 8.0 : 10.0)
                    : (compact ? 14.0 : 16.0);
                final headerH = compact ? 58.0 : 64.0;

                // Video: size the seat grid against the middle stage so 4-seat
                // rooms stay ~70% and denser rooms (6–8) get a larger fill.
                final middleH =
                    (constraints.maxHeight -
                            top -
                            bottomPad -
                            headerH -
                            gridGap)
                        .clamp(160.0, constraints.maxHeight);
                final seatCount = controller.audioRoomSeats.length;
                final fillRatio =
                    AudioRoomSeatLayoutMetrics.videoStageFillRatio(seatCount);
                final videoGridH = middleH * fillRatio;

                return Stack(
                  children: [
                    if (isVideo)
                      Positioned(
                        left: side,
                        right: side,
                        top: top,
                        bottom: bottomPad,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _RoomHeader(compact: compact),
                            SizedBox(height: gridGap),
                            Expanded(
                              child: Align(
                                alignment: Alignment.topCenter,
                                child: SizedBox(
                                  height: videoGridH,
                                  width: double.infinity,
                                  child: Obx(() {
                                    if (controller.isInRoomPkActive &&
                                        Get.isRegistered<PkV1Controller>()) {
                                      return InRoomPkStageOverlay(
                                        controller: Get.find<PkV1Controller>(),
                                        compact: compact,
                                        maxHeight: videoGridH,
                                        actions: _pkStageActions(),
                                      );
                                    }
                                    return _MemberGrid(
                                      compact: compact,
                                      maxHeight: videoGridH,
                                    );
                                  }),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      CustomScrollView(
                        physics: const BouncingScrollPhysics(),
                        slivers: [
                          SliverPadding(
                            padding: EdgeInsets.fromLTRB(
                              side,
                              top,
                              side,
                              // Keep the last seat row reachable above the chat
                              // feed + input + control dock.
                              bottomPad,
                            ),
                            sliver: SliverList(
                              delegate: SliverChildListDelegate.fixed([
                                _AudioTopBar(compact: compact),
                                SizedBox(height: compact ? 8 : 10),
                                Obx(() {
                                  if (controller.isInRoomPkActive &&
                                      Get.isRegistered<PkV1Controller>()) {
                                    // Give Host A/B panes a bit more vertical room
                                    // than the seat grid (audio PK is voice-only).
                                    final pkH = (middleH * 1.08).clamp(
                                      280.0,
                                      440.0,
                                    );
                                    return SizedBox(
                                      height: pkH,
                                      child: InRoomPkStageOverlay(
                                        controller: Get.find<PkV1Controller>(),
                                        compact: compact,
                                        maxHeight: pkH,
                                        actions: _pkStageActions(),
                                      ),
                                    );
                                  }
                                  return Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _AudioHeroRow(compact: compact),
                                      SizedBox(height: compact ? 10 : 14),
                                      _MemberGrid(
                                        compact: compact,
                                        hideSpotlightSeat: true,
                                      ),
                                    ],
                                  );
                                }),
                              ]),
                            ),
                          ),
                        ],
                      ),
                    Positioned(
                      left: compact ? 10 : 16,
                      right: compact ? 10 : 16,
                      bottom: 8,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Room chat feed + input, mirroring the live streaming
                          // chat so everyone in the audio room can talk directly.
                          _AudioRoomChatFeed(compact: compact),
                          SizedBox(height: compact ? 6 : 8),
                          _AudioRoomChatInput(compact: compact),
                          SizedBox(height: compact ? 6 : 8),
                          _AudioRoomBottomControls(compact: compact),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      );
    });
  }
}

class _AudioRoomBottomControls extends GetView<LiveBroadcastController> {
  const _AudioRoomBottomControls({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(top: 2, bottom: compact ? 2 : 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _ControlButton(
              icon: Icons.auto_awesome_rounded,
              iconChild: DockSvgaIcon(
                asset: DockSvgaIcon.lucky,
                size: compact ? 30 : 34,
                fallback: Icons.auto_awesome_rounded,
                fallbackColor: const Color(0xFF58D99B),
              ),
              label: 'Lucky',
              compact: compact,
              accentGradient: const LinearGradient(
                colors: [Color(0xFF58D99B), Color(0xFF109C70)],
              ),
              onTap: controller.openLuckyPreviewSheet,
            ),
            _ControlButton(
              icon: Icons.emoji_emotions_rounded,
              iconChild: DockSvgaIcon(
                asset: DockSvgaIcon.emoji,
                size: compact ? 30 : 34,
                fallback: Icons.emoji_emotions_rounded,
                fallbackColor: const Color(0xFFFFD84D),
              ),
              label: 'Emoji',
              compact: compact,
              accentGradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFFFD84D), Color(0xFFFF8F00)],
              ),
              onTap: controller.openEmojiSheet,
            ),
            // Hide Gift for hosts during PK — only viewers support a side.
            Obx(() {
              if (controller.isInRoomPkActive && controller.isHost.value) {
                return const SizedBox.shrink();
              }
              return _GiftControlButton(
                compact: compact,
                hero: true,
                coins: controller.diamondsBalance.value,
                onTap: controller.openGiftsSheet,
              );
            }),
            // Games are hidden for now.
            // _ControlButton(
            //   icon: Icons.sports_esports_rounded,
            //   iconChild: DockSvgaIcon(
            //     asset: DockSvgaIcon.games,
            //     size: compact ? 38 : 44,
            //     fallback: Icons.sports_esports_rounded,
            //     fallbackColor: const Color(0xFFFF8AD8),
            //   ),
            //   label: 'Games',
            //   compact: compact,
            //   accentGradient: const LinearGradient(
            //     begin: Alignment.topLeft,
            //     end: Alignment.bottomRight,
            //     colors: [Color(0xFFFF6AD5), Color(0xFF7B5CFF)],
            //   ),
            //   onTap: controller.openRoomGames,
            // ),
            // Hosts start PK from the dock. Hide it once a battle is open.
            Obx(() {
              if (!controller.isHost.value || controller.isInRoomPkActive) {
                return const SizedBox.shrink();
              }
              return _ControlButton(
                icon: Icons.flash_on_rounded,
                iconChild: DockPkIcon(size: compact ? 30 : 34),
                label: 'PK Battle',
                compact: compact,
                accentGradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFFFD54F), Color(0xFFFF8F00)],
                ),
                onTap: controller.openPkV1Arena,
              );
            }),
            _ControlButton(
              icon: Icons.more_horiz_rounded,
              label: 'More',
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
          ],
        ),
      ),
    );
  }
}

/// Scrolling room chat feed shown above the control dock (live-stream style).
class _AudioRoomChatFeed extends GetView<LiveBroadcastController> {
  const _AudioRoomChatFeed({required this.compact});

  final bool compact;

  static const _bubbleColor = Color(0x7312071F);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: compact ? 128 : 146,
      child: Obx(() {
        if (controller.chatMessages.isEmpty) {
          return Align(
            alignment: Alignment.bottomLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: _bubbleColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: kColorWhite.withValues(alpha: 0.12)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    controller.isZegoConnected.value
                        ? Icons.waving_hand_rounded
                        : Icons.wifi_tethering_rounded,
                    size: 14,
                    color: const Color(0xFFFFC94D),
                  ),
                  const SizedBox(width: 6),
                  AppText(
                    text: controller.isZegoConnected.value
                        ? 'Say hi to everyone...'
                        : 'Connecting to room chat...',
                    fontSize: TextStyles.k12FontSize,
                    color: kColorWhite.withValues(alpha: 0.80),
                  ),
                ],
              ),
            ),
          );
        }

        // Older messages fade out at the top instead of being cut off.
        return ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (rect) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Colors.white],
            stops: [0, 0.22],
          ).createShader(rect),
          child: ListView.separated(
            reverse: true, // Newest message pinned at the bottom.
            padding: const EdgeInsets.only(top: 10),
            itemCount: controller.chatMessages.length,
            separatorBuilder: (_, __) => Spacing.v6,
            itemBuilder: (_, index) {
              // List is reversed, so map back to the original order.
              final actualIndex = controller.chatMessages.length - 1 - index;
              final msg = controller.chatMessages[actualIndex];
              final sender = msg['sender']?.toString() ?? '';
              final text = msg['message']?.toString() ?? '';
              final isSystem = msg['isSystem'] == true;
              final isTranslated = msg['isTranslated'] == true;
              final translation = msg['translation']?.toString() ?? '';
              final displayMessage = isTranslated && translation.isNotEmpty
                  ? translation
                  : text;

              final isSvip = msg['isSvip'] == true;

              // Gifts and room notices: a highlighted card.
              if (isSystem) {
                return Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: const LinearGradient(
                        colors: [Color(0xD92A1450), Color(0xD94E2E90)],
                      ),
                      border: Border.all(
                        color: const Color(0xFFFFC94D).withValues(alpha: 0.55),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(
                            0xFFFFC94D,
                          ).withValues(alpha: 0.18),
                          blurRadius: 12,
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [Color(0xFFFFD86B), Color(0xFFFF8F00)],
                            ),
                          ),
                          child: const Icon(
                            Icons.card_giftcard_rounded,
                            size: 13,
                            color: Color(0xFF3A1600),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            displayMessage,
                            style: const TextStyle(
                              color: Color(0xFFFFE08A),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return Align(
                alignment: Alignment.centerLeft,
                child: GestureDetector(
                  onTap: () => controller.translateMessage(actualIndex),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(1.2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: isSvip
                                ? const [Color(0xFFFFE08A), Color(0xFFFFA10A)]
                                : const [
                                    AudioRoomStageOverlay._neonPink,
                                    AudioRoomStageOverlay._neonViolet,
                                  ],
                          ),
                        ),
                        child: AppUserAvatar(
                          name: sender,
                          size: 22,
                          showFrame: false,
                          fontSize: 9,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: _bubbleColor,
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(4),
                              topRight: Radius.circular(14),
                              bottomLeft: Radius.circular(14),
                              bottomRight: Radius.circular(14),
                            ),
                            border: Border.all(
                              color: isSvip
                                  ? const Color(0xFFFFD700)
                                  : Colors.white.withValues(alpha: 0.10),
                              width: isSvip ? 1.4 : 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isSvip) ...[
                                const SvipBadgeChip(compact: true),
                                const SizedBox(width: 6),
                              ],
                              Flexible(
                                child: RichText(
                                  text: TextSpan(
                                    children: [
                                      TextSpan(
                                        text: '$sender: ',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: sender == 'You'
                                              ? const Color(0xFF7FE7FF)
                                              : const Color(0xFFFF8AD8),
                                          fontSize: 12.5,
                                        ),
                                      ),
                                      TextSpan(
                                        text: displayMessage,
                                        style: const TextStyle(
                                          color: kColorWhite,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (translation.isNotEmpty) ...[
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
                    ],
                  ),
                ),
              );
            },
          ),
        );
      }),
    );
  }
}

/// Chat input bar so every room member can send messages directly.
class _AudioRoomChatInput extends GetView<LiveBroadcastController> {
  const _AudioRoomChatInput({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _GlassPanel(
            radius: 26,
            tint: const Color(0x80140A26),
            padding: const EdgeInsets.fromLTRB(14, 2, 4, 2),
            child: Row(
              children: [
                Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 18,
                  color: kColorWhite.withValues(alpha: 0.6),
                ),
                Expanded(
                  child: AppTextField(
                    controller: controller.chatTextController,
                    hintText: 'Say something...',
                    fillColor: Colors.transparent,
                    inputBorderRadius: BorderRadius.circular(24),
                    borderColor: Colors.transparent,
                    padding: EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: compact ? 10 : 12,
                    ),
                    textStyle: TextStyles.kRegularPoppins(
                      colors: kColorWhite,
                      fontSize: 14,
                    ),
                    hintStyle: TextStyles.kRegularPoppins(
                      colors: kColorWhite.withValues(alpha: 0.5),
                      fontSize: 14,
                    ),
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => controller.sendMessage(),
                  ),
                ),
                IconButton(
                  onPressed: controller.openEmojiSheet,
                  tooltip: 'Emoji',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.emoji_emotions_outlined,
                    size: 22,
                    color: kColorWhite.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        InkWell(
          onTap: controller.sendMessage,
          customBorder: const CircleBorder(),
          child: Container(
            width: compact ? 44 : 48,
            height: compact ? 44 : 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AudioRoomStageOverlay._neonCyan,
                  AudioRoomStageOverlay._neonViolet,
                  AudioRoomStageOverlay._neonPink,
                ],
              ),
              border: Border.all(color: kColorWhite.withValues(alpha: 0.35)),
              boxShadow: [
                BoxShadow(
                  color: AudioRoomStageOverlay._neonViolet.withValues(
                    alpha: 0.6,
                  ),
                  blurRadius: 14,
                ),
              ],
            ),
            child: const Icon(Icons.send_rounded, color: kColorWhite, size: 20),
          ),
        ),
      ],
    );
  }
}

/// Glowing ring button used across the room action dock.
class _DockOrb extends StatelessWidget {
  const _DockOrb({required this.size, required this.ring, required this.child});

  final double size;
  final List<Color> ring;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: ring,
        ),
        boxShadow: [
          BoxShadow(
            color: ring.first.withValues(alpha: 0.50),
            blurRadius: 14,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              ring.first.withValues(alpha: 0.38),
              const Color(0xFF160A26),
            ],
            radius: 0.85,
          ),
        ),
        child: Center(child: child),
      ),
    );
  }
}

class _ControlButton extends StatelessWidget {
  const _ControlButton({
    required this.icon,
    required this.label,
    required this.compact,
    required this.onTap,
    this.accentGradient,
    this.iconChild,
  });

  final IconData icon;
  final Widget? iconChild;
  final String label;
  final bool compact;
  final VoidCallback? onTap;
  final LinearGradient? accentGradient;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 44.0 : 48.0;
    final ring =
        accentGradient?.colors ??
        [
          kColorWhite.withValues(alpha: 0.45),
          kColorWhite.withValues(alpha: 0.12),
        ];
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _DockOrb(
                size: size,
                ring: ring,
                child:
                    iconChild ??
                    Icon(
                      icon,
                      size: compact ? 20 : 22,
                      color: kColorWhite.withValues(alpha: 0.92),
                    ),
              ),
              const SizedBox(height: 5),
              MediumText(
                text: label,
                fontSize: compact ? 9 : 10,
                color: kColorWhite.withValues(alpha: 0.85),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                align: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GiftControlButton extends StatelessWidget {
  const _GiftControlButton({
    required this.compact,
    required this.coins,
    required this.onTap,
    this.hero = false,
  });

  final bool compact;
  final num coins;
  final VoidCallback onTap;

  /// Big raised centre button of the dock.
  final bool hero;

  @override
  Widget build(BuildContext context) {
    final label = coins >= 1000
        ? '${(coins / 1000).toStringAsFixed(coins >= 10000 ? 0 : 1)}K'
        : coins.toStringAsFixed(0);
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  _DockOrb(
                    size: hero ? (compact ? 62 : 70) : (compact ? 46 : 52),
                    ring: const [
                      Color(0xFFFF7AB8),
                      Color(0xFFFF3EA5),
                      Color(0xFFB026FF),
                    ],
                    child: DockGiftIcon(
                      size: hero ? (compact ? 46 : 52) : (compact ? 34 : 40),
                    ),
                  ),
                  Positioned(
                    right: -10,
                    top: -6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A0B2E),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: kColorWalletAmount.withValues(alpha: 0.7),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.diamond_rounded,
                            color: kColorWalletAmount,
                            size: 10,
                          ),
                          const SizedBox(width: 2),
                          SemiBoldText(
                            text: label,
                            fontSize: 9,
                            color: kColorWhite,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              MediumText(
                text: 'Gift',
                fontSize: compact ? 9 : 10,
                color: kColorWhite.withValues(alpha: 0.85),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                align: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoomHeader extends GetView<LiveBroadcastController> {
  const _RoomHeader({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final title = controller.streamTitle.value.isNotEmpty
          ? controller.streamTitle.value
          : 'Audio Room';
      final roomId = controller.roomId.value.trim();

      return _GlassPanel(
        radius: 22,
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 10,
          vertical: compact ? 8 : 10,
        ),
        constraints: BoxConstraints(minHeight: compact ? 58 : 64),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Video rooms add share + background actions; always use denser
            // chrome and allow the trailing cluster to scale so the bar never
            // overflows (was OVERFLOWED BY ~11px on narrow phones).
            final dense =
                compact || controller.isVideoRoom || constraints.maxWidth < 440;
            final earningsMaxWidth = (constraints.maxWidth * 0.15).clamp(
              48.0,
              dense ? 58.0 : 68.0,
            );
            final trailGap = dense ? Spacing.h4 : Spacing.h8;

            final trailing = <Widget>[
              if (controller.isVideoRoom) ...[
                _CircleButton(
                  icon: Icons.share_rounded,
                  onTap: () => controller.shareRoom(),
                  compact: dense,
                ),
                if (controller.canManageAudioRoomMembers) ...[
                  trailGap,
                  _CircleButton(
                    icon: Icons.wallpaper_rounded,
                    onTap: controller.openRoomBackgroundSheet,
                    compact: dense,
                  ),
                ],
                trailGap,
              ],
              // Floor audience: person + count.
              _FloorAudienceBadge(compact: dense),
              trailGap,
              // Host session earnings (audience can see the pill, not the dialog).
              SessionEarningsBadge(
                key: controller.sessionEarningsBadgeKey,
                tracker: controller.sessionEarnings,
                compact: dense,
                maxWidth: earningsMaxWidth,
                iconColor: const Color(0xFFFFA10A),
                onTap: controller.isHost.value
                    ? controller.openSessionEarningsDialog
                    : null,
              ),
              if (controller.isHost.value) ...[
                trailGap,
                _CircleButton(
                  icon: Icons.power_settings_new_rounded,
                  onTap: controller.confirmEndRoom,
                  compact: dense,
                  iconColor: const Color(0xFFFF3B5C),
                ),
              ],
            ];

            return Row(
              children: [
                _CircleButton(
                  icon: Icons.arrow_back_ios_new_rounded,
                  onTap: controller.leaveRoom,
                  compact: dense,
                  filled: false,
                ),
                dense ? Spacing.h6 : Spacing.h8,
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _openHostProfileSheet,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Neon ring around the host photo.
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const SweepGradient(
                            colors: [
                              AudioRoomStageOverlay._neonPink,
                              AudioRoomStageOverlay._neonViolet,
                              AudioRoomStageOverlay._neonCyan,
                              AudioRoomStageOverlay._neonPink,
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AudioRoomStageOverlay._neonPink.withValues(
                                alpha: 0.45,
                              ),
                              blurRadius: 12,
                            ),
                          ],
                        ),
                        child: AppUserAvatar(
                          name: controller.hostName.value,
                          imageUrl: controller.hostAvatarUrl.value,
                          size: dense ? 34 : 42,
                          border: Border.all(
                            color: const Color(0xFF1A0B2E),
                            width: 1.5,
                          ),
                        ),
                      ),
                      // Small "on air" dot.
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: dense ? 10 : 12,
                          height: dense ? 10 : 12,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AudioRoomStageOverlay._micStart,
                            border: Border.all(
                              color: const Color(0xFF1A0B2E),
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                dense ? Spacing.h6 : Spacing.h10,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SemiBoldText(
                        text: title,
                        fontSize: dense
                            ? TextStyles.k14FontSize
                            : TextStyles.k16FontSize,
                        color: AudioRoomStageOverlay._ink,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              gradient: const LinearGradient(
                                colors: [
                                  AudioRoomStageOverlay._neonPink,
                                  AudioRoomStageOverlay._neonViolet,
                                ],
                              ),
                            ),
                            child: const SemiBoldText(
                              text: 'ID',
                              fontSize: 8,
                              color: kColorWhite,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: AppText(
                              text: roomId.isEmpty ? '--' : roomId,
                              fontSize: dense
                                  ? TextStyles.k10FontSize
                                  : TextStyles.k12FontSize,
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
                Flexible(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: trailing,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      );
    });
  }

  /// AppBar host avatar → same ornate seat profile sheet used for mic seats.
  void _openHostProfileSheet() => _openHostProfile(controller);
}

/// The occupied seat the host sits on, shown in the audio spotlight.
AudioRoomSeatModel? _spotlightHostSeat(LiveBroadcastController controller) {
  for (final seat in controller.audioRoomSeats) {
    if (seat.occupied && seat.isHost) return seat;
  }
  return null;
}

/// Host avatar → same ornate seat profile sheet used for mic seats.
void _openHostProfile(LiveBroadcastController controller) {
  final hostSeat = _resolveHostSeat(controller);
  if (hostSeat == null) return;

  Get.bottomSheet(
    _AudioSeatActionsSheet(
      seat: hostSeat,
      // Profile view only (Message / Gift). Avoid host manage actions
      // like Kick/Mute against the room host from the header entry.
      isHostView: false,
    ),
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    isScrollControlled: true,
  );
}

AudioRoomSeatModel? _resolveHostSeat(LiveBroadcastController controller) {
  // Prefer the live seat model so diamonds / badges / frame match the grid.
  for (final seat in controller.audioRoomSeats) {
    if (seat.occupied && seat.isHost) return seat;
  }
  for (final seat in controller.audioRoomSeats) {
    if (seat.occupied && seat.seatNo == 1) return seat;
  }

  final name = controller.hostName.value.trim();
  final userId = controller.receiverId.value.trim();
  if (name.isEmpty && userId.isEmpty) return null;

  return AudioRoomSeatModel(
    seatNo: 1,
    userId: userId,
    name: name.isEmpty ? 'Host' : name,
    avatarUrl: controller.hostAvatarUrl.value,
    avatarFrameUrl: controller.hostAvatarFrameUrl.value,
    role: 'host',
  );
}

/// Responsive seat-cell metrics so the audio grid fits any phone width
/// without fixed-height overflows (e.g. "BOTTOM OVERFLOWED BY 0.9px").
typedef _SeatLayoutMetrics = AudioRoomSeatLayoutMetrics;

class _MemberGrid extends StatefulWidget {
  const _MemberGrid({
    required this.compact,
    this.maxHeight,
    this.hideSpotlightSeat = false,
  });

  final bool compact;

  /// Audio: the host's seat is shown in the big spotlight above the grid.
  final bool hideSpotlightSeat;

  /// Video only: target height so tiles fill ~70%+ of the middle stage.
  final double? maxHeight;

  @override
  State<_MemberGrid> createState() => _MemberGridState();
}

class _MemberGridState extends State<_MemberGrid> {
  final LiveBroadcastController controller =
      Get.find<LiveBroadcastController>();

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      var seats = controller.audioRoomSeats.toList();
      if (widget.hideSpotlightSeat) {
        final spot = _spotlightHostSeat(controller);
        if (spot != null) {
          seats = seats.where((seat) => seat.seatNo != spot.seatNo).toList();
        }
      }

      return LayoutBuilder(
        builder: (context, constraints) {
          final isVideo = controller.isVideoRoom;

          // Audio: fixed 4-column circular seat stage.
          // Video: equal rectangular tiles sized from seat count + stage height.
          final metrics = isVideo
              ? _SeatLayoutMetrics.videoFromWidth(
                  constraints.maxWidth,
                  compact: widget.compact,
                  seatCount: seats.length,
                  maxHeight:
                      widget.maxHeight ??
                      (constraints.maxHeight.isFinite
                          ? constraints.maxHeight
                          : null),
                )
              : _SeatLayoutMetrics.fromWidth(
                  constraints.maxWidth,
                  compact: widget.compact,
                );

          return GridView.builder(
            shrinkWrap: !isVideo,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: seats.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: isVideo
                  ? metrics.columns
                  : AudioRoomSeatLayoutMetrics.crossAxisCount,
              mainAxisExtent: metrics.mainAxisExtent,
              mainAxisSpacing: metrics.mainAxisSpacing,
              crossAxisSpacing: metrics.crossAxisSpacing,
            ),
            itemBuilder: (context, index) {
              final seat = seats[index];
              if (isVideo) {
                if (seat.isLocked && !seat.occupied) {
                  return _VideoLockedSeatTile(seatNo: seat.seatNo);
                }
                if (!seat.occupied) {
                  return _VideoEmptySeatTile(
                    seatNo: seat.seatNo,
                    metrics: metrics,
                  );
                }
                return _VideoOccupiedSeatTile(seat: seat);
              }

              // Lock icon only on an empty locked mic. Someone already
              // seated stays visible; joining is still blocked.
              if (seat.isLocked && !seat.occupied) {
                return _LockedSeat(seatNo: seat.seatNo, metrics: metrics);
              }
              if (!seat.occupied) {
                return _GridEmptySeat(seatNo: seat.seatNo, metrics: metrics);
              }
              return _MemberSeat(seat: seat, metrics: metrics);
            },
          );
        },
      );
    });
  }
}

// ---------------------------------------------------------------------------
// Video-room seat tiles — equal rounded rectangles (conference-style grid).
// Audio rooms keep the circular premium frames below.
// ---------------------------------------------------------------------------

/// Shared chrome for every video seat: rounded rect, soft frame border.
class _VideoSeatShell extends StatelessWidget {
  const _VideoSeatShell({
    required this.child,
    required this.isHost,
    this.onTap,
  });

  final Widget child;
  final bool isHost;
  final VoidCallback? onTap;

  static const _radius = 18.0;

  @override
  Widget build(BuildContext context) {
    final borderColor = isHost
        ? const Color(0xFFFFC857).withValues(alpha: 0.85)
        : kColorWhite.withValues(alpha: 0.14);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(_radius),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(_radius),
            border: Border.all(color: borderColor, width: isHost ? 1.6 : 1.0),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
              if (isHost)
                BoxShadow(
                  color: const Color(0xFFFFC857).withValues(alpha: 0.18),
                  blurRadius: 16,
                  spreadRadius: 0.5,
                ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(_radius - 0.5),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Occupied video seat: full-bleed camera + mic badge + bottom identity bar.
class _VideoOccupiedSeatTile extends GetView<LiveBroadcastController> {
  const _VideoOccupiedSeatTile({required this.seat});

  final AudioRoomSeatModel seat;

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: controller.seatCoinFlyKeyFor(seat.userId),
      child: _VideoSeatShell(
        isHost: seat.isHost,
        onTap: () => _openSeatActions(context),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final tiny = constraints.maxHeight < 120;
            final pad = tiny ? 5.0 : 8.0;
            return Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.hardEdge,
              children: [
                _SeatVideoFill(
                  userId: seat.userId,
                  name: seat.name,
                  imageUrl: seat.avatarUrl,
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: tiny ? 40 : 52,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x00000000),
                          Color(0x99000000),
                          Color(0xCC000000),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: pad,
                  top: pad,
                  child: _VideoMicBadge(muted: seat.isMuted, compact: tiny),
                ),
                Obx(() {
                  final emoji = controller.seatEmojiFor(seat.userId);
                  if (emoji == null) return const SizedBox.shrink();
                  return Positioned.fill(
                    child: _SeatEmojiReaction(
                      emoji: emoji,
                      size: tiny ? 72 : 104,
                    ),
                  );
                }),
                Positioned(
                  right: pad,
                  top: pad,
                  child: _VideoSeatIndexChip(
                    seatNo: seat.seatNo,
                    compact: tiny,
                  ),
                ),
                Positioned(
                  left: pad,
                  right: pad,
                  bottom: tiny ? 5 : 8,
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SemiBoldText(
                              text: seat.name,
                              fontSize: tiny
                                  ? TextStyles.k10FontSize
                                  : TextStyles.k12FontSize,
                              color: kColorWhite,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (!tiny) const SizedBox(height: 2),
                            Row(
                              children: [
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: RoleBadge(
                                      role: seat.badgeRole,
                                      userId: seat.userId,
                                      useMyRole:
                                          controller.isHost.value &&
                                          seat.isHost,
                                      compact: true,
                                    ),
                                  ),
                                ),
                                _SeatSessionCoinInline(
                                  seat: seat,
                                  compact: tiny,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (!tiny &&
                          seat.avatarFrameUrl?.trim().isNotEmpty == true) ...[
                        const SizedBox(width: 6),
                        _VideoMiniFrameThumb(url: seat.avatarFrameUrl!.trim()),
                      ],
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _openSeatActions(BuildContext context) {
    if (seat.isHost) return;
    Get.bottomSheet(
      _AudioSeatActionsSheet(
        seat: seat,
        isHostView: controller.canManageAudioRoomMembers,
      ),
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      isScrollControlled: true,
    );
  }
}

/// Empty video seat placeholder — same size as occupied tiles.
class _VideoEmptySeatTile extends GetView<LiveBroadcastController> {
  const _VideoEmptySeatTile({required this.seatNo, required this.metrics});

  final int seatNo;
  final _SeatLayoutMetrics metrics;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isManager =
          controller.isHost.value || controller.canManageAudioRoomMembers;
      final actionLabel = isManager
          ? 'Invite'
          : (controller.viewerSitsWithoutApproval ? 'Sit' : 'Request');

      return _VideoSeatShell(
        isHost: false,
        onTap: () => _onEmptySeatTap(),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final h = constraints.maxHeight;
            final tiny = h < 120;
            final avatar =
                (tiny
                        ? metrics.avatarSize.clamp(28.0, 40.0)
                        : metrics.avatarSize.clamp(36.0, 56.0))
                    .toDouble();
            final pad = tiny ? 5.0 : 8.0;
            final plus = tiny ? 22.0 : metrics.addButtonSize;

            return Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.hardEdge,
              children: [
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF1B1528),
                        Color(0xFF12141C),
                        Color(0xFF0B0D14),
                      ],
                    ),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _VideoEmptySeatDashPainter(
                        color: kColorWhite.withValues(alpha: 0.10),
                        radius: 16,
                      ),
                    ),
                  ),
                ),
                // Center: avatar only (no Seat/Empty labels — those overlapped
                // the bottom Invite row on dense 8–12 seat grids).
                Center(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: tiny ? 18 : 22),
                    child: Container(
                      width: avatar,
                      height: avatar,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: kColorWhite.withValues(alpha: 0.06),
                        border: Border.all(
                          color: kColorWhite.withValues(alpha: 0.12),
                        ),
                      ),
                      child: Icon(
                        Icons.person_outline_rounded,
                        color: kColorWhite.withValues(alpha: 0.42),
                        size: avatar * 0.48,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: pad,
                  right: pad,
                  bottom: pad,
                  child: Row(
                    children: [
                      Expanded(
                        child: SemiBoldText(
                          text: actionLabel,
                          fontSize: tiny
                              ? TextStyles.k10FontSize
                              : TextStyles.k12FontSize,
                          color: kColorWhite.withValues(alpha: 0.88),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Container(
                        width: plus,
                        height: plus,
                        decoration: BoxDecoration(
                          color: kColorWhite.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: kColorWhite.withValues(alpha: 0.18),
                          ),
                        ),
                        child: Icon(
                          Icons.add_rounded,
                          color: kColorWhite,
                          size: plus * 0.58,
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  right: pad,
                  top: pad,
                  child: _VideoSeatIndexChip(seatNo: seatNo, compact: tiny),
                ),
              ],
            );
          },
        ),
      );
    });
  }

  void _onEmptySeatTap() {
    final isManager =
        controller.isHost.value || controller.canManageAudioRoomMembers;
    if (isManager) {
      Get.bottomSheet(
        _EmptySeatActionsSheet(seatNo: seatNo),
        backgroundColor: Colors.transparent,
        isScrollControlled: true,
      );
      return;
    }
    unawaited(controller.requestSeatForSeatNo(seatNo));
  }
}

class _VideoLockedSeatTile extends StatelessWidget {
  const _VideoLockedSeatTile({required this.seatNo});

  final int seatNo;

  @override
  Widget build(BuildContext context) {
    return _VideoSeatShell(
      isHost: false,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Color(0xFF12141C)),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.lock_rounded,
                  color: kColorWhite.withValues(alpha: 0.45),
                  size: 28,
                ),
                const SizedBox(height: 8),
                SemiBoldText(
                  text: 'Locked',
                  fontSize: TextStyles.k12FontSize,
                  color: kColorWhite.withValues(alpha: 0.55),
                ),
              ],
            ),
          ),
          Positioned(
            right: 8,
            top: 8,
            child: _VideoSeatIndexChip(seatNo: seatNo),
          ),
        ],
      ),
    );
  }
}

class _VideoMicBadge extends StatelessWidget {
  const _VideoMicBadge({required this.muted, this.compact = false});

  final bool muted;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 22.0 : 28.0;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.48),
        shape: BoxShape.circle,
        border: Border.all(color: kColorWhite.withValues(alpha: 0.14)),
      ),
      child: Icon(
        muted ? Icons.mic_off_rounded : Icons.mic_rounded,
        size: compact ? 12 : 15,
        color: muted ? const Color(0xFFFF6B7A) : kColorWhite,
      ),
    );
  }
}

class _VideoSeatIndexChip extends StatelessWidget {
  const _VideoSeatIndexChip({required this.seatNo, this.compact = false});

  final int seatNo;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 5 : 7,
        vertical: compact ? 2 : 3,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: kColorWhite.withValues(alpha: 0.12)),
      ),
      child: AppText(
        text: '#$seatNo',
        fontSize: TextStyles.k10FontSize,
        color: kColorWhite.withValues(alpha: 0.78),
      ),
    );
  }
}

/// Tiny avatar-frame preview on the identity bar when the user wears one.
class _VideoMiniFrameThumb extends StatelessWidget {
  const _VideoMiniFrameThumb({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: kColorWhite.withValues(alpha: 0.22)),
        image: DecorationImage(
          image: NetworkImage(ApiImageUtils.normalize(url) ?? url),
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}

class _SeatEmojiReaction extends StatefulWidget {
  const _SeatEmojiReaction({required this.emoji, required this.size});

  final Map<String, String> emoji;
  final double size;

  @override
  State<_SeatEmojiReaction> createState() => _SeatEmojiReactionState();
}

class _SeatEmojiReactionState extends State<_SeatEmojiReaction>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..forward();
  }

  @override
  void didUpdateWidget(covariant _SeatEmojiReaction oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.emoji['id'] != widget.emoji['id'] ||
        oldWidget.emoji['image'] != widget.emoji['image'] ||
        oldWidget.emoji['playbackNonce'] != widget.emoji['playbackNonce']) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = widget.emoji['image']?.trim().isNotEmpty == true
        ? widget.emoji['image']!.trim()
        : widget.emoji['code']?.trim() ?? '😊';
    final nonce = widget.emoji['playbackNonce'] ?? '';
    final displayImage = _withPlaybackNonce(image, nonce);
    final playbackKey =
        '${widget.emoji['id'] ?? image}_${widget.emoji['playbackNonce'] ?? ''}';
    final size = widget.size.clamp(42.0, 130.0);

    return IgnorePointer(
      child: Center(
        child: ScaleTransition(
          scale: CurvedAnimation(parent: _controller, curve: Curves.elasticOut),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.black.withValues(alpha: 0.10),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFFD84D).withValues(alpha: 0.25),
                  blurRadius: 22,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: EmojiMediaView(
              key: ValueKey(playbackKey),
              image: displayImage,
              fit: BoxFit.contain,
              emojiFontSize: size * 0.76,
            ),
          ),
        ),
      ),
    );
  }

  String _withPlaybackNonce(String image, String nonce) {
    if (nonce.isEmpty) return image;
    final uri = Uri.tryParse(image);
    if (uri == null || !uri.hasScheme) return image;
    final path = uri.path.toLowerCase();
    if (!path.endsWith('.gif')) return image;
    return uri
        .replace(
          queryParameters: {...uri.queryParameters, 'emoji_playback': nonce},
        )
        .toString();
  }
}

/// Soft dashed outline painted inside empty video seats.
class _VideoEmptySeatDashPainter extends CustomPainter {
  _VideoEmptySeatDashPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(6, 6, size.width - 12, size.height - 12),
      Radius.circular(radius),
    );
    // Approximate a dashed look with a path metric dash.
    final path = Path()..addRRect(rect);
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = distance + 5;
        canvas.drawPath(
          metric.extractPath(distance, next.clamp(0, metric.length)),
          paint,
        );
        distance += 10;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _VideoEmptySeatDashPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.radius != radius;
  }
}

/// Full-bleed Zego camera for rectangular video seats.
///
/// ZegoAudioVideoView reads [ZegoScreenUtil] late fields. On brand-new rooms
/// the PrebuiltCall may not have initialized ScreenUtil yet, which flashes
/// `LateInitializationError: Field '_data' has not been initialized`.
/// We show the avatar until ScreenUtil + the call engine are ready.
class _SeatVideoFill extends StatefulWidget {
  const _SeatVideoFill({
    required this.userId,
    required this.name,
    required this.imageUrl,
  });

  final String userId;
  final String name;
  final String? imageUrl;

  @override
  State<_SeatVideoFill> createState() => _SeatVideoFillState();
}

class _SeatVideoFillState extends State<_SeatVideoFill> {
  bool _screenUtilReady = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ensureScreenUtil();
  }

  void _ensureScreenUtil() {
    if (_screenUtilReady) return;
    if (MediaQuery.maybeOf(context) == null) return;
    try {
      // Probe — throws LateInitializationError when not configured yet.
      final _ = ZegoScreenUtil().screenWidth;
      _screenUtilReady = true;
    } catch (_) {
      try {
        ZegoScreenUtil.init(context);
        _screenUtilReady = true;
      } catch (_) {
        _screenUtilReady = false;
      }
    }
    if (_screenUtilReady && mounted) {
      // Rebuild once ScreenUtil is ready so the camera tile can mount safely.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    _ensureScreenUtil();

    final zegoId = ZegoLiveIdUtils.sanitizeUserId(widget.userId.trim());
    if (zegoId.isEmpty) {
      return _videoFallbackAvatar();
    }

    final controller = Get.find<LiveBroadcastController>();
    return Obx(() {
      final _ = controller.zegoMediaUsersTick.value;
      // Wait for group-call login so Zego user/stream state exists.
      if (!controller.isZegoConnected.value || !_screenUtilReady) {
        return _videoFallbackAvatar();
      }

      ZegoUIKitUser? matched;
      try {
        for (final user in ZegoUIKit().getAllUsers()) {
          if (user.id == zegoId ||
              ZegoLiveIdUtils.sanitizeUserId(user.id) == zegoId) {
            matched = user;
            break;
          }
        }
      } catch (_) {
        return _videoFallbackAvatar();
      }
      // A synthetic user (not yet in the room) mounts a black PlatformView.
      if (matched == null) {
        return _videoFallbackAvatar();
      }

      return ZegoAudioVideoView(
        user: matched,
        borderRadius: 0,
        borderColor: Colors.transparent,
        backgroundBuilder: (context, size, user, extraInfo) {
          return _videoFallbackAvatar();
        },
        avatarConfig: ZegoAvatarConfig(
          showInAudioMode: true,
          showSoundWavesInAudioMode: false,
          builder: (context, size, user, extraInfo) {
            return AppUserAvatar(
              name: widget.name,
              imageUrl: widget.imageUrl,
              size: size.shortestSide * 0.42,
            );
          },
        ),
      );
    });
  }

  Widget _videoFallbackAvatar() {
    return ColoredBox(
      color: const Color(0xFF1A1228),
      child: Center(
        child: AppUserAvatar(
          name: widget.name,
          imageUrl: widget.imageUrl,
          size: 72,
        ),
      ),
    );
  }
}

/// Scales seat content down if fonts/accessibility push past the cell height.
Widget _seatCellShell({required Widget child}) {
  return Align(
    alignment: Alignment.topCenter,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.topCenter,
      child: child,
    ),
  );
}

class _MemberSeat extends GetView<LiveBroadcastController> {
  const _MemberSeat({required this.seat, required this.metrics});

  final AudioRoomSeatModel seat;
  final _SeatLayoutMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final glow = seat.isHost
        ? AudioRoomStageOverlay._seatGold
        : AudioRoomStageOverlay._neonPink;
    return KeyedSubtree(
      key: controller.seatCoinFlyKeyFor(seat.userId),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _openSeatActions(context),
        child: _seatCellShell(
          child: SizedBox(
            width: metrics.frameSize + 4,
            child: _SeatSpeaking(
              userId: seat.userId,
              muted: seat.isMuted,
              builder: (speaking) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(height: metrics.topInset),
                  Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      // Soft halo; it brightens while this person talks.
                      IgnorePointer(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          width: metrics.avatarSize * 1.3,
                          height: metrics.avatarSize * 1.3,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: glow.withValues(
                                  alpha: seat.isMuted
                                      ? 0
                                      : (speaking ? 0.70 : 0.30),
                                ),
                                blurRadius: speaking ? 30 : 22,
                                spreadRadius: speaking ? 4 : 1,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (speaking)
                        Positioned(
                          left: -metrics.badgeSize * 0.35,
                          child: _SoundBars(
                            height: metrics.frameSize * 0.34,
                            color: glow,
                          ),
                        ),
                      if (speaking)
                        Positioned(
                          right: -metrics.badgeSize * 0.35,
                          child: _SoundBars(
                            height: metrics.frameSize * 0.34,
                            color: glow,
                            phase: 1.7,
                          ),
                        ),
                      _PremiumAvatarFrame(
                        name: seat.name,
                        imageUrl: seat.avatarUrl,
                        frameUrl: seat.avatarFrameUrl,
                        muted: seat.isMuted,
                        isHost: seat.isHost,
                        seatNo: seat.seatNo,
                        frameSize: metrics.frameSize,
                        avatarSize: metrics.avatarSize,
                      ),
                      if (speaking)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: metrics.frameSize * 0.16,
                          child: const Center(child: _SpeakingTag()),
                        ),
                      Positioned(
                        right: 0,
                        bottom: metrics.frameSize * 0.06,
                        child: _MicBubble(muted: seat.isMuted, small: true),
                      ),
                      Obx(() {
                        final emoji = controller.seatEmojiFor(seat.userId);
                        if (emoji == null) return const SizedBox.shrink();
                        return _SeatEmojiReaction(
                          emoji: emoji,
                          size: metrics.frameSize * 0.96,
                        );
                      }),
                      if (seat.hasJoinableFollowerPk)
                        Positioned(
                          right: -6,
                          top: -6,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () =>
                                controller.joinFollowerPkFromSeat(seat),
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFFFF3EA5),
                                    Color(0xFFFF8A2A),
                                  ],
                                ),
                                border: Border.all(
                                  color: kColorWhite,
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(
                                      0xFFFF3EA5,
                                    ).withValues(alpha: 0.5),
                                    blurRadius: 10,
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.bolt_rounded,
                                color: kColorWhite,
                                size: 16,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: metrics.gapAfterFrame),
                  _SeatPill(
                    text: '${seat.seatNo}. ${seat.name}',
                    colors: seat.seatNo.isOdd
                        ? const [Color(0xFFFF4FD8), Color(0xFFB026FF)]
                        : const [Color(0xFF38A8FF), Color(0xFF5B3BFF)],
                    maxWidth: metrics.frameSize + 4,
                  ),
                  const SizedBox(height: 3),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        RoleBadge(
                          role: seat.badgeRole,
                          userId: seat.userId,
                          useMyRole: controller.isHost.value && seat.isHost,
                          compact: true,
                        ),
                        _SeatSessionCoinInline(seat: seat, compact: true),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openSeatActions(BuildContext context) {
    if (seat.isHost) return;
    Get.bottomSheet(
      _AudioSeatActionsSheet(
        seat: seat,
        isHostView: controller.canManageAudioRoomMembers,
      ),
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      isScrollControlled: true,
    );
  }
}

/// Shown in place of mute / kick when the person has active SVIP.
class _SvipProtectedNote extends StatelessWidget {
  const _SvipProtectedNote();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: const LinearGradient(
          colors: [Color(0x33FFD56A), Color(0x22FF8F00)],
        ),
        border: Border.all(
          color: const Color(0xFFFFD56A).withValues(alpha: 0.7),
        ),
      ),
      child: const Row(
        children: [
          Icon(
            Icons.workspace_premium_rounded,
            color: Color(0xFFFFD56A),
            size: 18,
          ),
          SizedBox(width: 8),
          Expanded(
            child: SemiBoldText(
              text: 'SVIP — host cannot mute or remove',
              fontSize: TextStyles.k12FontSize,
              color: Color(0xFFFFF3D0),
            ),
          ),
        ],
      ),
    );
  }
}

class _AudioSeatActionsSheet extends GetView<LiveBroadcastController> {
  const _AudioSeatActionsSheet({required this.seat, required this.isHostView});

  static const _frameRed = Color(0xFF8E1B24);
  static const _goldBright = Color(0xFFFFD56A);
  static const _goldDeep = Color(0xFFC4891A);
  static const _goldChampagne = Color(0xFFF6E7C3);
  static const _ink = Color(0xFF2A1A12);

  final AudioRoomSeatModel seat;
  final bool isHostView;

  @override
  Widget build(BuildContext context) {
    final actions = _buildActions(context);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.75;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(10, 0, 10, bottomInset + 10),
      child: SizedBox(
        height: maxHeight,
        child: _OrnateMemberProfileCard(
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: SizedBox(height: 4),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                child: _dragHandle(),
              ),
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _profileStage(),
                      Spacing.v8,
                      _roleRibbon(),
                      Spacing.v12,
                      _identityBlock(context),
                      Spacing.v12,
                      _badgeShowcase(),
                      Spacing.v10,
                      _collectionRow(
                        title: 'Room',
                        background: const Color(0xFFF08FA8),
                        child: _roomStatsRow(),
                      ),
                      Spacing.v16,
                      if (isHostView &&
                          (seat.isSvip ||
                              seat.isVip ||
                              controller.isKnownSvipUser(seat.userId))) ...[
                        const _SvipProtectedNote(),
                        Spacing.v10,
                      ],
                      _actionsGrid(actions),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Center avatar with icon-only floating orbs (no truncated labels).
  Widget _profileStage() {
    final pattiLabel = VipEntranceOverlay.formatPattiLabel(seat.pattiStyle);
    final orbs = <_ProfileOrbData>[
      if (seat.isCoinsSeller)
        const _ProfileOrbData(
          tip: 'Coin Seller',
          icon: Icons.storefront_rounded,
          colors: [Color(0xFFFFE082), Color(0xFFFF8F00)],
        ),
      if (seat.isVip)
        const _ProfileOrbData(
          tip: 'VIP Member',
          icon: Icons.workspace_premium_rounded,
          colors: [Color(0xFFFFE0B2), Color(0xFFFF6B35)],
        ),
      if (seat.isAdmin)
        const _ProfileOrbData(
          tip: 'Room Admin',
          icon: Icons.shield_rounded,
          colors: [Color(0xFFB794FF), Color(0xFF6A3DFF)],
        ),
      if (seat.seatNo > 0)
        _ProfileOrbData(
          tip: 'Seat ${seat.seatNo}',
          icon: Icons.event_seat_rounded,
          colors: const [Color(0xFFB2EBF2), Color(0xFF1A9FD4)],
        ),
      if (pattiLabel.isNotEmpty)
        _ProfileOrbData(
          tip: '$pattiLabel Patti',
          icon: Icons.auto_awesome_rounded,
          colors: const [Color(0xFFFFF59D), Color(0xFFD4AF37)],
        ),
      if (seat.isMuted)
        const _ProfileOrbData(
          tip: 'Muted',
          icon: Icons.mic_off_rounded,
          colors: [Color(0xFFFFCDD2), Color(0xFFC62828)],
        ),
    ];

    // Place up to 4 orbs around the frame.
    final topLeft = orbs.isNotEmpty ? orbs[0] : null;
    final topRight = orbs.length > 1 ? orbs[1] : null;
    final bottomLeft = orbs.length > 2 ? orbs[2] : null;
    final bottomRight = orbs.length > 3 ? orbs[3] : null;

    return SizedBox(
      height: 168,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          _PremiumAvatarFrame(
            name: seat.name,
            imageUrl: seat.avatarUrl,
            frameUrl: seat.avatarFrameUrl,
            muted: seat.isMuted,
            isHost: seat.isHost,
            seatNo: seat.seatNo,
            frameSize: 132,
            avatarSize: 74,
          ),
          if (topLeft != null)
            Positioned(left: 8, top: 10, child: _profileOrb(topLeft)),
          if (topRight != null)
            Positioned(right: 8, top: 10, child: _profileOrb(topRight)),
          if (bottomLeft != null)
            Positioned(left: 18, bottom: 8, child: _profileOrb(bottomLeft)),
          if (bottomRight != null)
            Positioned(right: 18, bottom: 8, child: _profileOrb(bottomRight)),
        ],
      ),
    );
  }

  Widget _profileOrb(_ProfileOrbData orb) {
    return Tooltip(
      message: orb.tip,
      triggerMode: TooltipTriggerMode.tap,
      decoration: BoxDecoration(
        color: const Color(0xFF2A1A12),
        borderRadius: BorderRadius.circular(10),
      ),
      textStyle: const TextStyle(color: kColorWhite, fontSize: 11),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(colors: orb.colors),
          border: Border.all(color: Colors.white, width: 1.6),
          boxShadow: [
            BoxShadow(
              color: orb.colors.last.withValues(alpha: 0.4),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Icon(orb.icon, size: 18, color: kColorWhite),
      ),
    );
  }

  Widget _identityBlock(BuildContext context) {
    return Column(
      children: [
        SemiBoldText(
          text: seat.name,
          fontSize: TextStyles.k18FontSize,
          color: _ink,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          align: TextAlign.center,
        ),
        Spacing.v8,
        RoleBadge(
          role: seat.badgeRole,
          userId: seat.userId,
          useMyRole: controller.isHost.value && seat.isHost,
        ),
        Spacing.v8,
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            _metaPill(
              icon: Icons.info_outline_rounded,
              label: 'User ID',
              accent: const Color(0xFFFF4DC4),
              onTap: () => _showUserIdCard(context),
            ),
            if (seat.seatNo > 0)
              _metaPill(
                icon: Icons.event_seat_rounded,
                label: 'Seat ${seat.seatNo}',
                accent: const Color(0xFF1A9FD4),
              ),
            Obx(() {
              if (!controller.shouldShowSeatSessionCoins(seat)) {
                return const SizedBox.shrink();
              }
              return _metaPill(
                icon: Icons.diamond_rounded,
                label: '${controller.sessionCoinsForSeat(seat)}',
                accent: const Color(0xFF2ED3FF),
              );
            }),
            if (seat.isVip)
              _metaPill(
                icon: Icons.workspace_premium_rounded,
                label: 'VIP',
                accent: _goldDeep,
              ),
          ],
        ),
      ],
    );
  }

  Widget _metaPill({
    required IconData icon,
    required String label,
    required Color accent,
    VoidCallback? onTap,
  }) {
    final child = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Colors.white.withValues(alpha: 0.55),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.12),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: accent),
          Spacing.h4,
          SemiBoldText(
            text: label,
            fontSize: TextStyles.k10FontSize,
            color: _ink,
          ),
        ],
      ),
    );

    if (onTap == null) return child;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: child,
      ),
    );
  }

  void _showUserIdCard(BuildContext context) {
    final id = seat.userId.trim();
    if (id.isEmpty) {
      AppToast.showError(context, 'No user ID available');
      return;
    }

    Get.dialog<void>(
      Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 36),
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF2A1638), Color(0xFF140C22)],
            ),
            border: Border.all(color: _goldBright.withValues(alpha: 0.45)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFFFF4DC4).withValues(alpha: 0.18),
                      border: Border.all(
                        color: const Color(0xFFFF4DC4).withValues(alpha: 0.45),
                      ),
                    ),
                    child: const Icon(
                      Icons.badge_rounded,
                      size: 18,
                      color: Color(0xFFFF4DC4),
                    ),
                  ),
                  Spacing.h10,
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SemiBoldText(
                          text: 'User ID',
                          fontSize: TextStyles.k14FontSize,
                          color: kColorWhite,
                        ),
                        AppText(
                          text: 'Tap copy to share this profile',
                          fontSize: TextStyles.k10FontSize,
                          color: Colors.white54,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: Get.back,
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Colors.white54,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              Spacing.v12,
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.1),
                  ),
                ),
                child: SelectableText(
                  id,
                  style: const TextStyle(
                    color: kColorWhite,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ),
              Spacing.v12,
              SizedBox(
                width: double.infinity,
                height: 44,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFF8F00), Color(0xFFFF4081)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: id));
                        Get.back();
                        AppToast.showSuccess(context, 'ID copied');
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: const Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.copy_rounded,
                              color: kColorWhite,
                              size: 16,
                            ),
                            SizedBox(width: 6),
                            SemiBoldText(
                              text: 'Copy ID',
                              fontSize: TextStyles.k12FontSize,
                              color: kColorWhite,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      barrierColor: Colors.black.withValues(alpha: 0.55),
    );
  }

  List<_SeatActionData> _buildActions(BuildContext context) {
    if (isHostView) {
      final canClearSeat =
          seat.seatNo > 1 &&
          seat.occupied &&
          seat.role.trim().toLowerCase() != 'host';
      final protected =
          seat.isSvip || seat.isVip || controller.isKnownSvipUser(seat.userId);
      return [
        if (!protected || seat.isMuted)
          _SeatActionData(
            icon: seat.isMuted ? Icons.mic_rounded : Icons.mic_off_rounded,
            label: seat.isMuted ? 'Unmute' : 'Mute',
            accent: const Color(0xFF7AD7FF),
            onTap: () =>
                controller.updateAudioSeatMic(seat: seat, mute: !seat.isMuted),
          ),
        if (canClearSeat && !protected)
          _SeatActionData(
            icon: Icons.event_seat_rounded,
            label: 'Remove from seat',
            accent: const Color(0xFFFFB347),
            onTap: () => controller.removeUserFromAudioSeat(seat),
          ),
        if (!protected)
          _SeatActionData(
            icon: Icons.person_remove_rounded,
            label: 'Kick off',
            accent: const Color(0xFFFF6B6B),
            onTap: () => controller.kickAudioRoomUser(seat),
          ),
        _SeatActionData(
          icon: Icons.admin_panel_settings_rounded,
          label: seat.isAdmin ? 'Remove admin' : 'Make admin',
          accent: _goldBright,
          onTap: () => controller.setAudioRoomAdmin(
            seat: seat,
            makeAdmin: !seat.isAdmin,
          ),
        ),
        if (controller.isAudioRoom && seat.seatNo > 1)
          _SeatActionData(
            icon: seat.isLocked
                ? Icons.lock_open_rounded
                : Icons.lock_rounded,
            label: seat.isLocked ? 'Unlock Seat' : 'Lock Seat',
            accent: const Color(0xFFC9A7FF),
            onTap: () => controller.setAudioSeatLocked(
              seatNo: seat.seatNo,
              lock: !seat.isLocked,
            ),
          ),
        _SeatActionData(
          icon: Icons.chat_bubble_outline_rounded,
          label: 'Message',
          accent: const Color(0xFFFF8FB8),
          onTap: () => _openMessage(context),
        ),
        _SeatActionData(
          icon: kGiftIcon,
          label: 'Gift',
          accent: const Color(0xFFFFB347),
          onTap: _openGift,
        ),
      ];
    }

    return [
      _SeatActionData(
        icon: Icons.chat_bubble_outline_rounded,
        label: 'Message',
        accent: const Color(0xFFFF8FB8),
        onTap: () => _openMessage(context),
      ),
      _SeatActionData(
        icon: kGiftIcon,
        label: 'Send gift',
        accent: const Color(0xFFFFB347),
        onTap: _openGift,
      ),
    ];
  }

  Widget _dragHandle() {
    return Container(
      width: 42,
      height: 4,
      decoration: BoxDecoration(
        color: _frameRed.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(99),
      ),
    );
  }

  Widget _roleRibbon() {
    final isCoinSeller = seat.isCoinsSeller;
    final label = seat.isHost
        ? 'Room Host'
        : seat.isAdmin
        ? 'Room Admin'
        : isCoinSeller
        ? 'Coin Seller'
        : seat.isVip
        ? 'VIP Member'
        : 'Room Member';

    final colors = isCoinSeller && !seat.isHost && !seat.isAdmin
        ? const [Color(0xFFFF8F00), Color(0xFFFF4081), Color(0xFFFF8F00)]
        : const [Color(0xFFB71C1C), Color(0xFF8E1B24), Color(0xFFB71C1C)];

    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: _goldBright, width: 1.2),
          boxShadow: [
            BoxShadow(
              color:
                  (isCoinSeller && !seat.isHost && !seat.isAdmin
                          ? const Color(0xFFFF8F00)
                          : _frameRed)
                      .withValues(alpha: 0.35),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isCoinSeller && !seat.isHost && !seat.isAdmin) ...[
              const Icon(
                Icons.storefront_rounded,
                size: 14,
                color: _goldChampagne,
              ),
              Spacing.h4,
            ],
            SemiBoldText(
              text: label,
              fontSize: TextStyles.k12FontSize,
              color: _goldChampagne,
            ),
          ],
        ),
      ),
    );
  }

  Widget _collectionRow({
    required String title,
    required Color background,
    required Widget child,
    Color? borderColor,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            background,
            Color.lerp(background, Colors.black, 0.18) ?? background,
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: (borderColor ?? kColorWhite).withValues(alpha: 0.28),
        ),
        boxShadow: [
          BoxShadow(
            color: (borderColor ?? Colors.black).withValues(alpha: 0.16),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          SizedBox(
            width: 54,
            child: Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w700,
                color: kColorWhite.withValues(alpha: 0.95),
                shadows: [
                  Shadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    offset: const Offset(0, 1),
                    blurRadius: 2,
                  ),
                ],
              ),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }

  Widget _badgeShowcase() {
    return Obx(() {
      final pattiLabel = VipEntranceOverlay.formatPattiLabel(seat.pattiStyle);
      final medals = <_BadgeMedalData>[
        if (seat.isAdmin)
          const _BadgeMedalData(
            label: 'Admin',
            icon: Icons.shield_rounded,
            colors: [Color(0xFFB794FF), Color(0xFF7B5CFF), Color(0xFF5A2FE0)],
          ),
        if (seat.isCoinsSeller)
          const _BadgeMedalData(
            label: 'Seller',
            icon: Icons.storefront_rounded,
            colors: [Color(0xFFFFE082), Color(0xFFFFC107), Color(0xFFFF8F00)],
          ),
        if (seat.isVip)
          const _BadgeMedalData(
            label: 'VIP',
            icon: Icons.workspace_premium_rounded,
            colors: [Color(0xFFFFE0B2), Color(0xFFFFB347), Color(0xFFFF6B35)],
          ),
        if (pattiLabel.isNotEmpty)
          _BadgeMedalData(
            label: pattiLabel,
            icon: Icons.auto_awesome_rounded,
            colors: const [
              Color(0xFFFFF59D),
              Color(0xFFFFDF00),
              Color(0xFFD4AF37),
            ],
          ),
        if (seat.isMuted)
          const _BadgeMedalData(
            label: 'Muted',
            icon: Icons.mic_off_rounded,
            colors: [Color(0xFFFFCDD2), Color(0xFFFF6B6B), Color(0xFFC62828)],
          )
        else
          const _BadgeMedalData(
            label: 'Live Mic',
            icon: Icons.mic_rounded,
            colors: [Color(0xFFB9F6CA), Color(0xFF2FE56E), Color(0xFF00C853)],
          ),
        if (controller.shouldShowSeatSessionCoins(seat))
          _BadgeMedalData(
            label: 'x${controller.sessionCoinsForSeat(seat)}',
            icon: Icons.diamond_rounded,
            colors: const [
              Color(0xFFB2EBF2),
              Color(0xFF2ED3FF),
              Color(0xFF1A9FD4),
            ],
          ),
      ];

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF2A1638).withValues(alpha: 0.92),
              const Color(0xFF140C22).withValues(alpha: 0.95),
              const Color(0xFF1A1030),
            ],
          ),
          border: Border.all(color: _goldBright.withValues(alpha: 0.45)),
          boxShadow: [
            BoxShadow(
              color: _goldDeep.withValues(alpha: 0.22),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFFE082), Color(0xFFFF8F00)],
                    ),
                    border: Border.all(color: Colors.white, width: 1.2),
                  ),
                  child: const Icon(
                    Icons.emoji_events_rounded,
                    size: 15,
                    color: kColorWhite,
                  ),
                ),
                Spacing.h8,
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SemiBoldText(
                        text: 'Badge Showcase',
                        fontSize: TextStyles.k12FontSize,
                        color: kColorWhite,
                      ),
                      AppText(
                        text: 'Collected honors on this profile',
                        fontSize: TextStyles.k10FontSize,
                        color: Colors.white54,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _goldBright.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _goldBright.withValues(alpha: 0.4),
                    ),
                  ),
                  child: SemiBoldText(
                    text: '${medals.length}',
                    fontSize: TextStyles.k10FontSize,
                    color: _goldChampagne,
                  ),
                ),
              ],
            ),
            Spacing.v12,
            if (medals.isEmpty)
              const AppText(
                text: 'No badges unlocked yet',
                fontSize: TextStyles.k10FontSize,
                color: Colors.white54,
              )
            else
              SizedBox(
                height: 108,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: medals.length,
                  separatorBuilder: (_, __) => Spacing.h10,
                  itemBuilder: (_, index) =>
                      _badgeMedalCard(medals[index], featured: index == 0),
                ),
              ),
          ],
        ),
      );
    });
  }

  Widget _badgeMedalCard(_BadgeMedalData medal, {bool featured = false}) {
    final accent = medal.colors.length > 1
        ? medal.colors[1]
        : medal.colors.first;
    final size = featured ? 54.0 : 48.0;

    return SizedBox(
      width: featured ? 78 : 70,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Ribbon
          Container(
            width: 22,
            height: 10,
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(4),
              ),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  accent.withValues(alpha: 0.95),
                  accent.withValues(alpha: 0.55),
                ],
              ),
            ),
          ),
          Transform.translate(
            offset: const Offset(0, -2),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: SweepGradient(
                  colors: [
                    medal.colors.first,
                    accent,
                    medal.colors.last,
                    medal.colors.first,
                  ],
                ),
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.55),
                    blurRadius: 16,
                    spreadRadius: 1,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Container(
                margin: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Colors.white.withValues(alpha: 0.35),
                      accent.withValues(alpha: 0.85),
                      medal.colors.last,
                    ],
                  ),
                ),
                child: Icon(
                  medal.icon,
                  size: featured ? 22 : 20,
                  color: kColorWhite,
                ),
              ),
            ),
          ),
          Spacing.v6,
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: Colors.white.withValues(alpha: 0.08),
              border: Border.all(color: accent.withValues(alpha: 0.35)),
            ),
            child: SemiBoldText(
              text: medal.label,
              fontSize: TextStyles.k10FontSize,
              color: kColorWhite,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              align: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Widget _roomStatsRow() {
    return Obx(() {
      final sessionCoins = controller.shouldShowSeatSessionCoins(seat)
          ? controller.sessionCoinsForSeat(seat)
          : null;
      return Row(
        children: [
          if (sessionCoins != null) ...[
            _statChip(
              icon: Icons.diamond_rounded,
              label: '$sessionCoins',
              color: const Color(0xFF2ED3FF),
            ),
            Spacing.h8,
          ],
          _statChip(
            icon: Icons.event_seat_rounded,
            label: 'Seat ${seat.seatNo}',
            color: const Color(0xFFFFB347),
          ),
          const Spacer(),
          Icon(
            Icons.chevron_right_rounded,
            color: kColorWhite.withValues(alpha: 0.8),
            size: 22,
          ),
        ],
      );
    });
  }

  Widget _statChip({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: kColorWhite.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          Spacing.h4,
          SemiBoldText(
            text: label,
            fontSize: TextStyles.k10FontSize,
            color: kColorWhite,
          ),
        ],
      ),
    );
  }

  Widget _actionsGrid(List<_SeatActionData> actions) {
    if (actions.length <= 2) {
      return Row(
        children: actions
            .map(
              (action) => Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: _SeatActionButton(action: action),
                ),
              ),
            )
            .toList(),
      );
    }

    // Host manage: 3 + remaining in a calm two-row grid.
    final top = actions.take(3).toList();
    final bottom = actions.skip(3).toList();
    return Column(
      children: [
        Row(
          children: top
              .map(
                (action) => Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: _SeatActionButton(action: action),
                  ),
                ),
              )
              .toList(),
        ),
        if (bottom.isNotEmpty) ...[
          Spacing.v12,
          Row(
            children: [
              ...bottom.map(
                (action) => Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: _SeatActionButton(action: action),
                  ),
                ),
              ),
              // Keep second row visually balanced when it has fewer tiles.
              if (bottom.length < 3)
                ...List.generate(
                  3 - bottom.length,
                  (_) => const Expanded(child: SizedBox()),
                ),
            ],
          ),
        ],
      ],
    );
  }

  void _openMessage(BuildContext context) {
    final receiverId = seat.userId.trim();
    if (receiverId.isEmpty) {
      Get.back();
      _showActionToast(
        'Message unavailable',
        'This user id is missing from the room member data.',
        isError: true,
      );
      return;
    }

    Get.back();
    unawaited(controller.openChatWithSeatMember(context, seat: seat));
  }

  void _openGift() {
    final receiverId = seat.userId.trim();
    if (receiverId.isEmpty) {
      Get.back();
      _showActionToast(
        'Gift not available',
        'This user id is missing from the room member data.',
        isError: true,
      );
      return;
    }
    controller.openGiftsSheet(
      receiverId: receiverId,
      receiverName: seat.name,
      roomGift: false,
    );
  }

  void _showActionToast(String title, String message, {bool isError = false}) {
    final context = Get.context ?? Get.key.currentContext;
    if (context == null || !context.mounted) return;
    if (isError) {
      AppToast.showError(context, message, title: title);
    } else {
      AppToast.showSuccess(context, message, title: title);
    }
  }
}

class _SeatActionData {
  const _SeatActionData({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.accent,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color accent;
}

class _SeatActionButton extends StatelessWidget {
  const _SeatActionButton({required this.action});

  final _SeatActionData action;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: action.onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: kColorWhite,
                  border: Border.all(
                    color: action.accent.withValues(alpha: 0.55),
                    width: 1.4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: action.accent.withValues(alpha: 0.22),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(action.icon, color: action.accent, size: 23),
              ),
              Spacing.v6,
              SemiBoldText(
                text: action.label,
                fontSize: TextStyles.k10FontSize,
                color: const Color(0xFF2A1A12),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                align: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileOrbData {
  const _ProfileOrbData({
    required this.tip,
    required this.icon,
    required this.colors,
  });

  final String tip;
  final IconData icon;
  final List<Color> colors;
}

class _BadgeMedalData {
  const _BadgeMedalData({
    required this.label,
    required this.icon,
    required this.colors,
  });

  final String label;
  final IconData icon;
  final List<Color> colors;
}

/// Ornate red/gold profile card shell — matches premium room-member reference.
class _OrnateMemberProfileCard extends StatelessWidget {
  const _OrnateMemberProfileCard({required this.child});

  static const _salmon = Color(0xFFF2B8A7);
  static const _salmonDeep = Color(0xFFE89B88);
  static const _frameRed = Color(0xFF8E1B24);
  static const _frameRedDark = Color(0xFF5C0D14);
  static const _goldBright = Color(0xFFFFD56A);
  static const _goldDeep = Color(0xFFC4891A);

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: _frameRed.withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              _frameRedDark,
              _frameRed,
              _goldDeep,
              _frameRed,
              _frameRedDark,
            ],
            stops: [0.0, 0.22, 0.5, 0.78, 1.0],
          ),
        ),
        padding: const EdgeInsets.all(5),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_goldBright, _goldDeep, _goldBright],
            ),
          ),
          padding: const EdgeInsets.all(2.5),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(
              children: [
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [_salmon, _salmonDeep, _salmon],
                        stops: [0.0, 0.55, 1.0],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 3,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          _goldBright.withValues(alpha: 0.0),
                          _goldBright.withValues(alpha: 0.85),
                          _goldBright.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(left: 6, top: 28, bottom: 28, child: _sidePillar()),
                Positioned(right: 6, top: 28, bottom: 28, child: _sidePillar()),
                Positioned.fill(child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sidePillar() {
    return Container(
      width: 5,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(3),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            _goldBright.withValues(alpha: 0.15),
            _goldBright.withValues(alpha: 0.55),
            _goldDeep.withValues(alpha: 0.45),
            _goldBright.withValues(alpha: 0.15),
          ],
        ),
      ),
    );
  }
}

class _PremiumAvatarFrame extends StatelessWidget {
  const _PremiumAvatarFrame({
    required this.name,
    required this.imageUrl,
    this.frameUrl,
    required this.muted,
    required this.isHost,
    required this.seatNo,
    this.frameSize = 112,
    this.avatarSize = 64,
  });

  final String name;
  final String? imageUrl;
  final String? frameUrl;
  final bool muted;
  final bool isHost;
  final int seatNo;
  final double frameSize;
  final double avatarSize;

  @override
  Widget build(BuildContext context) {
    return _AudioSeatFrame(
      assetPath: _AudioSeatFrame.assetForSeat(seatNo, isHost: isHost),
      frameUrl: frameUrl,
      muted: muted,
      size: frameSize,
      contentSize: avatarSize,
      child: AppUserAvatar(
        showFrame: false,
        name: name,
        imageUrl: imageUrl,
        size: avatarSize,
        border: Border.all(
          color: kColorWhite.withValues(alpha: 0.90),
          width: 1.6,
        ),
      ),
    );
  }
}

class _AudioSeatFrame extends StatelessWidget {
  const _AudioSeatFrame({
    required this.assetPath,
    required this.child,
    this.frameUrl,
    this.muted = false,
    this.size = 112,
    this.contentSize,
  });

  static const _royal = 'assets/images/audio_room_frame_royal.svg';
  static const _neon = 'assets/images/audio_room_frame_neon.svg';
  static const _luxe = 'assets/images/audio_room_frame_luxe.svg';
  static const _empty = 'assets/images/audio_room_frame_empty.svg';

  final String assetPath;
  final Widget child;
  final String? frameUrl;
  final bool muted;
  final double size;
  final double? contentSize;

  static String assetForSeat(int seatNo, {required bool isHost}) {
    if (isHost) return _royal;
    const frames = [_neon, _luxe, _royal, _empty];
    return frames[seatNo % frames.length];
  }

  @override
  Widget build(BuildContext context) {
    final opacity = muted ? 0.64 : 1.0;
    final innerSize = contentSize ?? size * 0.57;
    final customFrame = frameUrl?.trim() ?? '';
    return Opacity(
      opacity: opacity,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            IgnorePointer(
              child: AvatarFrameMedia(
                source:
                    customFrame.isEmpty || customFrame.toLowerCase() == 'null'
                    ? assetPath
                    : customFrame,
                fallbackSource: assetPath,
                size: size,
              ),
            ),
            Container(
              width: innerSize,
              height: innerSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF2B0D48),
                boxShadow: [
                  BoxShadow(
                    color: (muted ? kColorHint : kColorPrimary).withValues(
                      alpha: 0.20,
                    ),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}

class _GridEmptySeat extends GetView<LiveBroadcastController> {
  const _GridEmptySeat({required this.seatNo, required this.metrics});

  final int seatNo;
  final _SeatLayoutMetrics metrics;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _onEmptySeatTap(context),
      child: _seatCellShell(
        child: SizedBox(
          width: metrics.frameSize + 4,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(height: metrics.topInset),
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  _GlassSeatOrb(
                    size: metrics.frameSize,
                    icon: Icons.mic_rounded,
                  ),
                ],
              ),
              SizedBox(height: metrics.gapAfterFrame),
              _SeatPill(text: 'Seat $seatNo', maxWidth: metrics.frameSize + 4),
            ],
          ),
        ),
      ),
    );
  }

  void _onEmptySeatTap(BuildContext context) {
    final isManager =
        controller.isHost.value || controller.canManageAudioRoomMembers;
    if (isManager) {
      Get.bottomSheet(
        _EmptySeatActionsSheet(seatNo: seatNo),
        backgroundColor: Colors.transparent,
        isScrollControlled: true,
      );
      return;
    }
    // Guest: request / take seat directly.
    unawaited(controller.requestSeatForSeatNo(seatNo));
  }
}

class _EmptySeatActionsSheet extends GetView<LiveBroadcastController> {
  const _EmptySeatActionsSheet({required this.seatNo});

  final int seatNo;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF161622),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            SemiBoldText(
              text: 'Seat $seatNo',
              fontSize: TextStyles.k16FontSize,
              color: kColorWhite,
            ),
            const SizedBox(height: 6),
            AppText(
              text: 'Invite someone or leave this seat open for requests.',
              fontSize: TextStyles.k12FontSize,
              color: kColorWhite.withValues(alpha: 0.65),
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.person_add_alt_1_rounded,
                color: Color(0xFFFF3EA5),
              ),
              title: const SemiBoldText(
                text: 'Invite',
                fontSize: TextStyles.k14FontSize,
                color: kColorWhite,
              ),
              subtitle: AppText(
                text: 'Invite a follower who is not in the room yet',
                fontSize: TextStyles.k10FontSize,
                color: kColorWhite.withValues(alpha: 0.55),
              ),
              onTap: () {
                Get.back<void>();
                Get.bottomSheet(
                  _InviteCandidatesSheet(seatNo: seatNo),
                  backgroundColor: Colors.transparent,
                  isScrollControlled: true,
                );
              },
            ),
            if (controller.isAudioRoom && seatNo > 1)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  controller.isAudioSeatLocked(seatNo)
                      ? Icons.lock_open_rounded
                      : Icons.lock_rounded,
                  color: const Color(0xFFC9A7FF),
                ),
                title: SemiBoldText(
                  text: controller.isAudioSeatLocked(seatNo)
                      ? 'Unlock Seat'
                      : 'Lock Seat',
                  fontSize: TextStyles.k14FontSize,
                  color: kColorWhite,
                ),
                subtitle: AppText(
                  text: controller.isAudioSeatLocked(seatNo)
                      ? 'Open this mic so someone can sit'
                      : 'Stop anyone from taking this mic',
                  fontSize: TextStyles.k10FontSize,
                  color: kColorWhite.withValues(alpha: 0.55),
                ),
                onTap: () {
                  final lock = !controller.isAudioSeatLocked(seatNo);
                  Get.back<void>();
                  unawaited(
                    controller.setAudioSeatLocked(seatNo: seatNo, lock: lock),
                  );
                },
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.groups_rounded,
                color: Color(0xFFFFD56A),
              ),
              title: const SemiBoldText(
                text: 'Seat floor user',
                fontSize: TextStyles.k14FontSize,
                color: kColorWhite,
              ),
              subtitle: AppText(
                text: 'Place someone from the floor list on this seat',
                fontSize: TextStyles.k10FontSize,
                color: kColorWhite.withValues(alpha: 0.55),
              ),
              onTap: () {
                Get.back<void>();
                Get.bottomSheet(
                  _FloorAudienceSeatPickerSheet(seatNo: seatNo),
                  backgroundColor: Colors.transparent,
                  isScrollControlled: true,
                  barrierColor: Colors.black.withValues(alpha: 0.55),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _FloorAudienceBadge extends GetView<LiveBroadcastController> {
  const _FloorAudienceBadge({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final count = controller.floorAudience.length;
      final countLabel = count > 999
          ? '${(count / 1000).toStringAsFixed(1)}K'
          : '$count';

      return Material(
        color: Colors.transparent,
        child: InkWell(
          key: controller.floorAudienceBadgeKey,
          onTap: _openFloorAudienceListSheet,
          borderRadius: BorderRadius.circular(99),
          child: Container(
            height: compact ? 30 : 34,
            padding: const EdgeInsets.symmetric(horizontal: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(99),
              color: Colors.black.withValues(alpha: 0.25),
              border: Border.all(color: kColorWhite.withValues(alpha: 0.18)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.people_alt_rounded,
                  size: compact ? 14 : 15,
                  color: const Color(0xFFFF8AD8),
                ),
                const SizedBox(width: 4),
                SemiBoldText(
                  text: countLabel,
                  fontSize: compact ? 10 : 11,
                  color: kColorWhite,
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

}

void _openFloorAudienceListSheet() {
  Get.bottomSheet(
    const _FloorAudienceListSheet(),
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    barrierColor: Colors.black.withValues(alpha: 0.55),
  );
}

/// Full floor-audience list opened from the AppBar people badge.
class _FloorAudienceListSheet extends GetView<LiveBroadcastController> {
  const _FloorAudienceListSheet();

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(10, 0, 10, bottomInset + 10),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.62,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2B1654), Color(0xFF171339)],
          ),
          border: Border.all(color: kColorWhite.withValues(alpha: 0.14)),
        ),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: kColorWhite.withValues(alpha: 0.28),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Spacing.v16,
            Obx(() {
              final count = controller.floorAudience.length;
              return Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [Color(0xFFFF6AD5), Color(0xFF9B1FE8)],
                      ),
                    ),
                    child: const Icon(
                      Icons.people_alt_rounded,
                      color: kColorWhite,
                      size: 18,
                    ),
                  ),
                  Spacing.h10,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SemiBoldText(
                          text: 'Floor audience',
                          fontSize: TextStyles.k16FontSize,
                          color: kColorWhite,
                        ),
                        AppText(
                          text: count == 0
                              ? 'No one on the floor yet'
                              : '$count ${count == 1 ? 'person' : 'people'} watching',
                          fontSize: TextStyles.k12FontSize,
                          color: kColorWhite.withValues(alpha: 0.65),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }),
            Spacing.v12,
            Flexible(
              child: Obx(() {
                final users = controller.floorAudience;
                if (users.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.person_outline_rounded,
                          size: 36,
                          color: kColorWhite.withValues(alpha: 0.35),
                        ),
                        Spacing.v10,
                        AppText(
                          text:
                              'When someone joins this room, they show up here.',
                          fontSize: TextStyles.k12FontSize,
                          color: kColorWhite.withValues(alpha: 0.65),
                          align: TextAlign.center,
                        ),
                      ],
                    ),
                  );
                }

                return ListView.separated(
                  shrinkWrap: true,
                  itemCount: users.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final user = users[index];
                    final name = user.name.trim().isEmpty
                        ? 'Guest'
                        : user.name.trim();
                    return Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          Get.back();
                          Future.delayed(const Duration(milliseconds: 120), () {
                            openFloorAudienceProfileSheet(user);
                          });
                        },
                        child: Ink(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            color: kColorWhite.withValues(alpha: 0.06),
                            border: Border.all(
                              color: kColorWhite.withValues(alpha: 0.1),
                            ),
                          ),
                          child: Row(
                            children: [
                              FramedUserAvatar(
                                name: name,
                                imageUrl: user.avatarUrl,
                                frameUrl: user.avatarFrameUrl,
                                frameSeed: user.userId,
                                size: 34,
                                fontSize: TextStyles.k12FontSize,
                              ),
                              Spacing.h12,
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SemiBoldText(
                                      text: name,
                                      fontSize: TextStyles.k14FontSize,
                                      color: kColorWhite,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Spacing.v2,
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: RoleBadge(
                                        role: user.role,
                                        userId: user.userId,
                                        compact: true,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: kColorWhite.withValues(alpha: 0.45),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

/// Floor-list user profile — Message / Gift (+ Kick for host/admin).
class FloorAudienceProfileSheet extends GetView<LiveBroadcastController> {
  const FloorAudienceProfileSheet({super.key, required this.user});

  final FloorAudienceUser user;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final canManage = controller.canManageAudioRoomMembers;
    final isSelf = _isSelf();

    return Padding(
      padding: EdgeInsets.fromLTRB(10, 0, 10, bottomInset + 10),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2B1654), Color(0xFF171339)],
          ),
          border: Border.all(color: kColorWhite.withValues(alpha: 0.14)),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFF3EA5).withValues(alpha: 0.22),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: kColorWhite.withValues(alpha: 0.28),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Spacing.v16,
            FramedUserAvatar(
              name: user.name.trim().isEmpty ? 'Guest' : user.name.trim(),
              imageUrl: user.avatarUrl,
              frameUrl: user.avatarFrameUrl,
              frameSeed: user.userId,
              size: 64,
              fontSize: TextStyles.k18FontSize,
            ),
            Spacing.v12,
            SemiBoldText(
              text: user.name.trim().isEmpty ? 'Guest' : user.name.trim(),
              fontSize: TextStyles.k18FontSize,
              color: kColorWhite,
            ),
            Spacing.v6,
            RoleBadge(role: user.role, userId: user.userId),
            Spacing.v6,
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: const Color(0xFFFF3EA5).withValues(alpha: 0.18),
                border: Border.all(
                  color: const Color(0xFFFF3EA5).withValues(alpha: 0.4),
                ),
              ),
              child: const SemiBoldText(
                text: 'Floor audience',
                fontSize: TextStyles.k10FontSize,
                color: Color(0xFFFF8FB8),
              ),
            ),
            if (user.isVip) ...[
              Spacing.v10,
              Wrap(
                spacing: 8,
                children: [
                  if (user.isVip)
                    _floorChip(
                      icon: Icons.workspace_premium_rounded,
                      label: 'VIP',
                    ),
                ],
              ),
            ],
            Spacing.v16,
            if (!isSelf) ...[
              Row(
                children: [
                  Expanded(
                    child: _floorActionButton(
                      icon: Icons.chat_bubble_outline_rounded,
                      label: 'Message',
                      colors: const [Color(0xFFFF8FB8), Color(0xFFFF3EA5)],
                      onTap: () => _openMessage(context),
                    ),
                  ),
                  Spacing.h8,
                  Expanded(
                    child: _floorActionButton(
                      icon: kGiftIcon,
                      label: 'Gift',
                      colors: const [Color(0xFFFFB347), Color(0xFFFF6B35)],
                      onTap: _openGift,
                    ),
                  ),
                ],
              ),
              if (canManage) ...[
                Spacing.v10,
                SizedBox(
                  width: double.infinity,
                  child: _floorActionButton(
                    icon: Icons.event_seat_rounded,
                    label: 'Put on seat',
                    colors: const [Color(0xFF7C9CFF), Color(0xFF5B6CFF)],
                    onTap: _openSeatPicker,
                  ),
                ),
                Spacing.v10,
                if (user.isSvip ||
                    user.isVip ||
                    controller.isKnownSvipUser(user.userId))
                  const _SvipProtectedNote()
                else
                  SizedBox(
                    width: double.infinity,
                    child: _floorActionButton(
                      icon: Icons.person_remove_rounded,
                      label: 'Remove from room',
                      colors: const [Color(0xFFFF6B6B), Color(0xFFD32F2F)],
                      onTap: _kick,
                    ),
                  ),
              ],
            ] else
              AppText(
                text: 'This is you in the floor audience.',
                fontSize: TextStyles.k12FontSize,
                color: kColorWhite.withValues(alpha: 0.7),
              ),
          ],
        ),
      ),
    );
  }

  bool _isSelf() {
    final myId = Get.isRegistered<UserSessionController>()
        ? Get.find<UserSessionController>().userId.trim()
        : '';
    if (myId.isEmpty) return false;
    return myId == user.userId.trim();
  }

  Widget _floorChip({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: kColorWhite.withValues(alpha: 0.08),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: const Color(0xFFFFD56A)),
          const SizedBox(width: 4),
          SemiBoldText(
            text: label,
            fontSize: TextStyles.k10FontSize,
            color: kColorWhite,
          ),
        ],
      ),
    );
  }

  Widget _floorActionButton({
    required IconData icon,
    required String label,
    required List<Color> colors,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Ink(
          height: 48,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: LinearGradient(colors: colors),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: kColorWhite, size: 18),
              const SizedBox(width: 8),
              SemiBoldText(
                text: label,
                fontSize: TextStyles.k14FontSize,
                color: kColorWhite,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openMessage(BuildContext context) {
    Get.back<void>();
    unawaited(
      controller.openChatWithViewer(context, {
        'targetId': user.userId,
        'name': user.name,
        'avatarUrl': user.avatarUrl,
      }),
    );
  }

  void _openGift() {
    final receiverId = user.userId.trim();
    if (receiverId.isEmpty) {
      Get.back<void>();
      return;
    }
    controller.openGiftsSheet(
      receiverId: receiverId,
      receiverName: user.name,
      roomGift: false,
    );
  }

  void _openSeatPicker() {
    Get.back<void>();
    Get.bottomSheet(
      _EmptySeatsForFloorUserSheet(user: user),
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      barrierColor: Colors.black.withValues(alpha: 0.55),
    );
  }

  void _kick() {
    Get.back<void>();
    unawaited(
      controller.kickAudioRoomUser(
        AudioRoomSeatModel(
          seatNo: 0,
          userId: user.userId,
          name: user.name,
          avatarUrl: user.avatarUrl,
          role: 'audience',
          isSvip: user.isSvip,
        ),
      ),
    );
  }
}

/// Host picks an empty seat for a floor-audience user.
class _EmptySeatsForFloorUserSheet extends GetView<LiveBroadcastController> {
  const _EmptySeatsForFloorUserSheet({required this.user});

  final FloorAudienceUser user;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final name = user.name.trim().isEmpty ? 'Guest' : user.name.trim();

    return Padding(
      padding: EdgeInsets.fromLTRB(10, 0, 10, bottomInset + 10),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.55,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2B1654), Color(0xFF171339)],
          ),
          border: Border.all(color: kColorWhite.withValues(alpha: 0.14)),
        ),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: kColorWhite.withValues(alpha: 0.28),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Spacing.v16,
            SemiBoldText(
              text: 'Put $name on a seat',
              fontSize: TextStyles.k16FontSize,
              color: kColorWhite,
            ),
            Spacing.v6,
            AppText(
              text: 'Choose an empty guest seat.',
              fontSize: TextStyles.k12FontSize,
              color: kColorWhite.withValues(alpha: 0.65),
            ),
            Spacing.v12,
            Flexible(
              child: Obx(() {
                final emptySeats = controller.audioRoomSeats
                    .where((s) => s.seatNo > 1 && !s.occupied && !s.isLocked)
                    .toList();
                if (emptySeats.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: AppText(
                      text: 'No empty seats available right now.',
                      fontSize: TextStyles.k12FontSize,
                      color: kColorWhite.withValues(alpha: 0.7),
                      align: TextAlign.center,
                    ),
                  );
                }
                return ListView.separated(
                  shrinkWrap: true,
                  itemCount: emptySeats.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final seat = emptySeats[index];
                    return Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => unawaited(
                          controller.placeFloorUserOnSeat(
                            user: user,
                            seatNo: seat.seatNo,
                          ),
                        ),
                        child: Ink(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            color: kColorWhite.withValues(alpha: 0.06),
                            border: Border.all(
                              color: kColorWhite.withValues(alpha: 0.1),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    colors: [
                                      const Color(
                                        0xFF7C9CFF,
                                      ).withValues(alpha: 0.9),
                                      const Color(0xFF5B6CFF),
                                    ],
                                  ),
                                ),
                                child: SemiBoldText(
                                  text: '${seat.seatNo}',
                                  fontSize: TextStyles.k14FontSize,
                                  color: kColorWhite,
                                ),
                              ),
                              Spacing.h12,
                              Expanded(
                                child: SemiBoldText(
                                  text: 'Seat ${seat.seatNo}',
                                  fontSize: TextStyles.k14FontSize,
                                  color: kColorWhite,
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: kColorWhite,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

/// Host picks a floor-audience user for a specific empty seat.
class _FloorAudienceSeatPickerSheet extends GetView<LiveBroadcastController> {
  const _FloorAudienceSeatPickerSheet({required this.seatNo});

  final int seatNo;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(10, 0, 10, bottomInset + 10),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.55,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2B1654), Color(0xFF171339)],
          ),
          border: Border.all(color: kColorWhite.withValues(alpha: 0.14)),
        ),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: kColorWhite.withValues(alpha: 0.28),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Spacing.v16,
            SemiBoldText(
              text: 'Seat $seatNo — floor audience',
              fontSize: TextStyles.k16FontSize,
              color: kColorWhite,
            ),
            Spacing.v6,
            AppText(
              text: 'Tap a user to place them on this seat.',
              fontSize: TextStyles.k12FontSize,
              color: kColorWhite.withValues(alpha: 0.65),
            ),
            Spacing.v12,
            Flexible(
              child: Obx(() {
                final users = controller.floorAudience;
                if (users.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: AppText(
                      text: 'No floor audience users in this room.',
                      fontSize: TextStyles.k12FontSize,
                      color: kColorWhite.withValues(alpha: 0.7),
                      align: TextAlign.center,
                    ),
                  );
                }
                return ListView.separated(
                  shrinkWrap: true,
                  itemCount: users.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final user = users[index];
                    final name = user.name.trim().isEmpty
                        ? 'Guest'
                        : user.name.trim();
                    return Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => unawaited(
                          controller.placeFloorUserOnSeat(
                            user: user,
                            seatNo: seatNo,
                          ),
                        ),
                        child: Ink(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            color: kColorWhite.withValues(alpha: 0.06),
                            border: Border.all(
                              color: kColorWhite.withValues(alpha: 0.1),
                            ),
                          ),
                          child: Row(
                            children: [
                              FramedUserAvatar(
                                name: name,
                                imageUrl: user.avatarUrl,
                                frameUrl: user.avatarFrameUrl,
                                frameSeed: user.userId,
                                size: 34,
                                fontSize: TextStyles.k12FontSize,
                              ),
                              Spacing.h12,
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SemiBoldText(
                                      text: name,
                                      fontSize: TextStyles.k14FontSize,
                                      color: kColorWhite,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Spacing.v2,
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: RoleBadge(
                                        role: user.role,
                                        userId: user.userId,
                                        compact: true,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.event_seat_rounded,
                                color: Color(0xFFFFD56A),
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

class _InviteCandidatesSheet extends StatefulWidget {
  const _InviteCandidatesSheet({required this.seatNo});

  final int seatNo;

  @override
  State<_InviteCandidatesSheet> createState() => _InviteCandidatesSheetState();
}

class _InviteCandidatesSheetState extends State<_InviteCandidatesSheet> {
  final LiveBroadcastController controller =
      Get.find<LiveBroadcastController>();
  final TextEditingController searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    controller.loadAudioInviteCandidates();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.72,
      ),
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
      decoration: const BoxDecoration(
        color: Color(0xFF1D102F),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: kColorWhite.withValues(alpha: 0.20),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Spacing.v16,
            Row(
              children: [
                const Expanded(
                  child: SemiBoldText(
                    text: 'Invite to mic',
                    fontSize: TextStyles.k16FontSize,
                    color: kColorWhite,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AudioRoomStageOverlay._seatGold.withValues(
                      alpha: 0.16,
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: SemiBoldText(
                    text: 'Seat ${widget.seatNo}',
                    fontSize: TextStyles.k10FontSize,
                    color: AudioRoomStageOverlay._seatGold,
                  ),
                ),
              ],
            ),
            Spacing.v12,
            TextField(
              controller: searchController,
              style: const TextStyle(color: kColorWhite),
              onSubmitted: (value) =>
                  controller.loadAudioInviteCandidates(search: value),
              decoration: InputDecoration(
                hintText: 'Search followers',
                hintStyle: TextStyle(
                  color: kColorWhite.withValues(alpha: 0.48),
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: kColorWhite.withValues(alpha: 0.7),
                ),
                filled: true,
                fillColor: kColorWhite.withValues(alpha: 0.08),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            Spacing.v12,
            Flexible(
              child: Obx(() {
                if (controller.isLoadingInviteCandidates.value) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: AudioRoomStageOverlay._seatGold,
                    ),
                  );
                }
                final users = controller.audioInviteCandidates;
                if (users.isEmpty) {
                  return Center(
                    child: AppText(
                      text: 'No followers available to invite right now.',
                      fontSize: TextStyles.k12FontSize,
                      color: kColorWhite.withValues(alpha: 0.64),
                      align: TextAlign.center,
                    ),
                  );
                }
                return ListView.separated(
                  shrinkWrap: true,
                  itemCount: users.length,
                  separatorBuilder: (_, __) => Divider(
                    height: 1,
                    color: kColorWhite.withValues(alpha: 0.08),
                  ),
                  itemBuilder: (context, index) {
                    final user = users[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: AppUserAvatar(
                        name: user.name,
                        imageUrl: user.avatarUrl,
                        size: 42,
                      ),
                      title: RoleBadgeLine(
                        gap: 6,
                        label: SemiBoldText(
                          text: user.name,
                          fontSize: TextStyles.k12FontSize,
                          color: kColorWhite,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        badge: RoleBadge(
                          role: user.role,
                          userId: user.id,
                          compact: true,
                        ),
                      ),
                      subtitle: AppText(
                        text: user.isOnline ? 'Online follower' : 'Follower',
                        fontSize: TextStyles.k10FontSize,
                        color: kColorWhite.withValues(alpha: 0.58),
                      ),
                      trailing: TextButton(
                        onPressed: () => controller.inviteUserToAudioSeat(
                          seatNo: widget.seatNo,
                          user: user,
                        ),
                        child: const SemiBoldText(
                          text: 'Invite',
                          fontSize: TextStyles.k10FontSize,
                          color: AudioRoomStageOverlay._seatGold,
                        ),
                      ),
                    );
                  },
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

class _LockedSeat extends GetView<LiveBroadcastController> {
  const _LockedSeat({required this.seatNo, required this.metrics});

  final int seatNo;
  final _SeatLayoutMetrics metrics;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _onLockedSeatTap(),
      child: _seatCellShell(
        child: SizedBox(
          width: metrics.frameSize + 4,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(height: metrics.topInset),
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  _GlassSeatOrb(
                    size: metrics.frameSize,
                    icon: Icons.lock_rounded,
                    locked: true,
                  ),
                ],
              ),
              SizedBox(height: metrics.gapAfterFrame),
              _SeatPill(
                text: 'Seat $seatNo',
                maxWidth: metrics.frameSize + 4,
                dim: true,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Host and room admin get Unlock. Everyone else is told the seat is locked.
  void _onLockedSeatTap() {
    final isManager =
        controller.isHost.value || controller.canManageAudioRoomMembers;
    if (!isManager || seatNo <= 1) {
      controller.showSeatLockedToast();
      return;
    }
    Get.bottomSheet(
      _EmptySeatActionsSheet(seatNo: seatNo),
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.onTap,
    required this.compact,
    this.filled = true,
    this.iconColor = kColorWhite,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool compact;
  final bool filled;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: compact ? 40 : 44,
        height: compact ? 40 : 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: iconColor == kColorWhite
              ? kColorWhite.withValues(alpha: filled ? 0.12 : 0.08)
              : iconColor.withValues(alpha: 0.16),
          border: Border.all(
            color: iconColor == kColorWhite
                ? kColorWhite.withValues(alpha: 0.16)
                : iconColor.withValues(alpha: 0.45),
          ),
        ),
        child: Icon(icon, color: iconColor, size: compact ? 18 : 20),
      ),
    );
  }
}

class _MicBubble extends StatelessWidget {
  const _MicBubble({this.muted = false, this.small = false});

  final bool muted;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final size = small ? 22.0 : 30.0;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: muted ? const Color(0xFF2E2238) : null,
        gradient: muted
            ? null
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AudioRoomStageOverlay._micStart,
                  AudioRoomStageOverlay._micEnd,
                ],
              ),
        border: Border.all(color: const Color(0xFF1A0B2E), width: 2),
        boxShadow: muted
            ? null
            : [
                BoxShadow(
                  color: AudioRoomStageOverlay._micStart.withValues(
                    alpha: 0.55,
                  ),
                  blurRadius: 8,
                ),
              ],
      ),
      child: Icon(
        muted ? Icons.mic_off_rounded : Icons.mic_rounded,
        color: muted ? const Color(0xFFFF6B8A) : kColorWhite,
        size: small ? 12 : 16,
      ),
    );
  }
}

/// Green "Speaking" tag laid over the bottom of a talking seat.
class _SpeakingTag extends StatelessWidget {
  const _SpeakingTag();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: const Color(0xE6120A1F),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: AudioRoomStageOverlay._micStart.withValues(alpha: 0.7),
        ),
      ),
      child: const MediumText(
        text: 'Speaking',
        fontSize: 7,
        color: AudioRoomStageOverlay._micStart,
      ),
    );
  }
}

/// Tells [builder] whether the person on this seat is talking right now,
/// from Zego's live sound level. Holds "speaking" briefly so it doesn't
/// flicker between words.
class _SeatSpeaking extends StatefulWidget {
  const _SeatSpeaking({
    required this.userId,
    required this.muted,
    required this.builder,
  });

  final String userId;
  final bool muted;
  final Widget Function(bool speaking) builder;

  @override
  State<_SeatSpeaking> createState() => _SeatSpeakingState();
}

class _SeatSpeakingState extends State<_SeatSpeaking> {
  static const _threshold = 6.0;

  StreamSubscription<double>? _levels;
  Timer? _quiet;
  var _speaking = false;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void didUpdateWidget(_SeatSpeaking oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId) {
      _levels?.cancel();
      _levels = null;
      _speaking = false;
      _listen();
    }
  }

  void _listen() {
    final raw = widget.userId.trim();
    if (raw.isEmpty) return;
    try {
      _levels = ZegoUIKit()
          .getSoundLevelStream(ZegoLiveIdUtils.sanitizeUserId(raw))
          .listen(_onLevel);
    } catch (_) {}
  }

  void _onLevel(double level) {
    if (widget.muted || level < _threshold) return;
    _quiet?.cancel();
    _quiet = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _speaking = false);
    });
    if (!_speaking && mounted) setState(() => _speaking = true);
  }

  @override
  void dispose() {
    _levels?.cancel();
    _quiet?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(_speaking && !widget.muted);
  }
}

/// Bouncing equaliser bars beside a talking seat.
class _SoundBars extends StatefulWidget {
  const _SoundBars({required this.height, required this.color, this.phase = 0});

  final double height;
  final Color color;
  final double phase;

  @override
  State<_SoundBars> createState() => _SoundBarsState();
}

class _SoundBarsState extends State<_SoundBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _wave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        height: widget.height,
        child: AnimatedBuilder(
          animation: _wave,
          builder: (context, _) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: List.generate(4, (i) {
                final t = _wave.value * 2 * math.pi + i * 1.3 + widget.phase;
                final level = (math.sin(t) + 1) / 2;
                return Container(
                  width: 2.4,
                  height: widget.height * (0.25 + 0.75 * level),
                  margin: const EdgeInsets.symmetric(horizontal: 0.8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(2),
                    color: widget.color.withValues(alpha: 0.55 + 0.45 * level),
                  ),
                );
              }),
            );
          },
        ),
      ),
    );
  }
}

class _SeatSessionCoinCount extends GetView<LiveBroadcastController> {
  const _SeatSessionCoinCount({required this.seat});

  final AudioRoomSeatModel seat;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (!controller.shouldShowSeatSessionCoins(seat)) {
        return const SizedBox.shrink();
      }
      return _DiamondCount(value: controller.sessionCoinsForSeat(seat));
    });
  }
}

class _SeatSessionCoinInline extends GetView<LiveBroadcastController> {
  const _SeatSessionCoinInline({required this.seat, required this.compact});

  final AudioRoomSeatModel seat;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (!controller.shouldShowSeatSessionCoins(seat)) {
        return const SizedBox.shrink();
      }
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 4),
          Icon(
            Icons.diamond_rounded,
            size: compact ? 9 : 11,
            color: AudioRoomStageOverlay._seatGold,
          ),
          const SizedBox(width: 2),
          AppText(
            text: '${controller.sessionCoinsForSeat(seat)}',
            fontSize: TextStyles.k10FontSize,
            color: kColorWhite.withValues(alpha: 0.78),
          ),
        ],
      );
    });
  }
}

class _DiamondCount extends StatelessWidget {
  const _DiamondCount({required this.value});

  final int value;

  @override
  Widget build(BuildContext context) {
    final label = value >= 1000
        ? '${(value / 1000).toStringAsFixed(value >= 10000 ? 0 : 1)}K'
        : '$value';
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.diamond_rounded,
            size: 11,
            color: AudioRoomStageOverlay._seatGold,
          ),
          const SizedBox(width: 3),
          MediumText(text: label, fontSize: 9, color: const Color(0xFFFFD86B)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Room chrome: frosted glass panels, neon glows and the audio seat stage.
// ---------------------------------------------------------------------------

/// Frosted glass card with a soft light edge, used by the header, chat input
/// and control dock.
class _GlassPanel extends StatelessWidget {
  const _GlassPanel({
    required this.child,
    this.radius = 22,
    this.padding = EdgeInsets.zero,
    this.tint = const Color(0x4D1A0B2E),
    this.constraints,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final Color tint;
  final BoxConstraints? constraints;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    return Container(
      constraints: constraints,
      decoration: BoxDecoration(
        borderRadius: shape,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.30),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            constraints: constraints,
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: shape,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  kColorWhite.withValues(alpha: 0.16),
                  tint,
                  kColorWhite.withValues(alpha: 0.05),
                ],
                stops: const [0, 0.55, 1],
              ),
              border: Border.all(color: kColorWhite.withValues(alpha: 0.16)),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Large blurred colour orb painted behind the room.
class _GlowBlob extends StatelessWidget {
  const _GlowBlob({
    required this.color,
    required this.size,
    this.opacity = 0.32,
  });

  final Color color;
  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color.withValues(alpha: opacity),
              color.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );
  }
}

/// Glass stage that holds the audio seat grid, with an "On Mic" header.
/// Round seat for an empty or locked mic seat.
class _GlassSeatOrb extends StatelessWidget {
  const _GlassSeatOrb({
    required this.size,
    required this.icon,
    this.locked = false,
  });

  final double size;
  final IconData icon;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final orb = size * 0.86;
    return SizedBox(
      width: size,
      height: size,
      child: Center(
        child: Container(
          width: orb,
          height: orb,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: locked
                  ? [
                      kColorWhite.withValues(alpha: 0.22),
                      kColorWhite.withValues(alpha: 0.06),
                    ]
                  : const [
                      Color(0xFF7FE7FF),
                      AudioRoomStageOverlay._neonViolet,
                      Color(0xFFFF6AD5),
                    ],
            ),
            boxShadow: locked
                ? null
                : [
                    BoxShadow(
                      color: const Color(0xFF5B8CFF).withValues(alpha: 0.45),
                      blurRadius: 14,
                    ),
                  ],
          ),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                // See-through so the room backdrop shows behind open seats.
                colors: locked
                    ? [
                        kColorWhite.withValues(alpha: 0.08),
                        const Color(0xFF0A0612).withValues(alpha: 0.30),
                      ]
                    : [
                        const Color(0xFF2A2F8F).withValues(alpha: 0.55),
                        const Color(0xFF0C0A3A).withValues(alpha: 0.55),
                      ],
              ),
            ),
            child: Icon(
              icon,
              size: orb * (locked ? 0.36 : 0.46),
              color: locked
                  ? const Color(0xFFE8B64C)
                  : kColorWhite.withValues(alpha: 0.88),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Audio room "live stage" chrome: brand bar, room / earnings cards, host
// spotlight, numbered seat pills and soft stage sparkles.
// ---------------------------------------------------------------------------

/// Top bar: back, "Qobo 1 Live · Audio Live Room", audience and end room.
class _AudioTopBar extends GetView<LiveBroadcastController> {
  const _AudioTopBar({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _CircleButton(
          icon: Icons.arrow_back_ios_new_rounded,
          onTap: controller.leaveRoom,
          compact: compact,
          filled: false,
        ),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ShaderMask(
                      shaderCallback: (rect) => const LinearGradient(
                        colors: [Color(0xFFFFFFFF), Color(0xFFFFE08A)],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ).createShader(rect),
                      child: Text(
                        'Qobo 1 Live',
                        style:
                            TextStyles.kBoldPoppins(
                              colors: kColorWhite,
                              fontSize: compact ? 20 : 23,
                            ).copyWith(
                              height: 1.1,
                              shadows: [
                                Shadow(
                                  color: AudioRoomStageOverlay._neonPink
                                      .withValues(alpha: 0.8),
                                  blurRadius: 14,
                                ),
                              ],
                            ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.graphic_eq_rounded,
                      size: compact ? 18 : 20,
                      color: const Color(0xFFFF8AD8),
                    ),
                  ],
                ),
              ),
              MediumText(
                text: '— Audio Live Room —',
                fontSize: compact ? 10 : 11,
                color: kColorWhite.withValues(alpha: 0.85),
              ),
            ],
          ),
        ),
        _FloorAudienceBadge(compact: compact),
        Obx(() {
          if (!controller.isHost.value) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(left: 6),
            child: _CircleButton(
              icon: Icons.power_settings_new_rounded,
              onTap: controller.confirmEndRoom,
              compact: compact,
              iconColor: const Color(0xFFFF3B5C),
            ),
          );
        }),
      ],
    );
  }
}

/// Room card + online pill | host spotlight | earnings + balance cards.
class _AudioHeroRow extends GetView<LiveBroadcastController> {
  const _AudioHeroRow({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final spotlight = compact ? 104.0 : 116.0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Obx(() {
                final title = controller.streamTitle.value.isNotEmpty
                    ? controller.streamTitle.value
                    : 'Audio Room';
                final roomId = controller.roomId.value.trim();
                return _HeroCard(
                  child: Row(
                    children: [
                      Icon(
                        Icons.mic_external_on_rounded,
                        size: compact ? 16 : 18,
                        color: kColorWhite,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SemiBoldText(
                              text: title,
                              fontSize: compact ? 11 : 12,
                              color: kColorWhite,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            AppText(
                              text: 'ID: ${roomId.isEmpty ? '--' : roomId}',
                              fontSize: compact ? 9 : 10,
                              color: kColorWhite.withValues(alpha: 0.75),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 8),
              Obx(() {
                final seats = controller.audioRoomSeats;
                final onMic = seats.where((seat) => seat.occupied).length;
                return Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _HeroChip(
                      leading: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AudioRoomStageOverlay._micStart,
                        ),
                      ),
                      text: 'Online · ${controller.floorAudience.length}',
                    ),
                    _HeroChip(
                      leading: const Icon(
                        Icons.mic_rounded,
                        size: 11,
                        color: Color(0xFFFFD86B),
                      ),
                      text: 'On mic $onMic/${seats.length}',
                    ),
                  ],
                );
              }),
            ],
          ),
        ),
        SizedBox(
          width: spotlight + 8,
          child: _HostSpotlight(size: spotlight, compact: compact),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _HeroCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          size: 16,
                          color: Color(0xFFFFD54F),
                        ),
                        const SizedBox(width: 4),
                        SemiBoldText(
                          text: 'Earnings',
                          fontSize: compact ? 10 : 11,
                          color: kColorWhite,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Obx(
                      () => SessionEarningsBadge(
                        key: controller.sessionEarningsBadgeKey,
                        tracker: controller.sessionEarnings,
                        compact: true,
                        maxWidth: 92,
                        iconColor: const Color(0xFFFFA10A),
                        onTap: controller.isHost.value
                            ? controller.openSessionEarningsDialog
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Obx(() {
                final coins = controller.diamondsBalance.value;
                final label = coins >= 1000
                    ? '${(coins / 1000).toStringAsFixed(coins >= 10000 ? 0 : 1)}K'
                    : coins.toStringAsFixed(0);
                return _HeroChip(
                  leading: Container(
                    width: 16,
                    height: 16,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [Color(0xFFFFE08A), Color(0xFFFFA10A)],
                      ),
                    ),
                    child: const Icon(
                      Icons.diamond_rounded,
                      size: 10,
                      color: Color(0xFF7A3E00),
                    ),
                  ),
                  text: label,
                  bold: true,
                );
              }),
            ],
          ),
        ),
      ],
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF3B1E8C).withValues(alpha: 0.70),
            const Color(0xFF16093A).withValues(alpha: 0.70),
          ],
        ),
        border: Border.all(
          color: AudioRoomStageOverlay._neonViolet.withValues(alpha: 0.75),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: AudioRoomStageOverlay._neonViolet.withValues(alpha: 0.35),
            blurRadius: 12,
          ),
        ],
      ),
      child: child,
    );
  }
}

class _HeroChip extends StatelessWidget {
  const _HeroChip({
    required this.leading,
    required this.text,
    this.bold = false,
  });

  final Widget leading;
  final String text;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(99),
        color: const Color(0xFF12082E).withValues(alpha: 0.65),
        border: Border.all(color: kColorWhite.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          leading,
          const SizedBox(width: 5),
          SemiBoldText(
            text: text,
            fontSize: bold ? 12 : 10,
            color: kColorWhite,
          ),
        ],
      ),
    );
  }
}

/// Big host seat at the top of the stage, with the gold "Host" plaque.
class _HostSpotlight extends GetView<LiveBroadcastController> {
  const _HostSpotlight({required this.size, required this.compact});

  final double size;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final seat =
          _spotlightHostSeat(controller) ?? _resolveHostSeat(controller);
      final name = seat?.name ?? controller.hostName.value;
      final avatarSize = size * (64 / 112);
      final userId = seat?.userId ?? '';
      final away = controller.hostAway.value;
      final muted = away || (seat?.isMuted ?? false);

      Widget frame(bool speaking) {
        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            // Stage light behind the host.
            IgnorePointer(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: size * 1.15,
                height: size * 1.15,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(
                        0xFFFFD86B,
                      ).withValues(alpha: speaking ? 0.55 : 0.32),
                      const Color(0xFFFFD86B).withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
            if (speaking)
              Positioned(
                left: -2,
                child: _SoundBars(
                  height: size * 0.3,
                  color: AudioRoomStageOverlay._seatGold,
                ),
              ),
            if (speaking)
              Positioned(
                right: -2,
                child: _SoundBars(
                  height: size * 0.3,
                  color: AudioRoomStageOverlay._seatGold,
                  phase: 1.7,
                ),
              ),
            _PremiumAvatarFrame(
              name: name,
              imageUrl: seat?.avatarUrl ?? controller.hostAvatarUrl.value,
              frameUrl:
                  seat?.avatarFrameUrl ?? controller.hostAvatarFrameUrl.value,
              muted: muted,
              isHost: true,
              seatNo: seat?.seatNo ?? 1,
              frameSize: size,
              avatarSize: avatarSize,
            ),
            if (seat != null && seat.occupied)
              Positioned(
                right: size * 0.08,
                bottom: size * 0.16,
                child: _MicBubble(muted: muted, small: compact),
              ),
            if (userId.isNotEmpty)
              Obx(() {
                final emoji = controller.seatEmojiFor(userId);
                if (emoji == null) return const SizedBox.shrink();
                return _SeatEmojiReaction(emoji: emoji, size: size * 0.9);
              }),
            Positioned(
              bottom: -4,
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 12 : 16,
                  vertical: compact ? 3 : 4,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(99),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFFFE27A), Color(0xFFFFB300)],
                  ),
                  border: Border.all(
                    color: const Color(0xFFFFF4C2),
                    width: 1.4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFFB300).withValues(alpha: 0.6),
                      blurRadius: 12,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      away ? Icons.mic_off_rounded : Icons.mic_rounded,
                      size: compact ? 13 : 15,
                      color: const Color(0xFF3A1600),
                    ),
                    const SizedBox(width: 3),
                    Text(
                      away
                          ? 'Host away'
                          : speaking
                          ? 'Speaking'
                          : 'Host',
                      style: TextStyles.kBoldPoppins(
                        colors: const Color(0xFF3A1600),
                        fontSize: compact ? 12 : 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      }

      final content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: size,
            height: size + 4,
            child: userId.isEmpty
                ? frame(false)
                : _SeatSpeaking(userId: userId, muted: muted, builder: frame),
          ),
          const SizedBox(height: 6),
          SemiBoldText(
            text: name.isEmpty ? 'Host' : name,
            fontSize: compact ? 11 : 12,
            color: kColorWhite,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            align: TextAlign.center,
          ),
          if (seat != null && seat.occupied) _SeatSessionCoinCount(seat: seat),
        ],
      );

      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _openHostProfile(controller),
        child: userId.isEmpty
            ? content
            : KeyedSubtree(
                key: controller.seatCoinFlyKeyFor(userId),
                child: content,
              ),
      );
    });
  }
}

/// Numbered gradient name plate under a seat ("1. Nimmi", "Seat 3").
class _SeatPill extends StatelessWidget {
  const _SeatPill({
    required this.text,
    required this.maxWidth,
    this.colors,
    this.dim = false,
  });

  final String text;
  final double maxWidth;
  final List<Color>? colors;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final filled = colors != null;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          gradient: filled ? LinearGradient(colors: colors!) : null,
          color: filled
              ? null
              : const Color(0xFF120A3A).withValues(alpha: 0.75),
          border: Border.all(
            color: filled
                ? kColorWhite.withValues(alpha: 0.55)
                : (dim
                      ? kColorWhite.withValues(alpha: 0.18)
                      : const Color(0xFF7C8CFF).withValues(alpha: 0.65)),
          ),
          boxShadow: filled
              ? [
                  BoxShadow(
                    color: colors!.first.withValues(alpha: 0.45),
                    blurRadius: 8,
                  ),
                ]
              : null,
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyles.kSemiBoldPoppins(
            colors: kColorWhite.withValues(alpha: dim ? 0.55 : 1),
            fontSize: TextStyles.k10FontSize,
          ),
        ),
      ),
    );
  }
}

/// Faint music notes and sparkles scattered over the stage background.
class _StageSparkle extends StatelessWidget {
  const _StageSparkle();

  static const _marks = <(double, double, IconData, double, Color)>[
    (0.06, 0.20, Icons.music_note_rounded, 22, Color(0xFFFFD54F)),
    (0.90, 0.13, Icons.music_note_rounded, 24, Color(0xFFFFD54F)),
    (0.22, 0.24, Icons.music_note_rounded, 18, Color(0xFF7FE7FF)),
    (0.78, 0.25, Icons.music_note_rounded, 18, Color(0xFF7FE7FF)),
    (0.03, 0.42, Icons.auto_awesome, 14, Color(0xFFFFFFFF)),
    (0.95, 0.38, Icons.auto_awesome, 16, Color(0xFFFFFFFF)),
    (0.96, 0.60, Icons.music_note_rounded, 16, Color(0xFFFFD54F)),
    (0.02, 0.66, Icons.auto_awesome, 12, Color(0xFFFFFFFF)),
    (0.15, 0.08, Icons.auto_awesome, 12, Color(0xFFFFFFFF)),
    (0.84, 0.05, Icons.auto_awesome, 12, Color(0xFFFFFFFF)),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        return Stack(
          children: [
            // Spotlight beams fanning down from the top centre.
            Positioned(
              left: c.maxWidth * 0.5 - c.maxWidth * 0.7,
              top: -c.maxWidth * 0.2,
              width: c.maxWidth * 1.4,
              height: c.maxWidth * 1.0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.6),
                    radius: 0.62,
                    colors: [
                      const Color(0xFF9D7BFF).withValues(alpha: 0.40),
                      const Color(0xFF9D7BFF).withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
            for (final m in _marks)
              Positioned(
                left: c.maxWidth * m.$1,
                top: c.maxHeight * m.$2,
                child: Icon(
                  m.$3,
                  size: m.$4,
                  color: m.$5.withValues(alpha: 0.55),
                  shadows: [
                    Shadow(color: m.$5.withValues(alpha: 0.8), blurRadius: 10),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
