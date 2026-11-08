import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/constants/color_constants.dart';
import 'package:qobo_one_live/services/games/sud_game_catalog.dart';
import 'package:qobo_one_live/utils/app_widgets/app_spaces.dart';
import 'package:qobo_one_live/utils/app_widgets/dock_svga_icon.dart';
import 'package:qobo_one_live/utils/text_utils/app_text.dart';

import 'sud_game_page.dart';

/// Room game picker. Each game is its animation. The room stays open underneath.
class SudGamePickerSheet extends StatelessWidget {
  const SudGamePickerSheet({
    super.key,
    required this.userId,
    required this.roomId,
  });

  final String userId;
  final String roomId;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottom),
      decoration: const BoxDecoration(
        color: Color(0xFF161622),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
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
          Spacing.v16,
          const SemiBoldText(
            text: 'Games',
            fontSize: 18,
            color: kColorWhite,
          ),
          Spacing.v6,
          AppText(
            text: 'Everyone in this room can join the same game.',
            fontSize: 12,
            color: kColorWhite.withValues(alpha: 0.62),
          ),
          Spacing.v16,
          Row(
            children: [
              for (var i = 0; i < sudGames.length; i++) ...[
                if (i > 0) Spacing.h12,
                Expanded(child: _gameCard(sudGames[i])),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _gameCard(SudGame game) {
    return GestureDetector(
      onTap: () {
        Get.back();
        Get.to(
          () => SudGamePage(userId: userId, roomId: roomId, game: game),
        );
      },
      child: Container(
        height: 188,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF3A2A62), Color(0xFF1B2438)],
          ),
          border: Border.all(color: const Color(0x88C4B5FD)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x557B5CFF),
              blurRadius: 16,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.2),
                  radius: 0.9,
                  colors: [Color(0x55FF6AD5), Color(0x000E0B16)],
                ),
              ),
            ),
            Center(
              child: DockSvgaIcon(
                asset: game.svgaAsset,
                size: 168,
                fallback: Icons.sports_esports_rounded,
                fallbackColor: const Color(0xFFFFD84D),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
