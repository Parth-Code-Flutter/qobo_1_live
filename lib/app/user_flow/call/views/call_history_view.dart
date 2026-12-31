import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/app/user_flow/call/controllers/calls_tab_controller.dart';
import 'package:qobo_one_live/app/user_flow/call/widgets/call_person_tile.dart';
import 'package:qobo_one_live/constants/app_light_theme.dart';
import 'package:qobo_one_live/routes/app_pages.dart';
import 'package:qobo_one_live/utils/app_widgets/app_coin_icon.dart';
import 'package:qobo_one_live/utils/text_utils/app_text.dart';
import 'package:qobo_one_live/utils/text_utils/text_styles.dart';

/// Past one-to-one calls, opened from the Calls tab.
class CallHistoryView extends GetView<CallsTabController> {
  const CallHistoryView({super.key});

  static const _missed = Color(0xFFF0365B);

  static const _filters = {
    'all': 'All',
    'missed': 'Missed',
    'incoming': 'Incoming',
    'outgoing': 'Outgoing',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppLightUi.bg,
      appBar: AppBar(
        backgroundColor: AppLightUi.bg,
        foregroundColor: AppLightUi.title,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 0,
        title: const SemiBoldText(
          text: 'Call history',
          fontSize: TextStyles.k18FontSize,
          color: AppLightUi.title,
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: TextButton.icon(
              onPressed: () => Get.toNamed<void>(
                Routes.TRANSACTION_HISTORY,
                arguments: {'scope': 'calls'},
              ),
              style: TextButton.styleFrom(
                backgroundColor: AppLightUi.card,
                side: const BorderSide(color: AppLightUi.border),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              icon: const AppCoinIcon(size: 17, color: AppLightUi.gold),
              label: const SemiBoldText(
                text: 'Coins',
                fontSize: TextStyles.k12FontSize,
                color: AppLightUi.title,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: _history(context),
        ),
      ),
    );
  }

  Widget _history(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final f in _filters.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _filterPill(f.key, f.value),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Expanded(child: Obx(() => _historyList(context))),
      ],
    );
  }

  Widget _filterPill(String value, String label) {
    return Obx(() {
      final on = controller.historyFilter.value == value;
      return GestureDetector(
        onTap: () => controller.selectHistoryFilter(value),
        child: Container(
          height: 36,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 15),
          decoration: BoxDecoration(
            gradient: on ? AppLightUi.familyCtaGradient : null,
            color: on ? null : AppLightUi.card,
            borderRadius: BorderRadius.circular(20),
            border: on ? null : Border.all(color: AppLightUi.border),
          ),
          child: SemiBoldText(
            text: label,
            fontSize: TextStyles.k12FontSize,
            color: on ? Colors.white : AppLightUi.body,
          ),
        ),
      );
    });
  }

  Widget _historyList(BuildContext context) {
    final items = controller.historyItems.toList();
    final loading = controller.isHistoryLoading.value;
    final failed = controller.historyFailed.value;
    if (items.isEmpty && loading) return const CallSpinner();

    final children = <Widget>[];
    if (items.isEmpty) {
      children.add(
        failed
            ? CallMessage(
                Icons.wifi_off_rounded,
                'Couldn’t load your calls',
                'Pull down to try again.',
              )
            : CallMessage(
                Icons.call_rounded,
                switch (controller.historyFilter.value) {
                  'missed' => 'No missed calls',
                  'incoming' => 'No incoming calls',
                  'outgoing' => 'No outgoing calls',
                  _ => 'No calls yet',
                },
                'Your voice and video calls show up here.',
              ),
      );
    }
    var lastDay = '';
    for (final item in items) {
      final start = DateTime.tryParse('${item['startedAt']}')?.toLocal();
      final day = _dayLabel(start);
      if (day != lastDay) {
        children.add(
          Padding(
            padding: EdgeInsets.only(
              left: 2,
              top: children.isEmpty ? 0 : 6,
              bottom: 8,
            ),
            child: SemiBoldText(
              text: day,
              fontSize: TextStyles.k14FontSize,
              color: AppLightUi.title,
            ),
          ),
        );
        lastDay = day;
      }
      children.add(_callTile(context, item, start));
    }
    return RefreshIndicator(
      color: AppLightUi.pink,
      backgroundColor: AppLightUi.card,
      onRefresh: controller.fetchHistory,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.only(bottom: 24),
        children: children,
      ),
    );
  }

  Widget _callTile(
    BuildContext context,
    Map<String, dynamic> item,
    DateTime? start,
  ) {
    final peer = item['peer'] as Map;
    final missed = CallsTabController.isMissedByMe(item);
    final color = missed ? _missed : callGreen;
    return CallPersonTile(
      name: item['title'].toString(),
      seed: '${peer['userId'] ?? ''}',
      avatar: '${peer['avatar'] ?? ''}',
      online: peer['isOnline'] == true,
      nameColor: missed ? _missed : AppLightUi.title,
      details: [
        Row(
          children: [
            Icon(
              missed
                  ? Icons.call_missed_rounded
                  : item['direction'] == 'outgoing'
                  ? Icons.call_made_rounded
                  : Icons.call_received_rounded,
              size: 14,
              color: color,
            ),
            const SizedBox(width: 4),
            Expanded(child: CallDetailText(callDetail(item))),
          ],
        ),
        if (start != null)
          CallDetailText(
            MaterialLocalizations.of(
              context,
            ).formatTimeOfDay(TimeOfDay.fromDateTime(start)),
          ),
      ],
      onCall: (type) =>
          controller.callBackFromHistory(context, item, type: type),
    );
  }

  /// "Voice · 4 min 32 sec", "Missed video call" or "Voice · No answer".
  static String callDetail(Map<String, dynamic> item) {
    final kind = item['isVideo'] == true ? 'Video' : 'Voice';
    if (CallsTabController.isMissedByMe(item)) {
      return 'Missed ${kind.toLowerCase()} call';
    }
    final seconds = item['durationSeconds'] as int;
    if (seconds > 0) {
      final h = seconds ~/ 3600;
      final m = seconds ~/ 60 % 60;
      final s = (seconds % 60).toString().padLeft(2, '0');
      if (h > 0) return '$kind · $h hr $m min';
      return m > 0 ? '$kind · $m min $s sec' : '$kind · ${seconds % 60} sec';
    }
    return switch (item['status']) {
      'missed' => '$kind · No answer',
      'rejected' => '$kind · Declined',
      'cancelled' => '$kind · Cancelled',
      'failed' => '$kind · Not connected',
      _ => '$kind call',
    };
  }

  static String _dayLabel(DateTime? day) {
    if (day == null) return 'Earlier';
    final now = DateTime.now();
    // In UTC every day has 24 hours.
    final ago = DateTime.utc(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime.utc(day.year, day.month, day.day)).inDays;
    if (ago <= 0) return 'Today';
    if (ago == 1) return 'Yesterday';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final date = '${day.day} ${months[day.month - 1]}';
    return day.year == now.year ? date : '$date ${day.year}';
  }
}
