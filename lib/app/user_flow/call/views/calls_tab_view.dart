import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/app/bottom_nav/controllers/bottom_nav_controller.dart';
import 'package:qobo_one_live/app/user_flow/call/controllers/calls_tab_controller.dart';
import 'package:qobo_one_live/app/user_flow/call/models/call_host.dart';
import 'package:qobo_one_live/app/user_flow/call/widgets/call_host_card.dart';
import 'package:qobo_one_live/app/user_flow/call/widgets/call_person_tile.dart';
import 'package:qobo_one_live/constants/app_light_theme.dart';
import 'package:qobo_one_live/services/user_session_controller.dart';
import 'package:qobo_one_live/utils/app_widgets/app_user_avatar.dart';
import 'package:qobo_one_live/utils/text_utils/app_text.dart';
import 'package:qobo_one_live/utils/text_utils/text_styles.dart';

/// Bottom-nav Calls tab: hosts who are live now, to call by voice or video.
class CallsTabView extends GetView<CallsTabController> {
  const CallsTabView({super.key});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppLightUi.bg,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(context),
              const SizedBox(height: 16),
              _searchBar(),
              const SizedBox(height: 14),
              Expanded(
                child: Obx(
                  () => controller.searchQuery.value.trim().isEmpty
                      ? _liveHosts(context)
                      : _searchResults(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Row(
      children: [
        GestureDetector(
          onTap: () =>
              Get.find<BottomNavController>().openOwnProfileSheet(context),
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [AppLightUi.pink, AppLightUi.violet],
              ),
            ),
            child: GetBuilder<UserSessionController>(
              builder: (session) => FramedUserAvatar(
                name: session.displayName,
                imageUrl: session.displayPictureUrl,
                frameUrl: session.profileFrameUrl,
                frameSeed: session.userId,
                size: 42,
                fontSize: TextStyles.k12FontSize,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SemiBoldText(
                text: 'Calls',
                fontSize: TextStyles.k20FontSize,
                color: AppLightUi.title,
              ),
              AppText(
                text: 'Hear a voice, share a smile.',
                fontSize: TextStyles.k10FontSize,
                color: AppLightUi.subtitle,
              ),
            ],
          ),
        ),
        Obx(
          () => Badge.count(
            count: controller.missedCount.value,
            isLabelVisible: controller.missedCount.value > 0,
            backgroundColor: AppLightUi.pink,
            child: Tooltip(
              message: 'Call history',
              child: GestureDetector(
                onTap: controller.openHistory,
                child: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    gradient: AppLightUi.familyCtaGradient,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.4),
                      width: 1.2,
                    ),
                    boxShadow: AppLightUi.cardShadow,
                  ),
                  child: const Icon(
                    Icons.history_rounded,
                    size: 24,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _searchBar() {
    return Container(
      height: 50,
      decoration: AppLightUi.searchDecoration(),
      child: Obx(
        () => TextField(
          controller: controller.searchFieldController,
          focusNode: controller.searchFocusNode,
          onChanged: controller.onSearchChanged,
          textInputAction: TextInputAction.search,
          style: TextStyles.kRegularPoppins(
            fontSize: TextStyles.k12FontSize,
            colors: AppLightUi.body,
          ),
          decoration: InputDecoration(
            isDense: true,
            border: InputBorder.none,
            hintText: 'Search people to call',
            hintStyle: TextStyles.kRegularPoppins(
              fontSize: TextStyles.k12FontSize,
              colors: AppLightUi.hint,
            ),
            prefixIcon: const Icon(
              Icons.search_rounded,
              size: 20,
              color: AppLightUi.pinkSoft,
            ),
            prefixIconConstraints: const BoxConstraints(minWidth: 44),
            suffixIcon: controller.searchQuery.value.isEmpty
                ? null
                : IconButton(
                    onPressed: controller.clearSearch,
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: AppLightUi.muted,
                    ),
                  ),
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
      ),
    );
  }

  // ─── Live hosts ────────────────────────────────────────────────────────

  Widget _liveHosts(BuildContext context) {
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [for (final c in CallCategory.values) _category(c)],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(child: Obx(() => _hostList(context))),
      ],
    );
  }

  Widget _category(CallCategory category) {
    return Obx(() {
      final on = controller.category.value == category;
      final label = category == CallCategory.all
          ? 'All (${controller.hosts.length})'
          : category.label;
      return Semantics(
        button: true,
        selected: on,
        child: InkWell(
          onTap: () => controller.category.value = category,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(9, 4, 9, 4),
            child: Column(
              children: [
                CallCategoryIcon(category),
                const SizedBox(height: 5),
                on
                    ? SemiBoldText(
                        text: label,
                        fontSize: TextStyles.k12FontSize,
                        color: AppLightUi.title,
                      )
                    : AppText(
                        text: label,
                        fontSize: TextStyles.k12FontSize,
                        color: AppLightUi.subtitle,
                      ),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _hostList(BuildContext context) {
    final hosts = controller.visibleHosts;
    final category = controller.category.value;
    final loading =
        controller.isHostsLoading.value ||
        (category == CallCategory.pk && controller.isCheckingBattles.value);
    if (hosts.isEmpty && loading) return const CallSpinner();
    return RefreshIndicator(
      color: AppLightUi.pink,
      backgroundColor: AppLightUi.card,
      onRefresh: controller.fetchHosts,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: hosts.isEmpty ? 1 : hosts.length,
        itemBuilder: (_, i) {
          if (hosts.isEmpty) {
            return controller.hostsFailed.value
                ? const CallMessage(
                    Icons.wifi_off_rounded,
                    'Couldn’t load live hosts',
                    'Pull down to try again.',
                  )
                : CallMessage(
                    Icons.call_rounded,
                    category == CallCategory.pk
                        ? 'No PK battles right now'
                        : 'No one is live right now',
                    'Pull down to refresh, or search for someone above.',
                  );
          }
          final host = hosts[i];
          return Obx(
            () => CallHostCard(
              host: host,
              inBattle: controller.isInBattle(host),
              onOpen: () => controller.openHostRoom(host),
              onCall: host.userId.isEmpty || controller.isStartingCall.value
                  ? null
                  : (type) => controller.callHost(context, host, type),
            ),
          );
        },
      ),
    );
  }

  // ─── People search ─────────────────────────────────────────────────────

  Widget _searchResults(BuildContext context) {
    final users = controller.searchResults.toList();
    if (controller.isSearchLoading.value) return const CallSpinner();
    if (users.isEmpty) {
      return SingleChildScrollView(
        child: CallMessage(
          Icons.person_search_rounded,
          'No people found',
          'Try another name.',
        ),
      );
    }
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        for (final user in users)
          CallPersonTile(
            name: user['name'].toString(),
            seed: '${user['userId']}',
            avatar: '${user['avatar'] ?? ''}',
            online: user['isOnline'] == true,
            details: [
              CallDetailText(
                user['busy'] == true
                    ? 'Busy'
                    : '${user['username']}'.isNotEmpty
                    ? '@${user['username']}'
                    : 'Tap to call',
              ),
            ],
            voice: user['acceptsVoiceCall'] == true && user['busy'] != true,
            video: user['acceptsVideoCall'] == true && user['busy'] != true,
            onCall: (type) =>
                controller.startDirectCall(context, user: user, callType: type),
          ),
      ],
    );
  }
}
