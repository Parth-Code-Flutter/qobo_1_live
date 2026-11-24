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
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.82,
      ),
      child: Container(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottom),
        decoration: const BoxDecoration(
          color: Color(0xFF161622),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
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
              LayoutBuilder(
                builder: (context, constraints) {
                  const gap = 14.0;
                  const columns = 3;
                  final tileWidth =
                      (constraints.maxWidth - gap * (columns - 1)) / columns;
                  return Wrap(
                    spacing: gap,
                    runSpacing: 14,
                    children: [
                      for (final game in sudGames)
                        SizedBox(
                          width: tileWidth,
                          child: _gameCard(game),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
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
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: _gameCover(game),
          ),
          const SizedBox(height: 8),
          SemiBoldText(
            text: game.name,
            fontSize: 12,
            color: kColorWhite,
            align: TextAlign.center,
            maxLines: 2,
          ),
        ],
      ),
    );
  }

  Widget _gameCover(SudGame game) {
    if (game.hasAnimation) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final side = constraints.biggest.shortestSide * 0.84;
          return Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x557B5CFF),
                    blurRadius: 12,
                    offset: Offset(0, 5),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: DockSvgaIcon(
                  asset: game.svgaAsset,
                  size: side,
                  fallback: Icons.sports_esports_rounded,
                  fallbackColor: const Color(0xFFFFD84D),
                ),
              ),
            ),
          );
        },
      );
    }
    return _LiveGameMark(mark: game.mark, colors: _coverColors(game.id));
  }

  List<Color> _coverColors(String id) {
    switch (id) {
      case '1900379203401408513':
        return const [Color(0xFF1B6CFF), Color(0xFF14C8E8)];
      case '1900380052055908354':
        return const [Color(0xFFFF4F98), Color(0xFFFFB020)];
      case '1900379352064319489':
        return const [Color(0xFF7B5CFF), Color(0xFFFF2E83)];
      default:
        return const [Color(0xFF3A2A62), Color(0xFF1B2438)];
    }
  }
}

class _LiveGameMark extends StatefulWidget {
  const _LiveGameMark({required this.mark, required this.colors});

  final String mark;
  final List<Color> colors;

  @override
  State<_LiveGameMark> createState() => _LiveGameMarkState();
}

class _LiveGameMarkState extends State<_LiveGameMark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion;

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: widget.colors,
        ),
      ),
      child: AnimatedBuilder(
        animation: _motion,
        builder: (context, child) {
          final t = Curves.easeInOut.transform(_motion.value);
          return Transform.translate(
            offset: Offset(0, -5 * t),
            child: Transform.scale(scale: 0.92 + (0.12 * t), child: child),
          );
        },
        child: Center(
          child: Text(widget.mark, style: const TextStyle(fontSize: 42)),
        ),
      ),
    );
  }
}
