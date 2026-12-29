import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/controllers/pk_v1_controller.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/models/v1/pk_v1_models.dart';
import 'package:qobo_one_live/constants/color_constants.dart';
import 'package:qobo_one_live/repo/economy/economy_api_utils.dart';
import 'package:qobo_one_live/utils/app_dialogs/common_app_dialog.dart';
import 'package:qobo_one_live/utils/app_widgets/app_button.dart';
import 'package:qobo_one_live/utils/app_widgets/app_spaces.dart';
import 'package:qobo_one_live/utils/text_utils/app_text.dart';
import 'package:qobo_one_live/utils/text_utils/text_styles.dart';
import 'package:qobo_one_live/utils/ui_utils/gift_media_utils.dart';

import '../controllers/live_broadcast_controller.dart';
import 'gift_icon_widget.dart';
import 'pk_arena_effects.dart';

class GiftsBottomSheet extends StatefulWidget {
  const GiftsBottomSheet({super.key});

  static int _openForPk = 0;

  /// One at a time in a PK battle, so a double tap does not stack two.
  static bool get isOpenForPk => _openForPk > 0;

  @override
  State<GiftsBottomSheet> createState() => _GiftsBottomSheetState();
}

class _GiftsBottomSheetState extends State<GiftsBottomSheet> {
  int _selectedTabIndex = 0;
  int _selectedGiftIndex = -1;
  bool _forPk = false;
  bool _sendingPk = false;
  Worker? _pkLockWorker;

  @override
  void initState() {
    super.initState();
    final controller = Get.find<LiveBroadcastController>();
    controller.loadGiftCatalog();
    controller.loadWalletBalance();
    _forPk = controller.pkGiftSide.value != null;
    if (!_forPk) return;
    GiftsBottomSheet._openForPk++;
    // The winner is about to show: do not leave this sheet over it.
    _pkLockWorker = ever(Get.find<PkV1Controller>().interactionsLocked, (
      locked,
    ) {
      if (locked && mounted) _close();
    });
  }

  /// Closes this sheet only. Get.back would close an open toast instead.
  void _close() {
    final route = ModalRoute.of(context);
    if (route != null && route.isActive) {
      Navigator.of(context).removeRoute(route);
    }
  }

  @override
  void dispose() {
    if (_forPk) GiftsBottomSheet._openForPk--;
    _pkLockWorker?.dispose();
    if (Get.isRegistered<LiveBroadcastController>()) {
      Get.find<LiveBroadcastController>().cancelPendingLuckyGifts();
    }
    super.dispose();
  }

  bool _isLuckyTab(LiveBroadcastController controller) {
    final tabs = _tabs(controller);
    if (tabs.isEmpty) return false;
    final index = _selectedTabIndex.clamp(0, tabs.length - 1);
    return GiftMediaUtils.isLuckyCategory(tabs[index]);
  }

  List<String> _tabs(LiveBroadcastController controller) {
    final categories = controller.giftCategories;
    return categories.isEmpty ? const ['Gifts'] : categories;
  }

  List<Map<String, String>> _visibleGifts(LiveBroadcastController controller) {
    final tabs = _tabs(controller);
    if (tabs.isEmpty) return const [];
    final tab = tabs[_selectedTabIndex.clamp(0, tabs.length - 1)];
    return controller.giftsForCategory(tab);
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<LiveBroadcastController>();

    return Container(
      height: MediaQuery.of(context).size.height * (_forPk ? 0.56 : 0.48),
      decoration: const BoxDecoration(
        color: Color(0xFF161622),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: Column(
        children: [
          Spacing.v12,
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Spacing.v16,
          if (_forPk) ...[
            Obx(() => _buildPkTeams(controller)),
            Spacing.v8,
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AppText(
                text: controller.giftSheetDescription,
                fontSize: TextStyles.k10FontSize,
                color: kColorHint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ] else
            Obx(() => _buildGiftScope(controller)),
          Spacing.v10,
          Obx(() => _buildTabBar(controller)),
          Spacing.v12,
          Expanded(
            child: Obx(() {
              if (controller.isLoadingGifts.value) {
                return const Center(
                  child: CircularProgressIndicator(color: Colors.pinkAccent),
                );
              }
              return _buildGiftsGrid(controller);
            }),
          ),
          Obx(() => _buildBottomBar(controller)),
        ],
      ),
    );
  }

  Widget _buildPkTeams(LiveBroadcastController controller) {
    final battle = Get.find<PkV1Controller>().session.value;
    final picked = controller.pkGiftSide.value;
    Widget team(PkBattleSide side) {
      final isB = side == PkBattleSide.b;
      final color = isB ? PkArenaColors.sideB : PkArenaColors.sideA;
      final name = (isB ? battle?.sideB : battle?.sideA)?.displayName ?? '';
      final selected = picked == side;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: GestureDetector(
            onTap: () => controller.selectPkGiftSide(side),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: color.withValues(alpha: selected ? 0.75 : 0.16),
                border: Border.all(
                  color: selected ? kColorWhite : color.withValues(alpha: 0.6),
                  width: selected ? 1.6 : 1,
                ),
              ),
              child: SemiBoldText(
                text:
                    'Team ${isB ? 'B' : 'A'} · ${name.isEmpty ? 'Host' : name}',
                fontSize: TextStyles.k12FontSize,
                color: kColorWhite,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          team(PkBattleSide.a),
          Spacing.h10,
          team(PkBattleSide.b),
        ],
      ),
    );
  }

  Widget _buildGiftScope(LiveBroadcastController controller) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Icon(
            controller.isRoomGiftMode.value
                ? Icons.groups_rounded
                : Icons.person_rounded,
            color: Colors.pinkAccent,
            size: 18,
          ),
          Spacing.h8,
          Expanded(
            child: AppText(
              text: controller.giftSheetDescription,
              fontSize: TextStyles.k12FontSize,
              color: kColorWhite,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar(LiveBroadcastController controller) {
    final tabs = _tabs(controller);
    if (_selectedTabIndex >= tabs.length) {
      _selectedTabIndex = 0;
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: List.generate(tabs.length, (index) {
          final isSelected = _selectedTabIndex == index;
          return GestureDetector(
            onTap: () {
              // Lucky uses the same preview sheet in audio, video, and live.
              if (GiftMediaUtils.isLuckyCategory(tabs[index])) {
                final side = _forPk ? controller.pkGiftSide.value : null;
                final to = controller.selectedGiftReceiverId.value;
                _close();
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!controller.isClosed) {
                    controller.openLuckyPreviewSheet(
                      pkSide: side,
                      receiver: to,
                    );
                  }
                });
                return;
              }
              setState(() {
                _selectedTabIndex = index;
                _selectedGiftIndex = -1;
              });
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? Colors.pinkAccent.withValues(alpha: 0.15)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected ? Colors.pinkAccent : Colors.transparent,
                ),
              ),
              child: SemiBoldText(
                text: tabs[index],
                fontSize: TextStyles.k14FontSize,
                color: isSelected ? kColorWhite : kColorHint,
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildGiftsGrid(LiveBroadcastController controller) {
    final gifts = _visibleGifts(controller);
    if (gifts.isEmpty) {
      return Center(
        child: AppText(
          text: controller.giftCatalog.isEmpty
              ? 'No gifts available right now.'
              : 'No gifts in this category.',
          fontSize: TextStyles.k14FontSize,
          color: kColorHint,
          align: TextAlign.center,
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.72,
      ),
      itemCount: gifts.length,
      itemBuilder: (context, index) {
        final gift = gifts[index];
        final isSelected = _selectedGiftIndex == index;
        final price = gift['price'] ?? '0';

        final lucky = _isLuckyTab(controller);
        return GestureDetector(
          onTap: () {
            setState(() => _selectedGiftIndex = index);
            if (!lucky) return;
            unawaited(controller.sendGift(gift, keepSheetOpen: true));
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            decoration: BoxDecoration(
              color: isSelected
                  ? Colors.pinkAccent.withValues(alpha: 0.1)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected ? Colors.pinkAccent : Colors.transparent,
                width: 1.5,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GiftIconWidget(icon: gift['icon']),
                const SizedBox(height: 4),
                AppText(
                  text: gift['name'] ?? 'Gift',
                  fontSize: TextStyles.k10FontSize,
                  color: kColorWhite,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  align: TextAlign.center,
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.diamond_outlined,
                      color: Colors.orange,
                      size: 10,
                    ),
                    Spacing.h2,
                    Flexible(
                      child: AppText(
                        text: price,
                        fontSize: 10,
                        color: kColorHint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomBar(LiveBroadcastController controller) {
    final gifts = _visibleGifts(controller);
    final canSend =
        _selectedGiftIndex >= 0 && _selectedGiftIndex < gifts.length;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      decoration: const BoxDecoration(
        color: Color(0xFF1E1E2D),
        border: Border(top: BorderSide(color: Colors.white12)),
      ),
      child: Row(
        children: [
          const Icon(Icons.diamond_outlined, color: Colors.orange, size: 16),
          Spacing.h6,
          SemiBoldText(
            text: formatLedgerAmount(controller.diamondsBalance.value),
            fontSize: TextStyles.k14FontSize,
            color: kColorWhite,
          ),
          const Icon(Icons.chevron_right_rounded, color: kColorHint, size: 16),
          const Spacer(),
          if (_isLuckyTab(controller))
            Flexible(
              child: AppText(
                text: 'Tap to send to ${controller.giftTargetLabel}',
                fontSize: TextStyles.k12FontSize,
                color: Colors.amber,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                align: TextAlign.right,
              ),
            )
          else
            SizedBox(
              width: 100,
              height: 38,
              child: appButton(
              onPressed: () async {
                if (!canSend) return;
                final gift = gifts[_selectedGiftIndex];
                final combo = await CommonAppDialog.giftCombo(
                  giftName: gift['name'] ?? 'Gift',
                  giftPrice: gift['price'],
                  giftIcon: GiftIconWidget(
                    icon: gift['icon'],
                    size: 48,
                    emojiSize: 34,
                  ),
                );
                if (!mounted || combo == null) return;
                if (_forPk) {
                  if (_sendingPk) return;
                  setState(() => _sendingPk = true);
                  final sent = await controller.sendPkGift(
                    gift,
                    comboCount: combo,
                  );
                  if (!mounted) return;
                  setState(() => _sendingPk = false);
                  if (sent) _close();
                  return;
                }
                await controller.sendGift(
                  gifts[_selectedGiftIndex],
                  comboCount: combo,
                );
              },
              buttonText: _sendingPk ? 'Sending…' : 'Send',
              buttonColor: canSend && !_sendingPk ? Colors.pinkAccent : kColorHint,
              borderRadius: 20,
            ),
          ),
        ],
      ),
    );
  }
}
