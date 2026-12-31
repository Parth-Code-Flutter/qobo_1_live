import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:qobo_one_live/constants/app_light_theme.dart';
import 'package:qobo_one_live/constants/color_constants.dart';
import 'package:qobo_one_live/constants/icon_constants.dart';
import 'package:qobo_one_live/repo/economy/economy_api_utils.dart';
import 'package:qobo_one_live/utils/app_widgets/app_coin_icon.dart';
import 'package:qobo_one_live/utils/app_widgets/app_spaces.dart';
import 'package:qobo_one_live/utils/app_widgets/common_app_bar_widget.dart';
import 'package:qobo_one_live/utils/text_utils/app_text.dart';
import 'package:qobo_one_live/utils/text_utils/text_styles.dart';

import '../controllers/transaction_history_controller.dart';

class TransactionHistoryView extends GetView<TransactionHistoryController> {
  const TransactionHistoryView({super.key});

  static const _credit = Color(0xFF1FA971);
  static const _debit = Color(0xFFFF4F6D);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppLightUi.bg,
      appBar: CommonAppBarWidget(
        title: controller.screenTitle,
        useMaterialAppBar: true,
      ),
      body: Column(
        children: [
          if (controller.showsFullLedger) _segmentedTabs(),
          Expanded(
            child: Obx(() {
              if (controller.isLoading.value) {
                return const Center(
                  child: CircularProgressIndicator(color: AppLightUi.pink),
                );
              }

              final isCoins =
                  controller.scope.value != WalletHistoryScope.all ||
                  controller.selectedTab.value == 0;
              final list = isCoins
                  ? controller.coinTransactions
                  : controller.diamondTransactions;

              return RefreshIndicator(
                color: AppLightUi.pink,
                onRefresh: controller.refreshHistory,
                child: list.isEmpty
                    ? _emptyState()
                    : _transactionList(list.toList(), isCoins),
              );
            }),
          ),
        ],
      ),
    );
  }

  // —— Tabs ——

  Widget _segmentedTabs() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      height: 50,
      padding: const EdgeInsets.all(5),
      decoration: AppLightUi.cardDecoration(radius: 25),
      child: Obx(() {
        final index = controller.selectedTab.value;
        return Stack(
          children: [
            AnimatedAlign(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              alignment: index == 0
                  ? Alignment.centerLeft
                  : Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: 0.5,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: AppLightUi.familyCtaGradient,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: AppLightUi.pink.withValues(alpha: 0.2),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: Row(
                children: [
                  Expanded(
                    child: _tabLabel('Coins', Icons.toll_rounded, 0, index),
                  ),
                  Expanded(
                    child: _tabLabel(
                      'Diamonds',
                      Icons.diamond_rounded,
                      1,
                      index,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _filterChips() {
    const labels = ['All', 'Received', 'Spent'];
    return Obx(() {
      final selected = controller.filter.value;
      return Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) Spacing.h8,
            GestureDetector(
              onTap: () => controller.filter.value = i,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected == i
                      ? AppLightUi.violet.withValues(alpha: 0.14)
                      : AppLightUi.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: selected == i
                        ? AppLightUi.violet
                        : AppLightUi.border,
                  ),
                ),
                child: SemiBoldText(
                  text: labels[i],
                  fontSize: TextStyles.k12FontSize,
                  color: selected == i
                      ? AppLightUi.violet
                      : AppLightUi.subtitle,
                ),
              ),
            ),
          ],
        ],
      );
    });
  }

  Widget _tabLabel(String text, IconData icon, int tab, int selected) {
    final isSelected = tab == selected;
    final color = isSelected ? kColorWhite : AppLightUi.subtitle;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => controller.selectedTab.value = tab,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 16, color: color),
          Spacing.h6,
          Flexible(
            child: SemiBoldText(
              text: text,
              fontSize: TextStyles.k14FontSize,
              color: color,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  // —— Summary ——

  Widget _summaryCard(List<Map<String, dynamic>> list, bool isCoins) {
    final isWithdraw = controller.scope.value == WalletHistoryScope.withdraw;
    final isTopUp = controller.scope.value == WalletHistoryScope.topUp;
    final isCalls = controller.scope.value == WalletHistoryScope.calls;
    num received = 0;
    num spent = 0;
    for (final tx in list) {
      final value = tx['amountValue'] as num? ?? 0;
      if (tx['isAddition'] == true) {
        received += value;
      } else {
        spent += value;
      }
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        gradient: AppLightUi.familyCtaGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppLightUi.violet.withValues(alpha: 0.28),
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
              Icon(
                isCoins ? Icons.toll_rounded : Icons.diamond_rounded,
                size: 16,
                color: kColorWhite.withValues(alpha: 0.9),
              ),
              Spacing.h6,
              Expanded(
                child: AppText(
                  text: isWithdraw
                      ? 'Withdrawal requests'
                      : isTopUp
                      ? 'Top ups'
                      : isCalls
                      ? 'Calls'
                      : isCoins
                      ? 'Coins activity'
                      : 'Diamonds activity',
                  fontSize: TextStyles.k12FontSize,
                  color: kColorWhite.withValues(alpha: 0.9),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: kColorWhite.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: AppText(
                  text: '${list.length} records',
                  fontSize: TextStyles.k10FontSize,
                  color: kColorWhite,
                ),
              ),
            ],
          ),
          Spacing.v16,
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _summaryStat(
                    label: isWithdraw
                        ? 'Requested'
                        : isCalls
                        ? 'Earned'
                        : 'Received',
                    value: isWithdraw
                        ? '\$${formatLedgerAmount(spent)}'
                        : '+${formatLedgerAmount(received)}',
                    unit: isTopUp ? 'coins' : null,
                    icon: isWithdraw
                        ? Icons.payments_rounded
                        : Icons.south_west_rounded,
                  ),
                ),
                if (!isWithdraw) ...[
                  Container(
                    width: 1,
                    margin: const EdgeInsets.symmetric(horizontal: 12),
                    color: kColorWhite.withValues(alpha: 0.3),
                  ),
                  Expanded(
                    child: _summaryStat(
                      label: 'Spent',
                      value: '−${formatLedgerAmount(spent)}',
                      unit: isTopUp ? 'coins' : null,
                      icon: Icons.north_east_rounded,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryStat({
    required String label,
    required String value,
    required IconData icon,
    String? unit,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: kColorWhite.withValues(alpha: 0.22),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 14, color: kColorWhite),
            ),
            Spacing.h6,
            Flexible(
              child: AppText(
                text: label,
                fontSize: TextStyles.k10FontSize,
                color: kColorWhite.withValues(alpha: 0.85),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        Spacing.v8,
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: BoldText(
            text: value,
            fontSize: TextStyles.k18FontSize,
            color: kColorWhite,
            maxLines: 1,
          ),
        ),
        if (unit != null && unit.isNotEmpty) ...[
          Spacing.v2,
          AppText(
            text: unit,
            fontSize: TextStyles.k10FontSize,
            color: kColorWhite.withValues(alpha: 0.85),
            maxLines: 1,
          ),
        ],
      ],
    );
  }

  // —— List ——

  Widget _transactionList(List<Map<String, dynamic>> list, bool isCoins) {
    final filter = controller.filter.value;
    final visible = list.where((tx) {
      final credit = tx['isAddition'] == true;
      return filter == 0 || (filter == 1 ? credit : !credit);
    }).toList();

    // Group consecutive rows by day (API returns newest first).
    final groups = <MapEntry<String, List<Map<String, dynamic>>>>[];
    for (final tx in visible) {
      final label = _dayLabel(tx['dateTime'] as DateTime?);
      if (groups.isEmpty || groups.last.key != label) {
        groups.add(MapEntry(label, []));
      }
      groups.last.value.add(tx);
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      children: [
        _summaryCard(list, isCoins),
        if (controller.showsFullLedger) ...[
          Spacing.v16,
          _filterChips(),
        ],
        Spacing.v16,
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: AppText(
              text: filter == 1
                  ? 'Nothing received yet.'
                  : 'Nothing spent yet.',
              fontSize: TextStyles.k14FontSize,
              color: AppLightUi.subtitle,
              align: TextAlign.center,
            ),
          ),
        for (final group in groups) ...[
          _dayHeader(group.key, group.value),
          _dayCard(group.value, isCoins),
          Spacing.v16,
        ],
      ],
    );
  }

  Widget _dayHeader(String label, List<Map<String, dynamic>> items) {
    num net = 0;
    for (final tx in items) {
      final value = tx['amountValue'] as num? ?? 0;
      net += tx['isAddition'] == true ? value : -value;
    }
    final coinUnit = controller.scope.value == WalletHistoryScope.topUp
        ? ' coins'
        : '';
    final netText = net == 0
        ? '0$coinUnit'
        : '${net > 0 ? '+' : '−'}${formatLedgerAmount(net.abs())}$coinUnit';
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: SemiBoldText(
              text: label,
              fontSize: TextStyles.k14FontSize,
              color: AppLightUi.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          AppText(
            text: 'Net $netText',
            fontSize: TextStyles.k12FontSize,
            color: net >= 0 ? _credit : _debit,
          ),
        ],
      ),
    );
  }

  Widget _dayCard(List<Map<String, dynamic>> items, bool isCoins) {
    return Container(
      decoration: AppLightUi.cardDecoration(radius: 18),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 1,
                thickness: 1,
                indent: 66,
                endIndent: 14,
                color: AppLightUi.border,
              ),
            _transactionRow(items[i], isCoins),
          ],
        ],
      ),
    );
  }

  Widget _transactionRow(Map<String, dynamic> tx, bool isCoins) {
    final isCredit = tx['isAddition'] == true;
    final amountColor = isCredit ? _credit : _debit;
    final type = tx['type']?.toString() ?? '';
    final accent = _accentFor(type, isCredit);
    final dateTime = tx['dateTime'] as DateTime?;
    final timeLabel = dateTime == null
        ? (tx['date']?.toString() ?? '')
        : DateFormat('h:mm a').format(dateTime);
    final apiSubtitle = tx['subtitle']?.toString().trim() ?? '';
    final description = apiSubtitle.isNotEmpty
        ? apiSubtitle
        : _describe(type, isCredit);
    final usd = tx['amountUsd']?.toString() ?? '';
    final isTopUp = controller.scope.value == WalletHistoryScope.topUp;
    final unit = (tx['unit']?.toString().trim().isNotEmpty ?? false)
        ? tx['unit'].toString()
        : 'Coins';
    final detailLine = isTopUp
        ? (dateTime == null
              ? (tx['date']?.toString().trim().isNotEmpty == true
                    ? tx['date'].toString()
                    : description)
              : DateFormat('d MMM yyyy · h:mm a').format(dateTime))
        : (timeLabel.isEmpty ? description : '$description · $timeLabel');

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openTransactionDetails(tx, isCoins),
      child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(child: _leadingIcon(type, accent)),
          ),
          Spacing.h12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SemiBoldText(
                  text: tx['title']?.toString() ?? 'Transaction',
                  fontSize: TextStyles.k14FontSize,
                  color: AppLightUi.title,
                  maxLines: isTopUp ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Spacing.v2,
                AppText(
                  text: detailLine,
                  fontSize: TextStyles.k12FontSize,
                  color: AppLightUi.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Spacing.h8,
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 110),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: BoldText(
                    text: tx['isMoney'] == true
                        ? '\$${tx['amount']}'
                        : '${isCredit ? '+' : '−'}${tx['amount']}',
                    fontSize: TextStyles.k16FontSize,
                    color: amountColor,
                  ),
                ),
                if (isTopUp && tx['isMoney'] != true)
                  AppText(
                    text: unit,
                    fontSize: TextStyles.k10FontSize,
                    color: amountColor,
                  ),
                if (isCoins && usd.isNotEmpty)
                  AppText(
                    text: '${isCredit ? '+' : '−'}$usd',
                    fontSize: TextStyles.k10FontSize,
                    color: amountColor,
                  ),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }

  void _openTransactionDetails(Map<String, dynamic> tx, bool isCoins) {
    Get.dialog<void>(
      _TransactionDetailDialog(tx: tx, isCoins: isCoins),
      barrierColor: Colors.black.withValues(alpha: 0.45),
    );
  }

  /// Short human line when the API sends no subtitle.
  String _describe(String type, bool isCredit) {
    final t = type.toUpperCase();
    if (t.contains('VIP')) return 'SVIP membership';
    if (t.contains('GIFT')) {
      final where = t.contains('FAMILY')
          ? ' in family'
          : t.contains('LIVE')
          ? ' in live'
          : t.contains('ROOM')
          ? ' in room'
          : '';
      return isCredit ? 'Gift received$where' : 'Gift sent$where';
    }
    if (t.contains('RECHARGE') || t.contains('TOPUP')) return 'Coins top up';
    if (t.contains('SELLER')) return 'From coin seller';
    if (t.contains('WITHDRAW')) return 'Withdrawal';
    if (t.contains('CALL')) return isCredit ? 'Call earning' : 'Call charge';
    if (t.contains('FRAME') || t.contains('MALL')) return 'Mall purchase';
    if (t.contains('BONUS') || t.contains('REWARD')) return 'Bonus reward';
    return isCredit ? 'Received' : 'Spent';
  }

  Widget _emptyState() {
    final hasError = controller.loadError.value.isNotEmpty;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 60, 24, 24),
      children: [
        Center(
          child: Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [
                  AppLightUi.violet.withValues(alpha: 0.18),
                  AppLightUi.pink.withValues(alpha: 0.12),
                ],
              ),
              border: Border.all(
                color: AppLightUi.violet.withValues(alpha: 0.3),
              ),
            ),
            child: Icon(
              hasError ? Icons.cloud_off_rounded : Icons.receipt_long_rounded,
              color: AppLightUi.violet,
              size: 44,
            ),
          ),
        ),
        Spacing.v20,
        SemiBoldText(
          text: hasError
              ? 'Unable to load'
              : controller.scope.value == WalletHistoryScope.calls
              ? 'No call coins yet'
              : controller.scope.value == WalletHistoryScope.topUp
              ? 'No top ups yet'
              : controller.scope.value == WalletHistoryScope.withdraw
              ? 'No withdrawals yet'
              : 'No transactions yet',
          fontSize: TextStyles.k18FontSize,
          color: AppLightUi.title,
          align: TextAlign.center,
        ),
        Spacing.v8,
        AppText(
          text: hasError
              ? controller.loadError.value
              : controller.emptyMessage,
          fontSize: TextStyles.k14FontSize,
          color: AppLightUi.subtitle,
          align: TextAlign.center,
        ),
        if (hasError) ...[
          Spacing.v16,
          Center(
            child: GestureDetector(
              onTap: controller.refreshHistory,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  gradient: AppLightUi.familyCtaGradient,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const SemiBoldText(
                  text: 'Try again',
                  fontSize: TextStyles.k14FontSize,
                  color: kColorWhite,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  // —— Helpers ——

  String _dayLabel(DateTime? date) {
    if (date == null) return 'Earlier';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return DateFormat(
      day.year == now.year ? 'EEE, d MMM' : 'd MMM yyyy',
    ).format(day);
  }

  Color _accentFor(String type, bool isCredit) {
    final t = type.toUpperCase();
    if (t.contains('VIP') || t.contains('NOBLE')) return AppLightUi.gold;
    if (t.contains('GIFT')) return AppLightUi.pink;
    if (t.contains('RECHARGE') || t.contains('TOPUP') || t.contains('PAY')) {
      return AppLightUi.cyan;
    }
    if (t.contains('BONUS') || t.contains('REWARD')) return _credit;
    if (t.contains('WITHDRAW')) return const Color(0xFFFF8A48);
    return isCredit ? _credit : AppLightUi.violet;
  }

  IconData? _iconFor(String type) {
    final t = type.toUpperCase();
    if (t.contains('VIP') || t.contains('NOBLE')) {
      return Icons.workspace_premium_rounded;
    }
    if (t.contains('GIFT')) return kGiftIcon;
    if (t.contains('TASK')) return Icons.emoji_events_rounded;
    if (t.contains('AGENCY')) return Icons.apartment_rounded;
    if (t.contains('HOST')) return Icons.person_add_alt_1_rounded;
    if (t.contains('BONUS') || t.contains('REWARD')) {
      return Icons.card_giftcard_rounded;
    }
    if (t.contains('RECHARGE') || t.contains('TOPUP') || t.contains('PAY')) {
      return Icons.account_balance_wallet_rounded;
    }
    if (t.contains('SELLER')) return Icons.storefront_rounded;
    if (t.contains('WITHDRAW')) return Icons.account_balance_rounded;
    if (t.contains('EXCHANGE')) return Icons.swap_horiz_rounded;
    if (t.contains('CALL')) return Icons.call_rounded;
    if (t.contains('FRAME') || t.contains('MALL') || t.contains('PURCHASE')) {
      return Icons.shopping_bag_rounded;
    }
    if (t.contains('LIVE') || t.contains('BROADCAST')) {
      return Icons.videocam_rounded;
    }
    return null;
  }

  Widget _leadingIcon(String type, Color color) {
    final icon = _iconFor(type);
    if (icon == null) return AppCoinIcon(size: 20, color: color);
    return Icon(icon, color: color, size: 20);
  }
}

class _TransactionDetailDialog extends StatelessWidget {
  const _TransactionDetailDialog({required this.tx, required this.isCoins});

  final Map<String, dynamic> tx;
  final bool isCoins;

  @override
  Widget build(BuildContext context) {
    final isCredit = tx['isAddition'] == true;
    final isMoney = tx['isMoney'] == true;
    final amount = tx['amount']?.toString() ?? '0';
    final unit = _text(tx['unit']).isNotEmpty
        ? _text(tx['unit'])
        : (isMoney ? 'USD' : (isCoins ? 'Coins' : 'Diamonds'));
    final signed = isMoney
        ? '\$$amount'
        : '${isCredit ? '+' : '−'}$amount';
    final amountColor = isCredit
        ? const Color(0xFF1FA971)
        : const Color(0xFFFF4F6D);
    final when = tx['dateTime'] as DateTime?;
    final dateText = when == null
        ? _text(tx['date'])
        : DateFormat('EEE, d MMM yyyy · h:mm a').format(when);
    final title = _text(tx['title']).isEmpty ? 'Transaction' : _text(tx['title']);
    final typeLabel = _prettyType(_text(tx['type']));
    final rows = <(String, String)>[
      if (dateText.isNotEmpty) ('Date', dateText),
      (unit == 'USD' ? 'Amount' : unit, isMoney ? signed : '$signed $unit'),
      if (_text(tx['coinsLabel']).isNotEmpty)
        ('Coins', '${isCredit ? '+' : '−'}${_text(tx['coinsLabel'])}'),
      if (_text(tx['amountUsd']).isNotEmpty)
        ('Value', '${isCredit ? '+' : '−'}${_text(tx['amountUsd'])}'),
      (
        'Activity',
        isMoney
            ? 'Withdrawal'
            : (isCredit ? 'Received' : 'Spent'),
      ),
      if (_text(tx['status']).isNotEmpty) ('Status', _text(tx['status'])),
      if (typeLabel.isNotEmpty && typeLabel.toLowerCase() != title.toLowerCase())
        ('Type', typeLabel),
      if (_text(tx['party']).isNotEmpty)
        (isCredit ? 'From' : 'To', _text(tx['party'])),
      if (_text(tx['method']).isNotEmpty) ('Method', _text(tx['method'])),
      if (_text(tx['note']).isNotEmpty) ('Details', _text(tx['note'])),
      if (_text(tx['balance']).isNotEmpty)
        ('Balance after', _text(tx['balance'])),
      if (_text(tx['id']).isNotEmpty) ('Reference', _text(tx['id'])),
    ];

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        decoration: AppLightUi.cardDecoration(radius: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
              decoration: const BoxDecoration(
                gradient: AppLightUi.familyCtaGradient,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: kColorWhite.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: kColorWhite.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Icon(
                      isMoney
                          ? Icons.account_balance_rounded
                          : (isCredit
                                ? Icons.south_west_rounded
                                : Icons.north_east_rounded),
                      color: kColorWhite,
                      size: 24,
                    ),
                  ),
                  Spacing.v12,
                  SemiBoldText(
                    text: title,
                    fontSize: TextStyles.k16FontSize,
                    color: kColorWhite,
                    align: TextAlign.center,
                  ),
                  Spacing.v8,
                  BoldText(
                    text: signed,
                    fontSize: TextStyles.k28FontSize,
                    color: kColorWhite,
                    align: TextAlign.center,
                  ),
                  AppText(
                    text: unit == 'USD' ? 'US dollars' : unit,
                    fontSize: TextStyles.k12FontSize,
                    color: kColorWhite.withValues(alpha: 0.86),
                    align: TextAlign.center,
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
                itemCount: rows.length,
                separatorBuilder: (_, _) => const Divider(
                  height: 18,
                  color: AppLightUi.border,
                ),
                itemBuilder: (context, index) {
                  final row = rows[index];
                  final emphasize =
                      row.$1 == 'Coins' ||
                      row.$1 == 'Diamonds' ||
                      row.$1 == 'Amount';
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 108,
                        child: AppText(
                          text: row.$1,
                          fontSize: TextStyles.k12FontSize,
                          color: AppLightUi.subtitle,
                        ),
                      ),
                      Expanded(
                        child: emphasize
                            ? SemiBoldText(
                                text: row.$2,
                                fontSize: TextStyles.k14FontSize,
                                color: amountColor,
                                align: TextAlign.right,
                              )
                            : SemiBoldText(
                                text: row.$2,
                                fontSize: TextStyles.k14FontSize,
                                color: AppLightUi.title,
                                align: TextAlign.right,
                              ),
                      ),
                    ],
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
              child: GestureDetector(
                onTap: Get.back,
                child: Container(
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: AppLightUi.familyCtaGradient,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const SemiBoldText(
                    text: 'Close',
                    fontSize: TextStyles.k14FontSize,
                    color: kColorWhite,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _text(dynamic value) => value?.toString().trim() ?? '';

  String _prettyType(String type) {
    final trimmed = type.trim();
    if (trimmed.isEmpty) return '';
    final letters = trimmed.replaceAll(RegExp(r'[^A-Za-z]'), '');
    final shouty = letters.isNotEmpty && letters == letters.toUpperCase();
    if (!shouty && !trimmed.contains('_')) return trimmed;
    return trimmed
        .replaceAll('_', ' ')
        .toLowerCase()
        .split(' ')
        .where((part) => part.isNotEmpty)
        .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
        .join(' ')
        .replaceAll('P2p', 'P2P')
        .replaceAll('Upi', 'UPI')
        .replaceAll('Vip', 'VIP')
        .replaceAll('Svip', 'SVIP');
  }
}
