import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/controllers/pk_v1_controller.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/models/v1/pk_v1_models.dart';
import 'package:qobo_one_live/utils/app_widgets/app_coin_icon.dart';

import '../controllers/live_broadcast_controller.dart';
import 'in_room_pk_stage_overlay.dart';
import 'pk_arena_effects.dart';
import 'pk_audience_sheet.dart';

/// PK stage for live streaming. Edge to edge, so the cameras fill the screen.
class LiveRoomPkStageSlot extends StatelessWidget {
  const LiveRoomPkStageSlot({
    super.key,
    this.minHeight = 240,
    this.maxHeightCap = 480,
  });

  final double minHeight;
  final double maxHeightCap;

  @override
  Widget build(BuildContext context) {
    final live = Get.find<LiveBroadcastController>();
    return Obx(() {
      if (!live.isInRoomPkActive || !Get.isRegistered<PkV1Controller>()) {
        return const SizedBox.shrink();
      }
      final canFollow = !live.isHost.value && !live.isFollowingHost.value;

      return LayoutBuilder(
        // The keyboard leaves less room than the stage needs. Cut the stage off
        // at the bottom instead of squeezing it, so the chat box stays visible.
        builder: (context, constraints) => ClipRect(
          clipBehavior: constraints.maxHeight < minHeight
              ? Clip.hardEdge
              : Clip.none,
          child: OverflowBox(
            alignment: Alignment.topCenter,
            minHeight: 0,
            maxHeight: math.max(constraints.maxHeight, minHeight),
            child: InRoomPkStageOverlay(
              controller: Get.find<PkV1Controller>(),
              compact: MediaQuery.sizeOf(context).width < 390,
              maxHeight: constraints.maxHeight.clamp(minHeight, maxHeightCap),
              actions: PkStageActions(
                onGift: live.isHost.value
                    ? null
                    : (side) => live.openGiftsSheet(pkGiftSide: side),
                onMoreFans: () =>
                    PkAudienceSheet.open(Get.find<PkV1Controller>()),
                onClose: live.isHost.value ? null : live.leaveRoom,
                onFollow: canFollow ? live.toggleFollowHost : null,
                onEarnings: live.openSessionEarningsDialog,
              ),
            ),
          ),
        ),
      );
    });
  }
}

/// "Gift Share" and "PK Time" cards beside the chat during a PK.
class LiveRoomPkSidePanel extends StatelessWidget {
  const LiveRoomPkSidePanel({super.key, required this.controller, this.onGift});

  final PkV1Controller controller;
  final VoidCallback? onGift;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final hasScore = controller.scoreA.value + controller.scoreB.value > 0;
      final share = controller.sideAProgress;
      final percentA = (share * 100).round();
      final ended =
          controller.stage.value == PkArenaStage.finished &&
          controller.remainingSeconds.value <= 0;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          GestureDetector(
            onTap: onGift,
            child: _card(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _title(
                    const CustomPaint(
                      size: Size(17, 17),
                      painter: PkGiftBoxPainter(glow: false),
                    ),
                    'Gift Share',
                  ),
                  const SizedBox(height: 7),
                  SizedBox(
                    height: 36,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: TweenAnimationBuilder<double>(
                            tween: Tween<double>(end: share.clamp(0.2, 0.8)),
                            duration: const Duration(milliseconds: 600),
                            curve: Curves.easeOutCubic,
                            builder: (context, split, _) => Row(
                              children: [
                                Expanded(
                                  flex: (split * 1000).round(),
                                  child: _half(
                                    controller.coinsOf(PkBattleSide.a),
                                    hasScore ? percentA : 0,
                                    true,
                                  ),
                                ),
                                Expanded(
                                  flex: 1000 - (split * 1000).round(),
                                  child: _half(
                                    controller.coinsOf(PkBattleSide.b),
                                    hasScore ? 100 - percentA : 0,
                                    false,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 7),
          _card(
            width: 92,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _title(
                  const Icon(
                    Icons.schedule_rounded,
                    size: 14,
                    color: Colors.white,
                  ),
                  'PK Time',
                ),
                Text(
                  ended ? 'END' : controller.formattedTime,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                    height: 1.3,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    });
  }

  Widget _card({required Widget child, double? width}) => Container(
    width: width,
    padding: const EdgeInsets.all(7),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(14),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xE63A1490), Color(0xE61C0A4E)],
      ),
      border: Border.all(color: const Color(0xB3A06BFF), width: 1.2),
    ),
    child: child,
  );

  Widget _title(Widget icon, String text) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      icon,
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          text,
          maxLines: 1,
          textScaler: TextScaler.noScaling,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 11.5,
            height: 1.3,
          ),
        ),
      ),
    ],
  );

  /// Coins gifted to one team, with its share below.
  Widget _half(int coins, int percent, bool isA) => Container(
    height: 36,
    padding: const EdgeInsets.symmetric(horizontal: 3),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: isA
            ? const [PkArenaColors.blueDeep, PkArenaColors.blue]
            : const [PkArenaColors.red, PkArenaColors.redDeep],
      ),
    ),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppCoinIcon(size: 11),
              const SizedBox(width: 2),
              Text(
                pkCompactNumber(coins),
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  height: 1.2,
                ),
              ),
            ],
          ),
          Text(
            '$percent%',
            textScaler: TextScaler.noScaling,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 10,
              height: 1.2,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Blue-versus-red arena shown behind the PK split stage.
class LiveRoomPkBattleBackdrop extends StatelessWidget {
  const LiveRoomPkBattleBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return const RepaintBoundary(
      child: CustomPaint(
        painter: PkArenaBackdropPainter(),
        size: Size.infinite,
      ),
    );
  }
}
