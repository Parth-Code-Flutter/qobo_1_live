import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/controllers/pk_v1_controller.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/models/v1/pk_v1_models.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/widgets/pk_v1_battle_widgets.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/widgets/pk_victory_effects.dart';
import 'package:qobo_one_live/utils/app_widgets/app_coin_icon.dart';
import 'package:qobo_one_live/utils/app_widgets/app_user_avatar.dart';

import 'gift_icon_widget.dart';
import 'pk_arena_effects.dart';
import 'pk_audience_sheet.dart';

/// Room actions the PK stage can trigger. Null hides that control, for rooms
/// whose own header already has it.
class PkStageActions {
  const PkStageActions({
    this.onGift,
    this.onMoreFans,
    this.onClose,
    this.onFollow,
    this.onEarnings,
  });

  final void Function(PkBattleSide? side)? onGift;
  final VoidCallback? onMoreFans;
  final VoidCallback? onClose;
  final VoidCallback? onFollow;

  /// Opens earnings and withdraw. Hosts only, from their own pill.
  final VoidCallback? onEarnings;
}

/// In-room PK Battle stage (host + audience).
///
/// Host pills · score bar with the PK emblem and clock · two edge-to-edge
/// cameras (Team A blue, Team B red) · gift rows around the gift box · audience
/// strip. Chat and the dock stay in the parent.
class InRoomPkStageOverlay extends StatefulWidget {
  const InRoomPkStageOverlay({
    super.key,
    required this.controller,
    this.compact = false,
    this.maxHeight,
    this.showEndButton = true,
    this.actions = const PkStageActions(),
  });

  final PkV1Controller controller;
  final bool compact;
  final double? maxHeight;
  final bool showEndButton;
  final PkStageActions actions;

  @override
  State<InRoomPkStageOverlay> createState() => _InRoomPkStageOverlayState();
}

class _InRoomPkStageOverlayState extends State<InRoomPkStageOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..repeat();

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final compact = widget.compact;
    final actions = widget.actions;
    // Always bound height so the host panes can shrink to fit.
    final height =
        widget.maxHeight ??
        (MediaQuery.sizeOf(context).height * 0.64).clamp(340.0, 600.0);
    // Short stages (voice rooms) keep the room for the hosts.
    final showGiftRows = height >= 400;

    return Obx(() {
      final session = controller.session.value;
      final sideA = session?.sideA ?? PkSideInfo.empty;
      final sideB = session?.sideB ?? PkSideInfo.empty;
      final finished = controller.stage.value == PkArenaStage.finished;
      final isPreview = (session?.pkId ?? '').startsWith('ui_preview_');
      final lead = finished
          ? 0
          : controller.scoreA.value - controller.scoreB.value;
      final gift = controller.lastGift.value;
      final note = controller.connectionNote.value;
      final countdown = controller.stage.value == PkArenaStage.starting
          ? controller.countdownRemainingSec.value
          : 0;
      // The winner shows before 00:00, so the rush starts before that moment.
      final secondsToReveal =
          controller.remainingSeconds.value - controller.winnerRevealLeadSec;
      final finalRush =
          controller.stage.value == PkArenaStage.battling &&
          secondsToReveal > 0 &&
          secondsToReveal <= 10;
      final isHost = controller.isSelfHost;
      final winner = finished ? controller.result.value?.shownWinner : null;
      final onGift = isHost || finished ? null : actions.onGift;

      Widget pane(PkSideInfo side, {required bool isA}) => Expanded(
        child: _HostPane(
          side: side,
          accent: isA ? PkArenaColors.sideA : PkArenaColors.sideB,
          isSelf: isA == controller.isSelfSideA,
          mockCoverAsset: isPreview
              ? 'assets/images/${isA ? 'temp4' : 'temp2'}.png'
              : null,
        ),
      );

      return SizedBox(
        height: height,
        width: double.infinity,
        child: Column(
          children: [
            _TopRow(
              sideA: sideA,
              sideB: sideB,
              coinsA: controller.coinsOf(PkBattleSide.a),
              coinsB: controller.coinsOf(PkBattleSide.b),
              keyA: controller.hostACoinFlyKey,
              keyB: controller.hostBCoinFlyKey,
              compact: compact,
              onEnd: widget.showEndButton && !finished && isHost
                  ? controller.confirmEndEmbeddedBattle
                  : null,
              onClosePk: finished ? controller.clearEmbeddedBattle : null,
              onFollow: isHost ? null : actions.onFollow,
              onClose: isHost ? null : actions.onClose,
              onEarningsA: isHost && controller.isSelfSideA
                  ? actions.onEarnings
                  : null,
              onEarningsB: isHost && !controller.isSelfSideA
                  ? actions.onEarnings
                  : null,
            ),
            const SizedBox(height: 6),
            _PowerBar(
              scoreA: controller.scoreA.value,
              scoreB: controller.scoreB.value,
              progressA: controller.sideAProgress,
              motion: _motion,
              compact: compact,
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final h = box.maxHeight;
                  final w = box.maxWidth;
                  final emblem = h >= 210 ? math.min(w * 0.4, h * 0.44) : 0.0;
                  final vs = (h * 0.2).clamp(34.0, 62.0);
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          pane(sideA, isA: true),
                          const SizedBox(width: 1),
                          pane(sideB, isA: false),
                        ],
                      ),
                      // Under the clock and emblem, so it never crosses them.
                      if (winner == PkBattleSide.a || winner == PkBattleSide.b)
                        Positioned(
                          left: winner == PkBattleSide.a ? 0 : w / 2,
                          width: w / 2,
                          top: 0,
                          bottom: 0,
                          child: IgnorePointer(
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: PkWinnerFramePainter(turn: _motion),
                              ),
                            ),
                          ),
                        ),
                      // Only the winner wears a crown once the battle is over.
                      if (h >= 240 && !finished) ...[
                        _neonCrown(left: 8, color: PkArenaColors.blueIce),
                        _neonCrown(right: 8, color: const Color(0xFFFF5C7F)),
                      ],
                      // Emblem and clock hang from the score bar.
                      Positioned(
                        top: compact ? -36 : -40,
                        left: 0,
                        right: 0,
                        child: IgnorePointer(
                          child: Column(
                            children: [
                              _PkEmblem(width: compact ? 74 : 84),
                              _ClockTab(
                                text:
                                    finished &&
                                        controller.remainingSeconds.value <= 0
                                    ? 'END'
                                    : finalRush
                                    ? 'Winner in $secondsToReveal'
                                    : controller.formattedTime,
                                finalRush: finalRush,
                                motion: _motion,
                              ),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        top: emblem > 0 ? h * 0.27 : h * 0.4,
                        child: IgnorePointer(
                          child: Center(
                            child: _VsMark(
                              motion: _motion,
                              size: vs,
                              countdown: countdown,
                            ),
                          ),
                        ),
                      ),
                      if (emblem > 0)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: showGiftRows ? -4 : 4,
                          child: IgnorePointer(
                            child: Center(
                              child: _PkEmblem(width: emblem, ribbon: true),
                            ),
                          ),
                        ),
                      Positioned(
                        left: 6,
                        right: 6,
                        bottom: 6,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: _TeamLabel(
                                isA: true,
                                crowned: !finished,
                                tag: switch (winner) {
                                  PkBattleSide.a => 'WINNER',
                                  PkBattleSide.tie => 'DRAW',
                                  _ => null,
                                },
                                lead: lead,
                                onTap: onGift == null
                                    ? null
                                    : () => onGift(PkBattleSide.a),
                              ),
                            ),
                            SizedBox(width: emblem > 0 ? emblem * 0.86 : 40),
                            Expanded(
                              child: _TeamLabel(
                                isA: false,
                                crowned: !finished,
                                tag: switch (winner) {
                                  PkBattleSide.b => 'WINNER',
                                  PkBattleSide.tie => 'DRAW',
                                  _ => null,
                                },
                                lead: -lead,
                                onTap: onGift == null
                                    ? null
                                    : () => onGift(PkBattleSide.b),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (winner == PkBattleSide.a || winner == PkBattleSide.b)
                        Positioned(
                          left: winner == PkBattleSide.a ? 0 : w / 2,
                          width: w / 2,
                          top: 0,
                          child: IgnorePointer(
                            child: _WinnerCrown(
                              key: ValueKey(winner),
                              height: math.min(
                                (h * 0.2).clamp(40.0, 78.0),
                                w * 0.19,
                              ),
                            ),
                          ),
                        ),
                      if (note.isNotEmpty)
                        Positioned(
                          left: 0,
                          right: 0,
                          top: h * 0.2,
                          child: Center(child: _NotePill(text: note)),
                        ),
                      // Without gift rows the newest gift shows on the camera.
                      if (gift != null && !showGiftRows)
                        Positioned(
                          left: 6,
                          right: 6,
                          bottom: 56,
                          child: Align(
                            alignment: gift.targetSide == PkBattleSide.b
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: SizedBox(
                              width: w * 0.46,
                              child: _GiftRow.gift(
                                key: ObjectKey(gift),
                                gift: gift,
                                isA: gift.targetSide != PkBattleSide.b,
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            if (showGiftRows)
              _GiftZone(
                giftsA: controller.recentGiftsA.toList(),
                giftsB: controller.recentGiftsB.toList(),
                fansA: controller.sideATopContributors.toList(),
                fansB: controller.sideBTopContributors.toList(),
                motion: _motion,
                onGift: onGift == null ? null : () => onGift(null),
              ),
            SizedBox(height: showGiftRows ? 6 : 4),
            _AudienceStrip(
              people: pkAudienceOf(controller),
              onMore: actions.onMoreFans,
            ),
          ],
        ),
      );
    });
  }

  Widget _neonCrown({double? left, double? right, required Color color}) {
    return Positioned(
      left: left,
      right: right,
      top: 10,
      child: IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(
            size: const Size(54, 40),
            painter: PkNeonCrownPainter(color: color, motion: _motion),
          ),
        ),
      ),
    );
  }
}

const _textShadow = [Shadow(color: Color(0xB3000000), blurRadius: 4)];
const _panel = Color(0xCC160A36);

// ---------------------------------------------------------------------------
// Host pills
// ---------------------------------------------------------------------------

class _TopRow extends StatelessWidget {
  const _TopRow({
    required this.sideA,
    required this.sideB,
    required this.coinsA,
    required this.coinsB,
    required this.keyA,
    required this.keyB,
    required this.compact,
    this.onEnd,
    this.onClosePk,
    this.onFollow,
    this.onClose,
    this.onEarningsA,
    this.onEarningsB,
  });

  final PkSideInfo sideA;
  final PkSideInfo sideB;
  final int coinsA;
  final int coinsB;
  final GlobalKey keyA;
  final GlobalKey keyB;
  final bool compact;
  final VoidCallback? onEnd;

  /// Leaves the finished battle and shows the normal room again.
  final VoidCallback? onClosePk;
  final VoidCallback? onFollow;
  final VoidCallback? onClose;
  final VoidCallback? onEarningsA;
  final VoidCallback? onEarningsB;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: SizedBox(
        height: compact ? 42 : 46,
        child: Row(
          children: [
            Expanded(
              child: _HostPill(
                side: sideA,
                coins: coinsA,
                coinFlyKey: keyA,
                accent: PkArenaColors.sideA,
                onTap: onEarningsA,
              ),
            ),
            const SizedBox(width: 5),
            if (onClosePk != null)
              _PinkButton(label: 'Close PK', onTap: onClosePk!)
            else if (onEnd != null)
              _PinkButton(label: 'End PK', onTap: onEnd!)
            else if (onFollow != null)
              _PinkButton(label: '+ Follow', onTap: onFollow!),
            const SizedBox(width: 5),
            Expanded(
              child: _HostPill(
                side: sideB,
                coins: coinsB,
                coinFlyKey: keyB,
                accent: PkArenaColors.sideB,
                onTap: onEarningsB,
              ),
            ),
            if (onClose != null)
              IconButton(
                onPressed: onClose,
                tooltip: 'Leave room',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                icon: const Icon(
                  Icons.close_rounded,
                  color: Colors.white,
                  size: 26,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HostPill extends StatelessWidget {
  const _HostPill({
    required this.side,
    required this.coins,
    required this.coinFlyKey,
    required this.accent,
    this.onTap,
  });

  final PkSideInfo side;
  final int coins;
  final GlobalKey coinFlyKey;
  final Color accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final name = side.displayName.trim().isEmpty
        ? 'Host'
        : side.displayName.trim();
    final pill = Container(
      padding: const EdgeInsets.fromLTRB(3, 3, 8, 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(99),
        color: _panel,
        border: Border.all(color: accent.withValues(alpha: 0.75)),
      ),
      child: Row(
        children: [
          Container(
            key: coinFlyKey,
            padding: const EdgeInsets.all(1.8),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: [PkArenaColors.gold, accent]),
            ),
            child: AppUserAvatar(
              name: name,
              imageUrl: side.avatarUrl,
              frameUrl: side.frameUrl.isEmpty ? null : side.frameUrl,
              size: 32,
              showFrame: side.frameUrl.isNotEmpty,
            ),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Same size on both sides, so a long name is cut, not shrunk.
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 11.5,
                    height: 1.3,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const AppCoinIcon(size: 11),
                      const SizedBox(width: 2),
                      _stat(pkCompactNumber(coins)),
                      if (side.followerCount > 0) ...[
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.favorite_rounded,
                          size: 11,
                          color: Color(0xFFFF6AC1),
                        ),
                        const SizedBox(width: 2),
                        _stat(pkCompactNumber(side.followerCount)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return pill;
    return Semantics(
      button: true,
      label: 'Earnings and withdraw',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: pill,
      ),
    );
  }

  Widget _stat(String text) => Text(
    text,
    style: const TextStyle(
      color: Colors.white,
      fontWeight: FontWeight.w600,
      fontSize: 10.5,
      height: 1.3,
    ),
  );
}

class _PinkButton extends StatelessWidget {
  const _PinkButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFFF4FB0), Color(0xFFE5167A)],
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            child: Text(
              label,
              textScaler: TextScaler.noScaling,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 12,
                height: 1.3,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Score bar, emblem, clock
// ---------------------------------------------------------------------------

class _PowerBar extends StatelessWidget {
  const _PowerBar({
    required this.scoreA,
    required this.scoreB,
    required this.progressA,
    required this.motion,
    required this.compact,
  });

  final int scoreA;
  final int scoreB;
  final double progressA;
  final Animation<double> motion;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: compact ? 28 : 32,
      width: double.infinity,
      child: TweenAnimationBuilder<double>(
        // Both scores stay readable however one-sided the battle gets.
        tween: Tween<double>(end: progressA.clamp(0.22, 0.78)),
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeOutBack,
        builder: (context, split, child) => RepaintBoundary(
          child: CustomPaint(
            painter: PkPowerBarPainter(
              split: split.clamp(0.18, 0.82),
              motion: motion,
            ),
            child: child,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [_score(scoreA), _score(scoreB)],
          ),
        ),
      ),
    );
  }

  Widget _score(int score) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: score.toDouble()),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) => Text(
        value < 1000000 ? '${value.round()}' : pkCompactNumber(value.round()),
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: compact ? 17 : 19,
          height: 1,
          shadows: _textShadow,
        ),
      ),
    );
  }
}

class _ClockTab extends StatelessWidget {
  const _ClockTab({
    required this.text,
    required this.finalRush,
    required this.motion,
  });

  final String text;
  final bool finalRush;
  final Animation<double> motion;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: motion,
      builder: (context, child) => Transform.scale(
        scale: finalRush ? 1 + 0.08 * math.sin(motion.value * math.pi * 16) : 1,
        child: child,
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 3, 14, 4),
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(4),
            bottom: Radius.circular(14),
          ),
          color: finalRush ? PkArenaColors.red : const Color(0xE6100829),
          border: Border.all(color: Colors.white24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              finalRush ? Icons.emoji_events_rounded : Icons.schedule_rounded,
              color: finalRush ? PkArenaColors.gold : Colors.white,
              size: 15,
            ),
            const SizedBox(width: 5),
            Text(
              text,
              textScaler: TextScaler.noScaling,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 15,
                height: 1.2,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Crowned, winged gold "PK", with the "Battle" ribbon when [ribbon] is set.
class _PkEmblem extends StatelessWidget {
  const _PkEmblem({required this.width, this.ribbon = false});

  final double width;
  final bool ribbon;

  /// Holds the wings open.
  static const _open = AlwaysStoppedAnimation<double>(2.1);

  @override
  Widget build(BuildContext context) {
    final w = width;
    return RepaintBoundary(
      child: SizedBox(
        width: w,
        height: w * (ribbon ? 0.76 : 0.5),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Positioned(
              top: w * 0.02,
              child: CustomPaint(
                size: Size(w * 1.12, w * 0.56),
                painter: PkVictoryWingsPainter(
                  clock: _open,
                  tint: PkArenaColors.goldDeep,
                ),
              ),
            ),
            CustomPaint(
              size: Size(w * 0.34, w * 0.23),
              painter: const PkCrownPainter(),
            ),
            Positioned(
              top: w * 0.17,
              child: _GoldText('PK', size: w * 0.33),
            ),
            if (ribbon)
              Positioned(
                bottom: 0,
                child: CustomPaint(
                  size: Size(w * 0.94, w * 0.3),
                  painter: const PkRibbonPainter(),
                  child: SizedBox(
                    width: w * 0.94,
                    height: w * 0.27,
                    child: Center(
                      child: Text(
                        'Battle',
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontStyle: FontStyle.italic,
                          fontSize: w * 0.165,
                          height: 1,
                          shadows: _textShadow,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Gold lettering with a dark rim, readable over any camera picture.
class _GoldText extends StatelessWidget {
  const _GoldText(this.text, {required this.size});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w900,
      fontStyle: FontStyle.italic,
      height: 1,
      letterSpacing: -size * 0.02,
    );
    return Stack(
      children: [
        Text(
          text,
          textScaler: TextScaler.noScaling,
          style: style.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeJoin = StrokeJoin.round
              ..strokeWidth = size * 0.12
              ..color = const Color(0xFF6B2600),
          ),
        ),
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFFBE0), PkArenaColors.gold, Color(0xFFFF8A00)],
            stops: [0.12, 0.5, 0.9],
          ).createShader(bounds),
          child: Text(text, textScaler: TextScaler.noScaling, style: style),
        ),
      ],
    );
  }
}

/// VS between the cameras. Shows the start countdown before the battle.
class _VsMark extends StatelessWidget {
  const _VsMark({
    required this.motion,
    required this.size,
    required this.countdown,
  });

  final Animation<double> motion;
  final double size;
  final int countdown;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: motion,
      builder: (context, child) => Transform.scale(
        scale: 1 + 0.05 * math.sin(motion.value * math.pi * 6),
        child: child,
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [Color(0x99FFB347), Color(0x00FFB347)],
          ),
        ),
        child: Padding(
          padding: EdgeInsets.all(size * 0.22),
          child: _GoldText(countdown > 0 ? '$countdown' : 'VS', size: size),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Host cameras
// ---------------------------------------------------------------------------

class _HostPane extends StatelessWidget {
  const _HostPane({
    required this.side,
    required this.accent,
    required this.isSelf,
    this.mockCoverAsset,
  });

  final PkSideInfo side;
  final Color accent;
  final bool isSelf;
  final String? mockCoverAsset;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (mockCoverAsset != null)
            Image.asset(mockCoverAsset!, fit: BoxFit.cover)
          else
            PkHostLiveVideoFill(
              userId: side.hostId,
              name: side.displayName.isEmpty
                  ? (isSelf ? 'You' : 'Host')
                  : side.displayName,
              imageUrl: side.avatarUrl,
              preferLocalUser: isSelf,
            ),
          // Team colour at the edges; the face stays clear.
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    accent.withValues(alpha: 0.32),
                    accent.withValues(alpha: 0),
                    accent.withValues(alpha: 0),
                    Color.lerp(
                      accent,
                      Colors.black,
                      0.35,
                    )!.withValues(alpha: 0.75),
                  ],
                  stops: const [0, 0.22, 0.6, 1],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Team A" / "Team B" with how far ahead or behind that side is.
class _TeamLabel extends StatelessWidget {
  const _TeamLabel({
    required this.isA,
    required this.lead,
    this.crowned = true,
    this.tag,
    this.onTap,
  });

  final bool isA;
  final bool crowned;

  /// "WINNER" or "DRAW" once the battle is over.
  final String? tag;

  /// Points ahead of the other side. Negative when behind, 0 on a tie.
  final int lead;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = isA
        ? const [PkArenaColors.blueDeep, PkArenaColors.blue]
        : const [PkArenaColors.red, PkArenaColors.redDeep];
    const crown = CustomPaint(size: Size(26, 20), painter: PkCrownPainter());
    return Semantics(
      button: onTap != null,
      label: onTap == null ? null : 'Send a gift to Team ${isA ? 'A' : 'B'}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: isA ? Alignment.bottomLeft : Alignment.bottomRight,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (tag != null) ...[_WinnerTag(tag!), const SizedBox(height: 5)],
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(99),
                  gradient: LinearGradient(colors: colors),
                  border: Border.all(
                    color: lead > 0 ? PkArenaColors.gold : Colors.white70,
                    width: lead > 0 ? 1.8 : 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isA && crowned) ...[crown, const SizedBox(width: 5)],
                    Text(
                      isA ? 'Team A' : 'Team B',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontStyle: FontStyle.italic,
                        fontSize: 16,
                        height: 1.2,
                        shadows: _textShadow,
                      ),
                    ),
                    if (!isA && crowned) ...[const SizedBox(width: 5), crown],
                  ],
                ),
              ),
              if (lead != 0) ...[
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(99),
                    color: const Color(0xB3000000),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        lead > 0
                            ? 'Leading +${pkCompactNumber(lead)}'
                            : '${pkCompactNumber(lead)} behind',
                        style: TextStyle(
                          color: lead > 0
                              ? const Color(0xFFFFE27A)
                              : Colors.white,
                          fontWeight: FontWeight.w700,
                          fontStyle: FontStyle.italic,
                          fontSize: 12,
                          height: 1.2,
                        ),
                      ),
                      if (lead > 0)
                        const Icon(
                          Icons.local_fire_department_rounded,
                          size: 15,
                          color: Color(0xFFFF8A1E),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Springs in when the winner is shown.
class _PopIn extends StatelessWidget {
  const _PopIn({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween<double>(begin: 0, end: 1),
    duration: const Duration(milliseconds: 900),
    curve: Curves.elasticOut,
    builder: (context, t, child) => Transform.scale(scale: t, child: child),
    child: child,
  );
}

/// Crowns the winning camera: the crown on open wings with light behind it.
class _WinnerCrown extends StatefulWidget {
  const _WinnerCrown({super.key, required this.height});

  final double height;

  @override
  State<_WinnerCrown> createState() => _WinnerCrownState();
}

class _WinnerCrownState extends State<_WinnerCrown>
    with SingleTickerProviderStateMixin {
  // Counts seconds; the winner is up for half a minute at most. The wings open
  // at 0.9, once the crown has landed.
  late final AnimationController _clock = AnimationController(
    vsync: this,
    lowerBound: 0.4,
    upperBound: 60.4,
    duration: const Duration(seconds: 60),
  )..forward();

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.height;
    final crown = Size(h * 1.42, h);
    return Center(
      child: SizedBox(
        width: h * 2.2,
        height: h * 1.5,
        child: _PopIn(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _clock,
              builder: (context, child) => Transform.translate(
                offset: Offset(0, h * 0.04 * math.sin(_clock.value * 2.6)),
                child: child,
              ),
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  CustomPaint(
                    size: Size.square(h * 1.9),
                    painter: PkCrownAuraPainter(clock: _clock),
                  ),
                  Positioned(
                    top: h * 0.3,
                    child: CustomPaint(
                      size: Size(h * 2.3, h * 1.05),
                      painter: PkVictoryWingsPainter(
                        clock: _clock,
                        tint: PkArenaColors.goldDeep,
                      ),
                    ),
                  ),
                  CustomPaint(
                    size: crown,
                    painter: PkRoyalCrownPainter(clock: _clock),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "WINNER" above the team name, clear of the host's face. "DRAW" on a tie.
class _WinnerTag extends StatelessWidget {
  const _WinnerTag(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return _PopIn(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          gradient: const LinearGradient(
            colors: [Color(0xFFFFF0B8), PkArenaColors.gold],
          ),
          border: Border.all(color: Colors.white, width: 1.2),
        ),
        child: Text(
          text,
          maxLines: 1,
          textScaler: TextScaler.noScaling,
          style: const TextStyle(
            color: Color(0xFF5A2300),
            fontWeight: FontWeight.w900,
            fontSize: 16,
            height: 1.2,
            letterSpacing: 0.8,
          ),
        ),
      ),
    );
  }
}

class _NotePill extends StatelessWidget {
  const _NotePill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(99),
        color: const Color(0xD9000000),
      ),
      child: Text(
        text,
        style: const TextStyle(color: Colors.white, fontSize: 11),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Gift rows around the gift box
// ---------------------------------------------------------------------------

class _GiftZone extends StatelessWidget {
  const _GiftZone({
    required this.giftsA,
    required this.giftsB,
    required this.fansA,
    required this.fansB,
    required this.motion,
    this.onGift,
  });

  final List<PkGiftEvent> giftsA;
  final List<PkGiftEvent> giftsB;
  final List<PkAudienceMember> fansA;
  final List<PkAudienceMember> fansB;
  final Animation<double> motion;
  final VoidCallback? onGift;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
      child: SizedBox(
        height: 74,
        child: Row(
          children: [
            Expanded(child: _rows(giftsA, fansA, isA: true)),
            Semantics(
              button: onGift != null,
              label: 'Send a gift',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onGift,
                child: SizedBox(
                  width: 84,
                  height: 74,
                  child: AnimatedBuilder(
                    animation: motion,
                    builder: (context, child) => Transform.scale(
                      scale: 1 + 0.05 * math.sin(motion.value * math.pi * 4),
                      child: child,
                    ),
                    child: const RepaintBoundary(
                      child: CustomPaint(painter: PkGiftBoxPainter()),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(child: _rows(giftsB, fansB, isA: false)),
          ],
        ),
      ),
    );
  }

  /// Newest gifts first; top fans fill the rows no gift has used yet.
  Widget _rows(
    List<PkGiftEvent> gifts,
    List<PkAudienceMember> fans, {
    required bool isA,
  }) {
    final senders = {for (final g in gifts) g.senderId};
    final rows = <Widget>[
      for (final g in gifts.take(2))
        _GiftRow.gift(key: ObjectKey(g), gift: g, isA: isA),
      for (final f in fans.where((f) => !senders.contains(f.userId)))
        _GiftRow.fan(key: ValueKey('fan-${f.userId}'), fan: f, isA: isA),
    ].take(2).toList();
    if (rows.isEmpty) {
      return Center(
        child: Text(
          onGift == null ? 'No gifts yet' : 'Be the first\nto send a gift',
          textAlign: TextAlign.center,
          maxLines: 2,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11.5,
            height: 1.35,
            shadows: _textShadow,
          ),
        ),
      );
    }
    return Column(
      children: [
        for (final (i, row) in rows.indexed) ...[
          if (i > 0) const SizedBox(height: 6),
          row,
        ],
      ],
    );
  }
}

class _GiftRow extends StatelessWidget {
  _GiftRow.gift({super.key, required PkGiftEvent gift, required this.isA})
    : name = gift.senderName.isEmpty ? 'Viewer' : gift.senderName,
      avatarUrl = gift.senderAvatar,
      detail = gift.giftName.isEmpty ? 'Gift' : gift.giftName,
      icon = gift.iconUrl.isEmpty ? '🎁' : gift.iconUrl,
      coins = gift.pkPoints,
      trailing = 'x${math.max(1, gift.quantity)}';

  _GiftRow.fan({super.key, required PkAudienceMember fan, required this.isA})
    : name = fan.displayName,
      avatarUrl = fan.avatarUrl,
      detail = 'Top fan',
      icon = null,
      coins = 0,
      trailing = fan.points > 0 ? pkCompactNumber(fan.points) : '';

  final bool isA;
  final String name;
  final String avatarUrl;
  final String detail;
  final String? icon;

  /// Coins this gift is worth, 0 to leave it out.
  final int coins;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    final accent = isA ? PkArenaColors.sideA : PkArenaColors.sideB;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Transform.translate(
        offset: Offset((isA ? -60 : 60) * (1 - t), 0),
        child: Opacity(opacity: t.clamp(0, 1), child: child),
      ),
      child: Container(
        height: 34,
        padding: const EdgeInsets.fromLTRB(3, 0, 8, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          gradient: LinearGradient(
            colors: [
              Color.lerp(accent, Colors.black, 0.62)!,
              accent.withValues(alpha: 0.7),
            ],
          ),
        ),
        child: Row(
          children: [
            AppUserAvatar(
              name: name,
              imageUrl: avatarUrl,
              size: 27,
              showFrame: false,
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _line(name, FontWeight.w700),
                  if (coins <= 0)
                    _line(detail, FontWeight.w400)
                  else
                    LayoutBuilder(
                      builder: (context, box) {
                        final worth = Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const AppCoinIcon(size: 9),
                            const SizedBox(width: 1),
                            _line(pkCompactNumber(coins), FontWeight.w700),
                          ],
                        );
                        // Narrow phones keep the coins and drop the name.
                        if (box.maxWidth < 48) {
                          return FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: worth,
                          );
                        }
                        return Row(
                          children: [
                            Flexible(child: _line(detail, FontWeight.w400)),
                            const SizedBox(width: 3),
                            worth,
                          ],
                        );
                      },
                    ),
                ],
              ),
            ),
            if (icon != null) ...[
              const SizedBox(width: 3),
              GiftIconWidget(icon: icon!, size: 28, emojiSize: 21),
            ],
            if (trailing.isNotEmpty) ...[
              const SizedBox(width: 3),
              Text(
                trailing,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  color: Color(0xFFFFE27A),
                  fontWeight: FontWeight.w800,
                  fontStyle: FontStyle.italic,
                  fontSize: 14,
                  height: 1,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static Widget _line(String text, FontWeight weight) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    textScaler: TextScaler.noScaling,
    style: TextStyle(
      color: Colors.white,
      fontWeight: weight,
      fontSize: 10,
      height: 1.25,
    ),
  );
}

// ---------------------------------------------------------------------------
// Audience strip
// ---------------------------------------------------------------------------

/// Each team's audience on its own side: Team A left, Team B right.
class _AudienceStrip extends StatelessWidget {
  const _AudienceStrip({required this.people, this.onMore});

  /// Gifters first, biggest first; each team's first gifter wears a crown.
  final List<PkPerson> people;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    List<PkAudienceMember> team(PkBattleSide side) => [
      for (final p in people)
        if (p.side == side) p.member,
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: SizedBox(
        height: 46,
        child: Row(
          children: [
            Expanded(
              child: _TeamAudience(
                members: team(PkBattleSide.a),
                isA: true,
                onTap: onMore,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _TeamAudience(
                members: team(PkBattleSide.b),
                isA: false,
                onTap: onMore,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One team's viewers, from the outer screen edge inwards.
class _TeamAudience extends StatelessWidget {
  const _TeamAudience({required this.members, required this.isA, this.onTap});

  final List<PkAudienceMember> members;
  final bool isA;
  final VoidCallback? onTap;

  static const _slot = 34.0;

  @override
  Widget build(BuildContext context) {
    final accent = isA ? PkArenaColors.sideA : PkArenaColors.sideB;
    final direction = isA ? TextDirection.ltr : TextDirection.rtl;
    return Semantics(
      button: onTap != null,
      label: 'Team ${isA ? 'A' : 'B'} audience, ${members.length}',
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              begin: isA ? Alignment.centerLeft : Alignment.centerRight,
              end: isA ? Alignment.centerRight : Alignment.centerLeft,
              colors: [accent.withValues(alpha: 0.45), const Color(0x99120830)],
            ),
            border: Border.all(color: accent.withValues(alpha: 0.7)),
          ),
          child: Row(
            textDirection: direction,
            children: [
              _count(),
              const SizedBox(width: 5),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    // The last place becomes "+N" only when someone would be
                    // left out.
                    final places = (box.maxWidth / _slot).floor();
                    final fits = members.length <= places;
                    final shown = fits
                        ? members.length
                        : (places - 1).clamp(0, members.length);
                    if (members.isEmpty) {
                      return Text(
                        'No viewers yet',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: isA ? TextAlign.left : TextAlign.right,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      );
                    }
                    return Row(
                      textDirection: direction,
                      children: [
                        for (final (i, m) in members.take(shown).indexed)
                          _face(m, accent, crowned: i == 0 && m.points > 0),
                        if (!fits) _more(members.length - shown),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _count() => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      const Icon(Icons.visibility_rounded, size: 14, color: Colors.white),
      Text(
        pkCompactNumber(members.length),
        textScaler: TextScaler.noScaling,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: 12,
          height: 1.25,
        ),
      ),
    ],
  );

  Widget _face(PkAudienceMember m, Color accent, {required bool crowned}) {
    return SizedBox(
      width: _slot,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(1.6),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: [PkArenaColors.gold, accent]),
            ),
            child: AppUserAvatar(
              name: m.displayName,
              imageUrl: m.avatarUrl,
              size: 28,
              showFrame: false,
            ),
          ),
          if (crowned)
            const Positioned(
              top: -9,
              child: CustomPaint(size: Size(19, 14), painter: PkCrownPainter()),
            ),
        ],
      ),
    );
  }

  Widget _more(int hidden) => SizedBox(
    width: _slot,
    child: Center(
      child: Container(
        width: 31,
        height: 31,
        padding: const EdgeInsets.all(3),
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Color(0xFF7A2BF5),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '+${pkCompactNumber(hidden)}',
            textScaler: TextScaler.noScaling,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ),
      ),
    ),
  );
}

String pkCompactNumber(int value) {
  final n = value.abs();
  if (n >= 1000000) {
    final v = n / 1000000;
    final s = v >= 10 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
    return '${s.replaceAll(RegExp(r'\.0$'), '')}M';
  }
  if (n >= 1000) {
    final v = n / 1000;
    final s = v >= 10 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
    return '${s.replaceAll(RegExp(r'\.0$'), '')}K';
  }
  return '$n';
}
