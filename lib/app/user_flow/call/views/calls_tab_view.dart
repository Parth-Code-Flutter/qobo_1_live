import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/app/bottom_nav/controllers/bottom_nav_controller.dart';
import 'package:qobo_one_live/app/user_flow/call/controllers/calls_tab_controller.dart';
import 'package:qobo_one_live/app/user_flow/call/models/call_host.dart';
import 'package:qobo_one_live/app/user_flow/call/widgets/call_host_card.dart';
import 'package:qobo_one_live/app/user_flow/call/widgets/call_person_tile.dart';
import 'package:qobo_one_live/constants/app_light_theme.dart';
import 'package:qobo_one_live/routes/app_pages.dart';
import 'package:qobo_one_live/services/user_session_controller.dart';
import 'package:qobo_one_live/utils/app_widgets/app_user_avatar.dart';
import 'package:qobo_one_live/utils/app_widgets/dating_empty_hero.dart';
import 'package:qobo_one_live/utils/app_widgets/rooms_empty_state.dart';
import 'package:qobo_one_live/utils/text_utils/app_text.dart';
import 'package:qobo_one_live/utils/text_utils/text_styles.dart';

/// Bottom-nav Calls tab: hosts who are live now, to call by voice or video.
class CallsTabView extends GetView<CallsTabController> {
  const CallsTabView({super.key});

  static const _side = 16.0;
  static const _cardSide = 10.0;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFDFED), Color(0xFFF7ECFF)],
          ),
        ),
        child: Column(
          children: [
            _header(context),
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
    );
  }

  Widget _header(BuildContext context) {
    const shape = BorderRadius.vertical(bottom: Radius.circular(28));
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF7A45F2), Color(0xFFD532B4), Color(0xFFFF4B7D)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFD532B4).withValues(alpha: 0.28),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: CustomPaint(
          painter: const _RingingPainter(),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(_side, 10, _side, 18),
              child: Column(
                children: [
                  _titleRow(context),
                  const SizedBox(height: 14),
                  _searchBar(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _titleRow(BuildContext context) {
    return Row(
      children: [
        GestureDetector(
          onTap: () =>
              Get.find<BottomNavController>().openOwnProfileSheet(context),
          child: GetBuilder<UserSessionController>(
            builder: (session) => FramedUserAvatar(
              name: session.displayName,
              imageUrl: session.displayPictureUrl,
              frameUrl: session.profileFrameUrl,
              frameSeed: session.userId,
              size: 44,
              fontSize: TextStyles.k12FontSize,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SemiBoldText(
                text: 'Calls',
                fontSize: TextStyles.k22FontSize,
                color: Colors.white,
              ),
              Obx(() {
                final live = controller.hosts.length;
                return AppText(
                  text: switch (live) {
                    0 => 'Hear a voice, share a smile.',
                    1 => '1 person live, say hello!',
                    _ => '$live people live, say hello!',
                  },
                  fontSize: TextStyles.k12FontSize,
                  color: Colors.white,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                );
              }),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Obx(
          () => Badge.count(
            count: controller.missedCount.value,
            isLabelVisible: controller.missedCount.value > 0,
            backgroundColor: Colors.white,
            textColor: const Color(0xFFD6155F),
            child: Tooltip(
              message: 'Call history',
              child: GestureDetector(
                onTap: controller.openHistory,
                child: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.2),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.5),
                    ),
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
      decoration: BoxDecoration(
        color: AppLightUi.searchFill,
        borderRadius: BorderRadius.circular(25),
      ),
      child: Obx(
        () => TextField(
          controller: controller.searchFieldController,
          focusNode: controller.searchFocusNode,
          onChanged: controller.onSearchChanged,
          textInputAction: TextInputAction.search,
          textAlignVertical: TextAlignVertical.center,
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
              color: AppLightUi.pink,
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
        _filterBar(),
        Expanded(child: Obx(() => _hostList(context))),
      ],
    );
  }

  /// All five filters at once on a floating bar; the chosen one pops out.
  Widget _filterBar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(_cardSide, 22, _cardSide, 14),
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFB03BC0).withValues(alpha: 0.18),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          for (final c in CallCategory.values) Expanded(child: _category(c)),
        ],
      ),
    );
  }

  Widget _category(CallCategory category) {
    final (from, to) = callCategoryColors(category);
    return Obx(() {
      final on = controller.category.value == category;
      final count = controller.hostsIn(category).length;
      return Semantics(
        label: '${category.label}, $count live',
        button: true,
        selected: on,
        excludeSemantics: true,
        onTap: () => controller.category.value = category,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => controller.category.value = category,
          child: Column(
            children: [
              SizedBox(
                height: 58,
                child: AnimatedAlign(
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutBack,
                  alignment: Alignment(0, on ? -3.4 : 0.6),
                  child: Badge.count(
                    count: count,
                    isLabelVisible: count > 0,
                    backgroundColor: on ? Colors.white : from,
                    textColor: on ? const Color(0xFFC4126A) : Colors.white,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 320),
                      curve: Curves.easeOut,
                      width: on ? 54 : 42,
                      height: on ? 54 : 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: on
                              ? [from, to]
                              : [
                                  from.withValues(alpha: 0.13),
                                  to.withValues(alpha: 0.13),
                                ],
                        ),
                        border: Border.all(
                          color: Colors.white,
                          width: on ? 3 : 0,
                        ),
                        boxShadow: [
                          if (on)
                            BoxShadow(
                              color: to.withValues(alpha: 0.45),
                              blurRadius: 14,
                              offset: const Offset(0, 6),
                            ),
                        ],
                      ),
                      child: CallCategoryIcon(
                        category,
                        color: on ? Colors.white : from,
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SemiBoldText(
                    text: category.shortLabel,
                    fontSize: TextStyles.k12FontSize,
                    color: on ? from : AppLightUi.body,
                  ),
                ),
              ),
            ],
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
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          if (hosts.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 32),
                child: controller.hostsFailed.value
                    ? const CallMessage(
                        Icons.wifi_off_rounded,
                        'Couldn’t load live hosts',
                        'Pull down to try again.',
                      )
                    : _empty(category),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(_cardSide, 2, _cardSide, 28),
              sliver: SliverList.builder(
                itemCount: hosts.length,
                itemBuilder: (_, i) {
                  final host = hosts[i];
                  return Obx(
                    key: ValueKey(host.roomId),
                    () => CallHostCard(
                      host: host,
                      flipped: i.isOdd,
                      inBattle: controller.isInBattle(host),
                      onOpen: () => controller.openHostRoom(host),
                      onCall:
                          host.userId.isEmpty || controller.isStartingCall.value
                          ? null
                          : (type) => controller.callHost(context, host, type),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  /// The same empty screens as the Rooms tab.
  Widget _empty(CallCategory category) {
    void create(String type) =>
        Get.toNamed<void>(Routes.LIVE_ROOM_CREATE, arguments: {'type': type});
    const accent = [Color(0xFFFF5C9A), Color(0xFFB14DFF)];
    return switch (category) {
      CallCategory.audio => RoomsEmptyState(
        heroStyle: DatingEmptyHeroStyle.audio,
        title: 'No audio rooms live',
        subtitle: 'Start a cozy room and invite someone special to hang out.',
        accentColors: accent,
        ctaLabel: 'Create audio room',
        onCta: () => create('AUDIO'),
      ),
      CallCategory.video => RoomsEmptyState(
        heroStyle: DatingEmptyHeroStyle.video,
        title: 'No video rooms yet',
        subtitle: 'Go live on camera — someone special might join tonight.',
        accentColors: accent,
        ctaLabel: 'Start video room',
        onCta: () => create('VIDEO'),
      ),
      CallCategory.pk => const RoomsEmptyState(
        heroStyle: DatingEmptyHeroStyle.sparks,
        title: 'No PK battles right now',
        subtitle: 'Hosts in a battle show up here as soon as it starts.',
        accentColors: accent,
      ),
      CallCategory.live => const RoomsEmptyState(
        heroStyle: DatingEmptyHeroStyle.live,
        title: 'No live streams yet',
        subtitle: 'Hosts you can call show up here when they go live.',
        accentColors: accent,
      ),
      CallCategory.all => RoomsEmptyState(
        heroStyle: DatingEmptyHeroStyle.sparks,
        title: 'No one is live right now',
        subtitle: 'Meet someone new while you wait, or search for a friend.',
        accentColors: accent,
        ctaLabel: 'Discover people',
        ctaIcon: Icons.favorite_rounded,
        onCta: () => Get.find<BottomNavController>().onNavBarTabSelected(
          BottomNavController.discoverTabIndex,
        ),
      ),
    };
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
      padding: const EdgeInsets.fromLTRB(_side, 16, _side, 24),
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

/// Sound rings and small hearts spreading from the call history button.
class _RingingPainter extends CustomPainter {
  const _RingingPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width - 39, size.height - 105);
    final paint = Paint()..style = PaintingStyle.stroke;
    for (var i = 0; i < 6; i++) {
      canvas.drawCircle(
        center,
        46 + i * 33,
        paint
          ..strokeWidth = 1.4
          ..color = Colors.white.withValues(alpha: 0.24 - i * 0.036),
      );
    }
    const icon = Icons.favorite_rounded;
    for (final (x, y, fontSize) in const [
      (-122.0, -44.0, 18.0),
      (-34.0, -66.0, 14.0),
      (-196.0, -58.0, 11.0),
      (-84.0, -14.0, 11.0),
    ]) {
      TextPainter(
          text: TextSpan(
            text: String.fromCharCode(icon.codePoint),
            style: TextStyle(
              fontFamily: icon.fontFamily,
              fontSize: fontSize,
              color: Colors.white.withValues(alpha: 0.42),
            ),
          ),
          textDirection: TextDirection.ltr,
        )
        ..layout()
        ..paint(canvas, center + Offset(x, y));
    }
  }

  @override
  bool shouldRepaint(_RingingPainter oldDelegate) => false;
}
