import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/app/user_flow/call/controllers/call_controller.dart';
import 'package:qobo_one_live/app/user_flow/call/models/call_host.dart';
import 'package:qobo_one_live/app/user_flow/call/views/call_history_view.dart';
import 'package:qobo_one_live/constants/local_storage_constants.dart';
import 'package:qobo_one_live/repo/pk/pk_repo.dart';
import 'package:qobo_one_live/repo/room/room_repo.dart';
import 'package:qobo_one_live/routes/app_pages.dart';
import 'package:qobo_one_live/services/chat/chat_call_service.dart';
import 'package:qobo_one_live/services/pk/pk_invitation_inbox.dart';
import 'package:qobo_one_live/services/user_session_controller.dart';
import 'package:qobo_one_live/utils/live_room_listing_utils.dart';
import 'package:qobo_one_live/utils/local_storage/controllers/local_storage_controller.dart';

/// Bottom-nav Calls tab: live hosts to call, call history, missed-call badge.
///
/// Its own type, so opening Profile → Call never resets this tab.
class CallsTabController extends CallController with WidgetsBindingObserver {
  CallsTabController({super.callRepo, RoomRepo? roomRepo, PkRepo? pkRepo})
    : _rooms = roomRepo ?? RoomRepo(),
      _pk = pkRepo ?? PkRepo() {
    // The hub's Calls section; keeps the room lists from loading.
    hubTab.value = 3;
  }

  final RoomRepo _rooms;
  final PkRepo _pk;

  final category = CallCategory.all.obs;
  final hosts = <CallHost>[].obs;
  final isHostsLoading = false.obs;
  final hostsFailed = false.obs;

  /// Rooms that are in a PK battle now.
  final battleRooms = <String>{}.obs;
  final isCheckingBattles = false.obs;

  final missedCount = 0.obs;
  final historyFailed = false.obs;
  final searchFocusNode = FocusNode();

  var _isOpen = false;
  var _isHistoryOpen = false;
  var _request = 0;
  var _hostsRequest = 0;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    searchFocusNode.dispose();
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    unawaited(fetchHistory());
    if (_isOpen) unawaited(fetchHosts());
  }

  /// Called when the user opens this tab, or leaves it for another one.
  Future<void> refreshTab({required bool isOpen}) async {
    _isOpen = isOpen;
    await Future.wait([fetchHistory(), if (isOpen) fetchHosts()]);
  }

  /// Opening the history marks its missed calls as seen.
  Future<void> openHistory() async {
    searchFocusNode.unfocus();
    _isHistoryOpen = true;
    unawaited(fetchHistory());
    await Get.to<void>(() => const CallHistoryView());
    _isHistoryOpen = false;
    if (isClosed || historyFilter.value == 'all') return;
    // The badge counts from the full list.
    historyItems.clear();
    historyFilter.value = 'all';
    await fetchHistory();
  }

  List<CallHost> get visibleHosts => hostsIn(category.value);

  List<CallHost> hostsIn(CallCategory category) => [
    for (final host in hosts)
      if (switch (category) {
        CallCategory.all => true,
        CallCategory.pk => isInBattle(host),
        _ => host.category == category,
      })
        host,
  ];

  bool isInBattle(CallHost host) => battleRooms.contains(host.roomId);

  Future<void> callHost(
    BuildContext context,
    CallHost host,
    ChatCallType type,
  ) => startDirectCall(
    context,
    user: {
      'userId': host.userId,
      'name': host.name,
      'avatar': host.avatar,
      'countryCode': host.room['countryCode'],
      'acceptsVoiceCall': host.acceptsVoice,
      'acceptsVideoCall': host.acceptsVideo,
      'voiceCoinsPerSecond': host.voiceRate,
      'videoCoinsPerSecond': host.videoRate,
    },
    callType: type,
  );

  void openProfile(String userId) {
    if (userId.isEmpty) return;
    searchFocusNode.unfocus();
    Get.toNamed<void>(
      Routes.DISCOVER_PUBLIC_PROFILE,
      arguments: {'userId': userId},
    );
  }

  void openHostRoom(CallHost host) => joinRoom({
    'roomType': switch (host.category) {
      CallCategory.audio => 'AUDIO',
      CallCategory.live => 'LIVE_STREAM',
      _ => 'VIDEO',
    },
    'roomData': host.room,
  });

  /// Live streams, audio rooms and video rooms, most watched first.
  Future<void> fetchHosts() async {
    final request = ++_hostsRequest;
    isHostsLoading.value = true;
    final replies = await Future.wait([
      _listOf(() => _rooms.listLiveStreaming(limit: 50)),
      for (final type in const ['audio', 'video'])
        _listOf(
          () => _rooms.listActiveRooms(
            type: type,
            limit: 50,
            isShowLoader: false,
          ),
        ),
    ]);
    if (isClosed || request != _hostsRequest) return;

    const kinds = [CallCategory.live, CallCategory.audio, CallCategory.video];
    final rooms = <Map<String, dynamic>>[];
    for (var i = 0; i < kinds.length; i++) {
      final kind = kinds[i];
      final reply = replies[i];
      if (reply == null) {
        // This list failed: keep what is on screen.
        rooms.addAll(hosts.where((h) => h.category == kind).map((h) => h.room));
      } else {
        rooms.addAll(
          reply.map(
            (room) => {
              ...room,
              'type':
                  (kind == CallCategory.live
                          ? kind
                          : CallHost.categoryOf(room['type'], orElse: kind))
                      .roomType,
            },
          ),
        );
      }
    }
    final myId = _myUserId;
    final found =
        uniqueLiveRoomListings(rooms)
            .map(CallHost.fromRoom)
            .where((h) => h.roomId.isNotEmpty)
            .where((h) => h.userId.isEmpty || h.userId != myId)
            .toList()
          ..sort((a, b) => b.viewers.compareTo(a.viewers));
    hosts.assignAll(found);
    hostsFailed.value = replies.every((r) => r == null);
    isHostsLoading.value = false;
    await _findBattles(request, found);
  }

  static Future<List<Map<String, dynamic>>?> _listOf(
    Future<Map<String, dynamic>?> Function() load,
  ) async {
    try {
      final reply = await load();
      final code = reply?['statusCode'];
      if (code != 1 && code != 200 && code != 201) return null;
      var data = reply!['data'];
      if (data is Map) data = data['items'] ?? data['rooms'];
      if (data is! List) return null;
      return [
        for (final room in data)
          if (room is Map) Map<String, dynamic>.from(room),
      ];
    } catch (_) {
      return null;
    }
  }

  /// The lists say who is in a PK battle. A room without `isPkActive`, from an
  /// older server, is asked instead, a few at a time.
  Future<void> _findBattles(int request, List<CallHost> found) async {
    bool isOld() => isClosed || request != _hostsRequest;
    final inBattle = {
      for (final h in found)
        if (h.room['isPkActive'] == true) h.roomId,
    };
    final queue = [
      for (final h in found)
        if (h.room['isPkActive'] is! bool) h,
    ];
    Future<void> work() async {
      while (queue.isNotEmpty && !isOld()) {
        final host = queue.removeAt(0);
        if (inBattle.contains(host.roomId)) continue;
        try {
          final body = await _pk.getActivePk(roomId: host.pkLookupId);
          if (activeBattleIdFromRoomPk(body).isEmpty) continue;
          inBattle.add(host.roomId);
          // The reply names both rooms, which saves asking for the other one.
          final battle = (body!['data'] as Map)['battle'];
          if (battle is! Map) continue;
          final ids = {'${battle['room1Id']}', '${battle['room2Id']}'};
          inBattle.addAll(
            found.where((h) => h.ids.any(ids.contains)).map((h) => h.roomId),
          );
        } catch (_) {
          // Unknown: listed without the PK badge.
        }
      }
    }

    isCheckingBattles.value = true;
    await Future.wait([for (var i = 0; i < 4; i++) work()]);
    if (isOld()) return;
    battleRooms.assignAll(inBattle);
    isCheckingBattles.value = false;
  }

  static String get _myUserId => Get.isRegistered<UserSessionController>()
      ? Get.find<UserSessionController>().userId.trim()
      : '';

  @override
  void selectHistoryFilter(String filter) {
    // The calls of the last filter must not stay up under the new one.
    if (historyFilter.value != filter) historyItems.clear();
    super.selectHistoryFilter(filter);
  }

  @override
  void onSearchChanged(String value) {
    super.onSearchChanged(value);
    // Loading from the first letter, so "No people found" does not flash.
    if (value.trim().isNotEmpty) isSearchLoading.value = true;
  }

  void clearSearch() {
    searchFieldController.clear();
    onSearchChanged('');
    searchFocusNode.unfocus();
  }

  /// Voice and video are asked for separately: together with "all" the server
  /// also sends joined rooms, which could push the calls off the page.
  @override
  Future<void> fetchHistory({bool refresh = true}) async {
    final request = ++_request;
    final filter = historyFilter.value;
    isHistoryLoading.value = true;
    List<Map<String, dynamic>>? items;
    try {
      final replies = await Future.wait([
        for (final type in const ['voice', 'video'])
          callRepo.getHistory(filter: filter, callType: type, limit: 40),
      ]);
      if (replies.every((r) => isApiSuccess(r) && r?['data'] is List)) {
        final byId = <String, Map<String, dynamic>>{};
        for (final raw in replies.expand((r) => r!['data'] as List)) {
          if (raw is! Map) continue;
          final item = mapHistoryItem(raw);
          if (item['kind'] == 'room_join') continue;
          final id = item['id'] as String;
          byId[id.isEmpty ? '#${byId.length}' : id] = item;
        }
        items = byId.values.toList()
          ..sort((a, b) => _startOf(b).compareTo(_startOf(a)));
      }
    } catch (_) {
      // Shown as failed below.
    }
    // Another filter was picked meanwhile.
    if (isClosed || request != _request) return;
    isHistoryLoading.value = false;
    historyFailed.value = items == null;
    // A failed refresh keeps the calls that are already on screen.
    if (items == null) return;
    historyItems.assignAll(items);
    if (filter == 'all') await _updateMissed(items);
  }

  static DateTime _startOf(Map<String, dynamic> item) =>
      DateTime.tryParse('${item['startedAt']}')?.toUtc() ??
      DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

  /// Missed by this user; an unanswered call they made does not count.
  static bool isMissedByMe(Map<String, dynamic> item) =>
      item['isMissed'] == true && item['direction'] != 'outgoing';

  Future<void> _updateMissed(List<Map<String, dynamic>> items) async {
    final userId = _myUserId;
    if (userId.isEmpty) return;
    final missed = items.where(isMissedByMe).map(_startOf).toList();
    // Server times only, so a wrong phone clock cannot hide a call.
    final newest = missed.isEmpty ? 0 : missed.first.millisecondsSinceEpoch;
    try {
      final storage = LocalStorage.shared;
      final marks =
          await storage.getJsonFromStorage(kStorageCallsSeenMarks) ?? {};
      if (isClosed) return;
      final seen = marks[userId];
      // On the first run old missed calls are not news.
      if (_isHistoryOpen || seen is! int) {
        missedCount.value = 0;
        if (seen is! int || newest > seen) {
          marks[userId] = newest;
          await storage.writeJsonStorage(kStorageCallsSeenMarks, marks);
        }
        return;
      }
      missedCount.value = missed
          .where((t) => t.millisecondsSinceEpoch > seen)
          .length;
    } catch (_) {
      // Without storage there is no telling what was seen: no badge.
      missedCount.value = 0;
    }
  }
}
