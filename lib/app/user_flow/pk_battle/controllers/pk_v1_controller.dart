import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/models/v1/pk_clock_finish.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/models/v1/pk_gift_deduper.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/models/v1/pk_v1_models.dart';
import 'package:qobo_one_live/repo/economy/economy_api_utils.dart';
import 'package:qobo_one_live/repo/economy/economy_repo.dart';
import 'package:qobo_one_live/repo/pk/pk_repo.dart';
import 'package:qobo_one_live/repo/pk/pk_v1_repo.dart';
import 'package:qobo_one_live/repo/room/room_repo.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/controllers/live_broadcast_controller.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/widgets/pk_battle_duration_picker_dialog.dart';
import 'package:qobo_one_live/services/pk/pk_invitation_inbox.dart';
import 'package:qobo_one_live/services/pk/pk_live_room_bridge.dart';
import 'package:qobo_one_live/services/realtime/user_realtime_socket_service.dart';
import 'package:qobo_one_live/services/user_photo_lookup.dart';
import 'package:qobo_one_live/services/user_session_controller.dart';
import 'package:qobo_one_live/utils/logger_utils/logger_utils.dart';
import 'package:qobo_one_live/utils/ui_utils/coin_fly_overlay.dart';
import 'package:qobo_one_live/utils/ui_utils/gift_celebration_overlay.dart';
import 'package:qobo_one_live/utils/ui_utils/gift_media_utils.dart';
import 'package:qobo_one_live/utils/zego_live_id_utils.dart';

/// Which sub-screen of the PK arena is active.
enum PkArenaStage { selecting, waiting, starting, battling, finished }

/// Drives the whole host-vs-host PK Battle v1 flow: host selection → invite →
/// live battle (server-authoritative timer + score) → result.
///
/// The server is the single source of truth for timer, score and winner. This
/// controller never computes score locally; it only renders what the socket /
/// REST endpoints report.
class PkV1Controller extends GetxController {
  PkV1Controller({
    PkV1Repo? repo,
    PkRepo? legacyPkRepo,
    RoomRepo? roomRepo,
    EconomyRepo? economyRepo,
    UserSessionController? session,
  })  : _repo = repo ?? PkV1Repo(),
        _legacyPkRepo = legacyPkRepo ?? PkRepo(),
        _roomRepo = roomRepo ?? RoomRepo(),
        _economyRepo = economyRepo ?? EconomyRepo(),
        _session = session ??
            (Get.isRegistered<UserSessionController>()
                ? Get.find<UserSessionController>()
                : Get.put(UserSessionController(), permanent: true));

  final PkV1Repo _repo;
  final PkRepo _legacyPkRepo;
  final RoomRepo _roomRepo;
  final EconomyRepo _economyRepo;
  final UserSessionController _session;

  // ---- identity / context -------------------------------------------------
  String selfUserId = '';
  String selfName = '';
  String selfAvatar = '';
  String selfRoomId = '';

  /// Host of the room on screen; tells which side a viewer is watching.
  String roomHostId = '';

  // ---- reactive state -----------------------------------------------------
  final stage = PkArenaStage.selecting.obs;
  final isLoading = false.obs;

  // Host selection
  final eligibleHosts = <PkEligibleHost>[].obs;
  final searchText = ''.obs;

  // Invitations
  final outgoingInvitation = Rxn<PkInvitation>();
  final incomingInvitation = Rxn<PkInvitation>();

  // Battle
  final session = Rxn<PkSession>();
  final scoreA = 0.obs;
  final scoreB = 0.obs;
  final remainingSeconds = 0.obs;
  final lastGift = Rxn<PkGiftEvent>();
  final connectionNote = ''.obs; // e.g. "Reconnecting..."

  /// Raw server state-machine stage (`COUNTDOWN`, `BATTLE_ACTIVE`, …).
  final machineState = ''.obs;

  /// 5s pre-battle countdown from `PK_COUNTDOWN_TICK`.
  final countdownRemainingSec = 0.obs;

  /// Latest `PK_RTC_BRIDGE` payload (stream ids / tokens). Cleared on unbridge.
  final rtcBridge = Rxn<PkRtcBridgePayload>();

  /// Latest `PK_STATE_TRANSITION` (winner side available during punishment).
  final lastStateTransition = Rxn<PkStateTransition>();

  /// Per-side room audience (from `sideA`/`sideB.audienceList` only).
  final sideAAudience = <PkAudienceMember>[].obs;
  final sideBAudience = <PkAudienceMember>[].obs;

  /// Per-side top gifters (from `side*.topContributors` / score events).
  final sideATopContributors = <PkAudienceMember>[].obs;
  final sideBTopContributors = <PkAudienceMember>[].obs;

  /// Host PK-session earnings (diamonds) for the top/host cards.
  final sideADiamonds = 0.obs;
  final sideBDiamonds = 0.obs;

  /// Score when this phone opened the battle, plus the gifts it saw since.
  final sideAGifted = 0.obs;
  final sideBGifted = 0.obs;

  /// Coin-fly targets for host A / B cards on the in-room PK stage.
  final GlobalKey hostACoinFlyKey = GlobalKey(debugLabel: 'pkHostACoinFly');
  final GlobalKey hostBCoinFlyKey = GlobalKey(debugLabel: 'pkHostBCoinFly');

  // Result
  final result = Rxn<PkResult>();

  // Gift catalog for the side gift picker.
  final giftCatalog = <PkGiftCatalogItem>[].obs;
  final isLoadingGiftCatalog = false.obs;
  final isSendingGift = false.obs;

  /// Latest gifts for each side, newest first (the rows under the cameras).
  final recentGiftsA = <PkGiftEvent>[].obs;
  final recentGiftsB = <PkGiftEvent>[].obs;

  /// When true, battle UI is rendered inside the live room (not the arena route).
  final embeddedInLiveRoom = false.obs;

  /// When true, gifts are frozen (the winner is on screen). Chat stays open.
  final interactionsLocked = false.obs;

  Timer? _clockTimer;
  Timer? _resyncTimer;
  Timer? _exitAfterResultTimer;
  Timer? _outgoingWaitTimer;
  int _outgoingWaitGeneration = 0;
  bool _outgoingWaitInFlight = false;
  Duration _serverOffset = Duration.zero;
  int _giftSeq = 0;
  bool _resultHandled = false;
  bool _earlyFinishTriggered = false;

  /// True after the battle clock has shown time above the finish window.
  /// Stops a brand-new session with remaining 0 from ending immediately.
  bool _clockHasRun = false;

  /// Battles whose winner was already shown. The winner appears before the
  /// server timer ends, so the server still calls that battle active for a
  /// while; without this it would reopen and celebrate again.
  static final Set<String> _celebratedPkIds = <String>{};

  /// Battle opened through `GET /api/pk/active`. The v1 session and gift
  /// endpoints do not know it, so refresh and gifts use the older APIs.
  bool _viaActiveApi = false;
  int _activeApiMisses = 0;
  bool _finalSyncDone = false;
  bool _hostLookupDone = false;

  /// Points shown for own gifts before the server's score includes them.
  int _pendingA = 0;
  int _pendingB = 0;

  /// This room's own viewers, kept beside the lists the server sends.
  List<PkAudienceMember> _roomAudience = const [];

  /// True once this phone has read who is in its room.
  bool _roomAudienceKnown = false;

  static const _requestTimeout = Duration(seconds: 8);

  /// Longest time seen on the clock; stands in for a missing duration.
  int _longestRemaining = 0;
  int _startingTicks = 0;
  final Set<String> _refreshing = <String>{};

  /// One gift reaches us as our own send, PK_GIFT_RECEIVED and score.lastGift.
  final PkGiftDeduper _giftDeduper = PkGiftDeduper();

  UserRealtimeSocketService? get _socket =>
      Get.isRegistered<UserRealtimeSocketService>()
          ? Get.find<UserRealtimeSocketService>()
          : null;

  @override
  void onInit() {
    super.onInit();
    _hydrateSelf();
    _readArguments();
    UserRealtimeSocketService.ensureConnected();
    _socket?.addPkBattleV1Listener(_onSocketEvent);
  }

  @override
  void onClose() {
    _stopPkGiftMedia();
    _clockTimer?.cancel();
    _resyncTimer?.cancel();
    _exitAfterResultTimer?.cancel();
    _stopOutgoingWait();
    _socket?.removePkBattleV1Listener(_onSocketEvent);
    final pkId = session.value?.pkId;
    if (pkId != null && pkId.isNotEmpty) {
      _socket?.leavePkChannel(pkId);
    }
    super.onClose();
  }

  void _hydrateSelf() {
    selfUserId = _session.userId.trim();
    selfName = _session.displayName.trim();
    selfAvatar = (_session.displayPictureUrl ?? '').trim();
  }

  void _readArguments() {
    final args = Get.arguments;
    if (args is! Map) {
      _startAtSelection();
      return;
    }
    // Created from inside a live room: these are that room's arguments, and a
    // viewer has no use for the list of hosts to invite.
    if (args.containsKey('roomData')) return;
    selfRoomId = (args['roomId'] ?? args['room_id'] ?? '').toString().trim();
    if ((args['selfName'] ?? '').toString().trim().isNotEmpty) {
      selfName = args['selfName'].toString().trim();
    }
    if ((args['selfAvatar'] ?? '').toString().trim().isNotEmpty) {
      selfAvatar = args['selfAvatar'].toString().trim();
    }

    final pkId = (args['pkId'] ?? args['pk_id'] ?? '').toString().trim();
    final invitationId =
        (args['invitationId'] ?? args['invitation_id'] ?? '').toString().trim();
    final selectionOnly = args['selectionOnly'] == true ||
        args['selection_only'] == true;

    if (pkId.isNotEmpty) {
      // Deep entry straight into an existing battle (accepted / watching).
      _enterBattleByPkId(pkId);
    } else if (invitationId.isNotEmpty && !selectionOnly) {
      // Accept an incoming invitation then enter the battle.
      acceptInvitationById(invitationId);
    } else {
      _startAtSelection();
    }
  }

  /// Hydrate identity from the live room without relying on Get.arguments.
  void bindLiveRoomContext({
    required String roomId,
    String? name,
    String? avatar,
    String hostId = '',
  }) {
    // The first room can open before the profile has loaded, and the account
    // can change while this shared controller lives on.
    final signedIn = _session.userId.trim();
    if (signedIn.isNotEmpty) selfUserId = signedIn;
    roomHostId = hostId.trim();
    selfRoomId = roomId.trim();
    if ((name ?? '').trim().isNotEmpty) selfName = name!.trim();
    if ((avatar ?? '').trim().isNotEmpty) selfAvatar = avatar!.trim();
  }

  /// Clears in-room PK mode and returns the live room to normal seats.
  void clearEmbeddedBattle() {
    _stopPkGiftMedia();
    _clockTimer?.cancel();
    _resyncTimer?.cancel();
    _exitAfterResultTimer?.cancel();
    _stopOutgoingWait();
    _exitAfterResultTimer = null;
    _resultHandled = false;
    _socket?.leavePkChannel();
    session.value = null;
    result.value = null;
    outgoingInvitation.value = null;
    scoreA.value = 0;
    scoreB.value = 0;
    remainingSeconds.value = 0;
    countdownRemainingSec.value = 0;
    interactionsLocked.value = false;
    _earlyFinishTriggered = false;
    _clockHasRun = false;
    machineState.value = '';
    rtcBridge.value = null;
    lastStateTransition.value = null;
    connectionNote.value = '';
    sideAAudience.clear();
    sideBAudience.clear();
    sideATopContributors.clear();
    sideBTopContributors.clear();
    sideADiamonds.value = 0;
    sideBDiamonds.value = 0;
    _resetBattleTracking();
    embeddedInLiveRoom.value = false;
    PkLiveRoomBridge.setActive(false);
    stage.value = PkArenaStage.selecting;
  }

  /// Per-battle bookkeeping that must not leak into the next battle.
  void _resetBattleTracking() {
    _giftDeduper.reset();
    recentGiftsA.clear();
    recentGiftsB.clear();
    _viaActiveApi = false;
    _activeApiMisses = 0;
    _finalSyncDone = false;
    _hostLookupDone = false;
    _pendingA = 0;
    _pendingB = 0;
    sideAGifted.value = 0;
    sideBGifted.value = 0;
    for (final m in _missedGifts.values) {
      m.timer.cancel();
    }
    _missedGifts.clear();
    _lastGiftAt.clear();
    _roomAudience = const [];
    _roomAudienceKnown = false;
    _longestRemaining = 0;
    _startingTicks = 0;
    _clockHasRun = false;
    _serverOffset = Duration.zero;
  }

  void _startAtSelection() {
    _stopOutgoingWait();
    stage.value = PkArenaStage.selecting;
    loadEligibleHosts();
    loadGiftCatalog();
  }

  /// Temporary local-only preview of the in-room PK battle UI (no API).
  ///
  /// Used for design QA from live streaming. Call [clearEmbeddedBattle] or
  /// End PK on the overlay to dismiss.
  void loadUiPreview({
    String? selfName,
    String? selfAvatar,
    String? selfRoomId,
  }) {
    _clockTimer?.cancel();
    _resyncTimer?.cancel();
    _exitAfterResultTimer?.cancel();
    _resultHandled = false;
    _earlyFinishTriggered = false;
    _clockHasRun = false;
    interactionsLocked.value = false;

    // selfName kept for call-site API; preview always uses design-ref hosts.
    final avatarA = selfAvatar ?? this.selfAvatar;
    final roomA = (selfRoomId ?? this.selfRoomId).trim();
    assert(selfName == null || selfName is String);

    session.value = PkSession(
      pkId: 'ui_preview_${DateTime.now().millisecondsSinceEpoch}',
      status: PkSessionStatus.live,
      mode: 'ONE_VS_ONE',
      durationSec: 180,
      remainingSec: 165,
      startsAt: DateTime.now().toUtc().subtract(const Duration(seconds: 15)),
      endsAt: DateTime.now().toUtc().add(const Duration(seconds: 165)),
      serverTime: DateTime.now().toUtc(),
      currentUserSide: PkBattleSide.a,
      sideA: PkSideInfo(
        hostId: selfUserId.isEmpty ? 'preview_host_a' : selfUserId,
        // TEMP mock hosts for UI preview — matches design reference.
        displayName: 'Mike_Stream',
        avatarUrl: avatarA,
        roomId: roomA.isEmpty ? 'preview_room_a' : roomA,
        score: 215000,
        followerCount: 98000,
      ),
      sideB: const PkSideInfo(
        hostId: 'preview_host_b',
        displayName: 'Sarah_Live',
        avatarUrl: '',
        roomId: 'preview_room_b',
        score: 238000,
        followerCount: 105000,
      ),
    );
    scoreA.value = 215000;
    scoreB.value = 238000;
    sideADiamonds.value = 1200;
    sideBDiamonds.value = 980;
    remainingSeconds.value = 165;
    sideATopContributors.assignAll(const [
      PkAudienceMember(
        userId: 'g1',
        displayName: 'Alex',
        avatarUrl: '',
        points: 900,
        rank: 1,
      ),
      PkAudienceMember(
        userId: 'g2',
        displayName: 'Sam',
        avatarUrl: '',
        points: 700,
        rank: 2,
      ),
    ]);
    sideBTopContributors.assignAll(const [
      PkAudienceMember(
        userId: 'g4',
        displayName: 'Mia',
        avatarUrl: '',
        points: 1100,
        rank: 1,
      ),
      PkAudienceMember(
        userId: 'g5',
        displayName: 'Lee',
        avatarUrl: '',
        points: 500,
        rank: 2,
      ),
    ]);
    sideAAudience.assignAll(const [
      PkAudienceMember(
        userId: 'a1',
        displayName: 'ViewerA1',
        avatarUrl: '',
      ),
      PkAudienceMember(
        userId: 'a2',
        displayName: 'ViewerA2',
        avatarUrl: '',
      ),
    ]);
    sideBAudience.assignAll(const [
      PkAudienceMember(
        userId: 'b1',
        displayName: 'ViewerB1',
        avatarUrl: '',
      ),
    ]);
    stage.value = PkArenaStage.battling;
    embeddedInLiveRoom.value = true;
    PkLiveRoomBridge.setActive(true);
    _startClock();
  }

  /// Public entry used by the live room when opening the invite list again.
  void prepareHostSelection() {
    embeddedInLiveRoom.value = false;
    PkLiveRoomBridge.setActive(false);
    outgoingInvitation.value = null;
    incomingInvitation.value = null;
    result.value = null;
    _resultHandled = false;
    interactionsLocked.value = false;
    _earlyFinishTriggered = false;
    _clockHasRun = false;
    _startAtSelection();
  }

  // ========================================================================
  // Host selection + invitations
  // ========================================================================

  Future<void> loadEligibleHosts({String? search}) async {
    try {
      isLoading.value = true;
      final query = (search ?? searchText.value).trim();

      // 1) Preferred: /api/v1/pk/eligible-hosts
      final body = await _repo.getEligibleHosts(search: query);
      var hosts = _parseEligibleHosts(PkV1Repo.dataOf(body)['items'] ??
          PkV1Repo.dataOf(body)['hosts']);

      // 2) Fallback: /api/pk/search (legacy PK opponents)
      if (hosts.isEmpty && selfRoomId.isNotEmpty) {
        final legacy = await _legacyPkRepo.searchOpponents(
          roomId: selfRoomId,
          isShowLoader: false,
        );
        hosts = _hostsFromLegacySearch(legacy?['data'], query);
      }

      // 3) Fallback: /api/room/list — all active audio/video/live rooms
      if (hosts.isEmpty) {
        hosts = await _hostsFromActiveRooms(query);
      }

      // Never list our own room / self as an invite target.
      eligibleHosts.assignAll(
        hosts.where((h) {
          if (selfRoomId.isNotEmpty && h.roomId == selfRoomId) return false;
          if (selfUserId.isNotEmpty &&
              h.userId.isNotEmpty &&
              h.userId == selfUserId) {
            return false;
          }
          return h.roomId.isNotEmpty || h.userId.isNotEmpty;
        }).toList(),
      );
    } catch (e) {
      LoggerUtils.logWarning('PkV1: loadEligibleHosts failed — $e');
    } finally {
      isLoading.value = false;
    }
  }

  List<PkEligibleHost> _parseEligibleHosts(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => PkEligibleHost.fromJson(
              e.map((k, v) => MapEntry(k.toString(), v)),
            ))
        .where((h) => h.roomId.isNotEmpty || h.userId.isNotEmpty)
        .toList();
  }

  List<PkEligibleHost> _hostsFromLegacySearch(dynamic data, String query) {
    final list = <Map<String, dynamic>>[];
    if (data is List) {
      for (final item in data) {
        if (item is Map) {
          list.add(item.map((k, v) => MapEntry(k.toString(), v)));
        }
      }
    } else if (data is Map) {
      final map = data.map((k, v) => MapEntry(k.toString(), v));
      final nested = map['rooms'] ?? map['opponents'] ?? map['items'];
      if (nested is List) {
        for (final item in nested) {
          if (item is Map) {
            list.add(item.map((k, v) => MapEntry(k.toString(), v)));
          }
        }
      }
    }

    final hosts = list.map(_hostFromRoomLikeMap).toList();
    return _filterBySearch(hosts, query);
  }

  Future<List<PkEligibleHost>> _hostsFromActiveRooms(String query) async {
    final response = await _roomRepo.listActiveRooms(
      page: 1,
      limit: 40,
      isShowLoader: false,
    );
    final data = response?['data'];
    if (data is! List) return const [];

    final hosts = data
        .whereType<Map>()
        .map((e) => _hostFromRoomLikeMap(
              e.map((k, v) => MapEntry(k.toString(), v)),
            ))
        .where((h) => h.roomId.isNotEmpty)
        .toList();
    return _filterBySearch(hosts, query);
  }

  PkEligibleHost _hostFromRoomLikeMap(Map<String, dynamic> map) {
    final host = map['host'] is Map
        ? (map['host'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : <String, dynamic>{};
    final userId = _firstNonEmpty([
      map['userId'],
      map['user_id'],
      map['hostId'],
      map['host_id'],
      host['id'],
      host['userId'],
      host['user_id'],
    ]);
    final displayName = _firstNonEmpty([
      map['displayName'],
      map['display_name'],
      map['hostName'],
      map['host_name'],
      host['name'],
      map['name'],
      map['title'],
    ], fallback: 'Host');
    final avatar = _firstNonEmpty([
      map['avatarUrl'],
      map['avatar_url'],
      map['avatar'],
      map['displayPicture'],
      host['displayPicture'],
      host['avatar'],
      map['coverImage'],
      map['image'],
    ]);
    final roomId = _firstNonEmpty([
      map['roomId'],
      map['room_id'],
      map['id'],
      map['_id'],
    ]);
    final viewers = map['viewerCount'] ??
        map['viewer_count'] ??
        map['onlineCount'] ??
        map['heatScore'] ??
        map['audienceCount'] ??
        0;
    final canReceive = map['canReceivePk'] ?? map['can_receive_pk'] ?? true;
    return PkEligibleHost(
      userId: userId,
      displayName: displayName,
      avatarUrl: avatar,
      roomId: roomId,
      viewerCount: viewers is num
          ? viewers.toInt()
          : int.tryParse(viewers.toString()) ?? 0,
      status: _firstNonEmpty([map['status']], fallback: 'LIVE'),
      canReceivePk: canReceive != false && canReceive != 'false',
    );
  }

  List<PkEligibleHost> _filterBySearch(
    List<PkEligibleHost> hosts,
    String query,
  ) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return hosts;
    return hosts
        .where((h) =>
            h.displayName.toLowerCase().contains(q) ||
            h.roomId.toLowerCase().contains(q))
        .toList();
  }

  String _firstNonEmpty(List<dynamic> values, {String fallback = ''}) {
    for (final v in values) {
      final s = v?.toString().trim() ?? '';
      if (s.isNotEmpty && s.toLowerCase() != 'null') return s;
    }
    return fallback;
  }

  Future<void> loadGiftCatalog() async {
    if (isLoadingGiftCatalog.value) return;
    isLoadingGiftCatalog.value = true;
    try {
      await _loadRoomGiftCatalog();
    } catch (e) {
      LoggerUtils.logWarning('PkV1: room gift catalog failed — $e');
    }
    try {
      if (giftCatalog.isNotEmpty) return;
      final body = await _repo.getGiftCatalog();
      final data = PkV1Repo.dataOf(body);
      final raw = data['items'] ?? data['gifts'] ?? body?['data'];
      final items = _giftsFrom(raw is List ? raw : const []);
      if (items.isNotEmpty) giftCatalog.assignAll(items);
    } catch (e) {
      LoggerUtils.logWarning('PkV1: loadGiftCatalog failed — $e');
    } finally {
      isLoadingGiftCatalog.value = false;
    }
  }

  /// The catalog used to load once; a miss left "No gifts available" for the
  /// whole battle. Called when a battle opens and when the gift sheet opens.
  Future<void> ensureGiftCatalog() async {
    if (giftCatalog.isEmpty) await loadGiftCatalog();
  }

  /// The gifts live streams and rooms use. The PK list is only for when there
  /// are none.
  Future<void> _loadRoomGiftCatalog() async {
    if (!Get.isRegistered<LiveBroadcastController>()) return;
    final live = Get.find<LiveBroadcastController>();
    if (live.giftCatalog.isEmpty) await live.loadGiftCatalog();
    final gifts = _giftsFrom(live.giftCatalog);
    if (gifts.isNotEmpty) giftCatalog.assignAll(gifts);
  }

  List<PkGiftCatalogItem> _giftsFrom(List<dynamic> raw) => raw
      .whereType<Map>()
      .map(
        (e) => PkGiftCatalogItem.fromJson(
          e.map((k, v) => MapEntry(k.toString(), v)),
        ),
      )
      .where((gift) => gift.id.isNotEmpty)
      .toList();

  /// Shows duration picker, then sends invite. Cancel leaves stage unchanged.
  Future<void> inviteAfterPickingDuration(PkEligibleHost host) async {
    if (!host.canReceivePk) {
      _toast('Host is currently in another battle');
      return;
    }
    final durationSec = await PkBattleDurationPickerDialog.show(
      opponentName: host.displayName,
    );
    if (durationSec == null) return;
    await invite(host, durationSec: durationSec);
  }

  Future<void> invite(PkEligibleHost host, {int durationSec = 180}) async {
    if (!host.canReceivePk) {
      _toast('Host is currently in another battle');
      return;
    }

    // Prefer v1 invitation API when we have a target user id.
    if (host.userId.isNotEmpty) {
      final body = await _repo.sendInvitation(
        targetUserId: host.userId,
        durationSec: durationSec,
      );
      if (PkV1Repo.isSuccess(body)) {
        final data = pkInvitationFields(PkV1Repo.dataOf(body));
        outgoingInvitation.value = PkInvitation.fromJson({
          ...data,
          'toUserId': data['toUserId'] ?? host.userId,
          'toUserName': host.displayName,
          'toUserAvatar': host.avatarUrl,
          'toRoomId': host.roomId,
        });
        stage.value = PkArenaStage.waiting;
        _watchOutgoingAcceptance();
        return;
      }
      // If v1 is not deployed yet, fall through to legacy room challenge.
      LoggerUtils.logWarning(
        'PkV1: sendInvitation failed — ${PkV1Repo.messageOf(body)}',
      );
    }

    // Legacy: POST /api/pk/send-request with target_room_id.
    if (selfRoomId.isEmpty || host.roomId.isEmpty) {
      _toast('Could not send invitation');
      return;
    }
    final legacy = await _legacyPkRepo.sendPkRequest(
      roomId: selfRoomId,
      targetRoomId: host.roomId,
      duration: durationSec,
    );
    final ok = legacy != null &&
        (legacy['success'] == true ||
            legacy['statusCode'] == 1 ||
            legacy['statusCode'] == 201);
    if (!ok) {
      _toast(legacy?['message']?.toString().isNotEmpty == true
          ? legacy!['message'].toString()
          : 'Could not send invitation');
      return;
    }
    final data = legacy['data'] is Map
        ? (legacy['data'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : <String, dynamic>{};
    outgoingInvitation.value = PkInvitation.fromJson({
      ...pkInvitationFields(data),
      'invitationId': data['invitationId'] ??
          data['invitation_id'] ??
          data['request_id'] ??
          data['requestId'] ??
          data['id'] ??
          '',
      'toUserId': host.userId,
      'toUserName': host.displayName,
      'toUserAvatar': host.avatarUrl,
      'toRoomId': host.roomId,
      'durationSec': durationSec,
      'status': data['status'] ?? 'PENDING',
    });
    stage.value = PkArenaStage.waiting;
    _watchOutgoingAcceptance();
  }

  /// The waiting screen used to move on only when a socket accept arrived.
  /// That event is missed when the socket is down, so poll the invitation.
  void _watchOutgoingAcceptance() {
    final generation = ++_outgoingWaitGeneration;
    _outgoingWaitTimer?.cancel();
    _outgoingWaitTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      unawaited(_pollOutgoingAcceptance(generation));
    });
    unawaited(_pollOutgoingAcceptance(generation));
  }

  void _stopOutgoingWait() {
    _outgoingWaitGeneration++;
    _outgoingWaitTimer?.cancel();
    _outgoingWaitTimer = null;
  }

  Future<void> _pollOutgoingAcceptance(int generation) async {
    if (generation != _outgoingWaitGeneration) return;
    if (stage.value != PkArenaStage.waiting || _outgoingWaitInFlight) return;
    final invitation = outgoingInvitation.value;
    final invitationId = invitation?.invitationId.trim() ?? '';

    _outgoingWaitInFlight = true;
    try {
      if (invitationId.isNotEmpty) {
        final body = await _repo.getInvitations(
          type: 'outgoing',
          isShowLoader: false,
        );
        if (generation != _outgoingWaitGeneration ||
            stage.value != PkArenaStage.waiting) {
          return;
        }
        final decision = outgoingInvitationWaitDecision(
          invitationId: invitationId,
          body: body,
        );
        LoggerUtils.logInfo(
          'PkV1: waiting invite=$invitationId '
          'decision=${decision.action.name} pk=${decision.pkId}',
        );
        switch (decision.action) {
          case PkOutgoingWaitAction.keepWaiting:
            break;
          case PkOutgoingWaitAction.declined:
            _toast('Host declined the PK');
            outgoingInvitation.value = null;
            _startAtSelection();
            return;
          case PkOutgoingWaitAction.timedOut:
            _toast('PK invitation timed out');
            outgoingInvitation.value = null;
            _startAtSelection();
            return;
          case PkOutgoingWaitAction.startBattle:
            if (await _enterLiveSession(
              decision.pkId,
              generation: generation,
            )) {
              return;
            }
            break;
        }
      }

      await _enterActiveRoomBattle(generation);
    } catch (e) {
      LoggerUtils.logWarning('PkV1: outgoing accept poll failed — $e');
    } finally {
      _outgoingWaitInFlight = false;
    }
  }

  /// Opens the battle when [pkId] is a live v1 session. A miss stays on waiting.
  Future<bool> _enterLiveSession(
    String pkId, {
    required int generation,
  }) async {
    final id = pkId.trim();
    if (id.isEmpty) return false;
    final body = await _repo.getSession(pkId: id);
    if (generation != _outgoingWaitGeneration ||
        stage.value != PkArenaStage.waiting) {
      return false;
    }
    if (!PkV1Repo.isSuccess(body)) return false;
    final session = PkSession.fromJson(PkV1Repo.dataOf(body));
    if (session.pkId.isEmpty) return false;
    if (session.status == PkSessionStatus.ended ||
        session.status == PkSessionStatus.cancelled ||
        session.status == PkSessionStatus.expired ||
        session.status == PkSessionStatus.idle) {
      return false;
    }
    _stopOutgoingWait();
    LoggerUtils.logInfo('PkV1: opponent accepted, opening session $id');
    _applySession(session);
    return true;
  }

  /// `GET /api/pk/active` is the fallback when the socket accept never arrives.
  Future<bool> _enterActiveRoomBattle(int generation) async {
    final roomId = selfRoomId.trim();
    if (roomId.isEmpty) return false;
    final body = await _legacyPkRepo.getActivePk(
      roomId: roomId,
      isShowLoader: false,
    );
    if (generation != _outgoingWaitGeneration ||
        stage.value != PkArenaStage.waiting) {
      return false;
    }
    final battleId = activeBattleIdFromRoomPk(body);
    if (battleId.isEmpty || body == null) return false;
    // The last battle can still be active on the server for a few seconds.
    if (_celebratedPkIds.contains(battleId)) return false;
    if (await _enterLiveSession(battleId, generation: generation)) return true;
    if (generation != _outgoingWaitGeneration ||
        stage.value != PkArenaStage.waiting) {
      return false;
    }
    final invite = outgoingInvitation.value;
    final session = PkSession.fromJson(
      legacyBattleAsSession(
        body: body,
        selfRoomId: roomId,
        selfName: selfName,
        selfAvatar: selfAvatar,
        opponentName: invite?.toUserName ?? '',
        opponentAvatar: invite?.toUserAvatar ?? '',
      ),
    );
    if (session.pkId.isEmpty) return false;
    _stopOutgoingWait();
    LoggerUtils.logInfo('PkV1: opponent accepted, opening battle ${session.pkId}');
    _applySession(session, viaActiveApi: true);
    return true;
  }

  Future<void> cancelOutgoing() async {
    final inv = outgoingInvitation.value;
    if (inv == null) {
      _startAtSelection();
      return;
    }
    await _repo.cancelInvitation(invitationId: inv.invitationId);
    outgoingInvitation.value = null;
    _startAtSelection();
  }

  Future<void> acceptInvitationById(String invitationId) async {
    stage.value = PkArenaStage.starting;
    final body = await _repo.acceptInvitation(invitationId: invitationId);
    if (!PkV1Repo.isSuccess(body)) {
      _toast(PkV1Repo.messageOf(body).isNotEmpty
          ? PkV1Repo.messageOf(body)
          : 'Could not accept invitation');
      _startAtSelection();
      return;
    }
    final data = PkV1Repo.dataOf(body);
    final pkSession = PkSession.fromJson(data);
    _applySession(pkSession);
    incomingInvitation.value = null;
  }

  Future<void> rejectInvitationById(String invitationId) async {
    await _repo.rejectInvitation(invitationId: invitationId);
    incomingInvitation.value = null;
  }

  // ========================================================================
  // Battle lifecycle
  // ========================================================================

  Future<void> _enterBattleByPkId(String pkId) async {
    stage.value = PkArenaStage.starting;
    await refreshSession(pkId);
  }

  /// Viewer entry: shows a PK the room's host is already in.
  ///
  /// Audiences never get the invite or accept events, so the live room finds
  /// the battle through the API and opens it here. Only a running battle is
  /// shown; an ended one returns false so no old result pops up on join.
  ///
  /// [activeBody] is the `GET /api/pk/active` reply that named the battle. It
  /// opens the battle when the server does not give this viewer the session.
  Future<bool> watchRoomBattle(
    String pkId, {
    Map<String, dynamic>? activeBody,
  }) async {
    final id = pkId.trim();
    if (id.isEmpty) return false;
    final current = session.value?.pkId ?? '';
    if (current == id && embeddedInLiveRoom.value) return true;
    if (_celebratedPkIds.contains(id)) return false;
    final (found, refused) = await _lookUpSession(id);
    if (isClosed || _celebratedPkIds.contains(id)) return false;
    if (session.value?.pkId == id && embeddedInLiveRoom.value) return true;
    // No reply at all is a slow network: the next lookup tries again.
    if (found == null && !refused) return false;
    final pkSession = found ?? _sessionFromActive(activeBody);
    if (pkSession == null || _alreadyOver(pkSession)) return false;
    switch (pkSession.status) {
      case PkSessionStatus.ended:
      case PkSessionStatus.cancelled:
      case PkSessionStatus.expired:
      case PkSessionStatus.idle:
      case PkSessionStatus.pending:
      case PkSessionStatus.matching:
      // The fight is over; only the punishment round is still running.
      case PkSessionStatus.punishmentRound:
        return false;
      default:
        break;
    }
    LoggerUtils.logInfo('PkV1: viewer joined running PK ${pkSession.pkId}');
    _applySession(pkSession, viaActiveApi: found == null);
    return true;
  }

  PkSession? _sessionFromActive(Map<String, dynamic>? body) {
    if (body == null) return null;
    final s = PkSession.fromJson(
      legacyBattleAsSession(
        body: body,
        selfRoomId: selfRoomId,
        selfName: selfName,
        selfAvatar: selfAvatar,
      ),
    );
    return s.pkId.isEmpty ? null : s;
  }

  /// A battle whose time is up but that the server has not closed yet. Opened,
  /// it would sit at 00:00 with no winner.
  bool _alreadyOver(PkSession s) {
    final endsAt = s.endsAt;
    if (!_isRunning(s.status) || s.remainingSec > 0 || endsAt == null) {
      return false;
    }
    return !endsAt.isAfter(s.serverTime ?? DateTime.now().toUtc());
  }

  Future<void> refreshSession(String pkId) async {
    final id = pkId.trim();
    if (id.isEmpty || _celebratedPkIds.contains(id)) return;
    if (!_refreshing.add(id)) return;
    try {
      final onScreen = session.value?.pkId == id;
      if (onScreen && _viaActiveApi) {
        await _refreshFromActiveApi(id);
        return;
      }
      // Opening a battle must survive a slow network; a refresh just waits for
      // the next tick.
      for (var attempt = 0; attempt < (onScreen ? 1 : 3); attempt++) {
        if (attempt > 0) await Future<void>.delayed(const Duration(seconds: 1));
        final (fresh, refused) = await _lookUpSession(id);
        if (isClosed) return;
        // The battle was closed or replaced while the request was running.
        if (onScreen && session.value?.pkId != id) return;
        if (fresh != null) {
          _applySession(fresh);
          return;
        }
        if (refused) break;
      }
      // A failed refresh used to freeze the battle as finished with no winner.
      // The clock on screen keeps running and still reveals the winner.
      if (onScreen) return;
      if (await _openFromActiveApi(id)) return;
      await _loadResult(id);
    } finally {
      _refreshing.remove(id);
    }
  }

  /// The session, and whether the server answered but would not give it.
  Future<(PkSession?, bool refused)> _lookUpSession(String pkId) async {
    try {
      final body = await _repo
          .getSession(pkId: pkId)
          .timeout(_requestTimeout, onTimeout: () => null);
      if (body == null) return (null, false);
      if (!PkV1Repo.isSuccess(body)) return (null, true);
      final fresh = PkSession.fromJson(PkV1Repo.dataOf(body));
      return fresh.pkId.isEmpty ? (null, true) : (fresh, false);
    } catch (e) {
      LoggerUtils.logWarning('PkV1: getSession failed — $e');
      return (null, false);
    }
  }

  /// Opens [pkId] from the room's active battle when the session API has none.
  Future<bool> _openFromActiveApi(String pkId) async {
    if (selfRoomId.isEmpty) return false;
    try {
      final body = await _legacyPkRepo
          .getActivePk(roomId: selfRoomId, isShowLoader: false)
          .timeout(_requestTimeout, onTimeout: () => null);
      if (isClosed || activeBattleIdFromRoomPk(body) != pkId) return false;
      final s = _sessionFromActive(body);
      if (s == null || _alreadyOver(s)) return false;
      _applySession(s, viaActiveApi: true);
      return true;
    } catch (e) {
      LoggerUtils.logWarning('PkV1: active PK lookup failed — $e');
      return false;
    }
  }

  Future<void> _refreshFromActiveApi(String pkId) async {
    final current = session.value;
    if (current == null || selfRoomId.isEmpty) return;
    try {
      final body = await _legacyPkRepo
          .getActivePk(roomId: selfRoomId, isShowLoader: false)
          .timeout(_requestTimeout, onTimeout: () => null);
      if (isClosed || session.value?.pkId != pkId || body == null) return;
      if (activeBattleIdFromRoomPk(body) != pkId) {
        // The server closed the battle and its end message was missed. Two in
        // a row, so one odd reply does not end a running fight.
        if (PkV1Repo.isSuccess(body) && ++_activeApiMisses >= 2) {
          await _loadResult(pkId);
        }
        return;
      }
      _activeApiMisses = 0;
      _applySession(
        PkSession.fromJson(
          legacyBattleAsSession(
            body: body,
            selfRoomId: selfRoomId,
            selfName: current.sideA.displayName,
            selfAvatar: current.sideA.avatarUrl,
            opponentName: current.sideB.displayName,
            opponentAvatar: current.sideB.avatarUrl,
          ),
        ),
        viaActiveApi: true,
      );
    } catch (e) {
      LoggerUtils.logWarning('PkV1: active PK refresh failed — $e');
    }
  }

  @visibleForTesting
  void applySessionForTest(PkSession s) => _applySession(s);

  @visibleForTesting
  void socketEventForTest(String event, Map<String, dynamic> data) =>
      _onSocketEvent(event, data);

  void _applySession(PkSession s, {bool viaActiveApi = false}) {
    if (s.pkId.isEmpty || _celebratedPkIds.contains(s.pkId)) return;
    final previous = session.value;
    final sameBattle = previous?.pkId == s.pkId;
    if (_resultHandled || _earlyFinishTriggered) {
      if (sameBattle) return;
      // A rematch started while the last winner was still on screen.
      clearEmbeddedBattle();
    }
    if (!sameBattle) {
      _resetBattleTracking();
      interactionsLocked.value = false;
      unawaited(ensureGiftCatalog());
    }
    _viaActiveApi = viaActiveApi;

    session.value = sameBattle ? _keepKnownHosts(s, previous!) : s;
    if (sameBattle) {
      _raiseScore(PkBattleSide.a, s.sideA.score);
      _raiseScore(PkBattleSide.b, s.sideB.score);
    } else {
      scoreA.value = s.sideA.score;
      scoreB.value = s.sideB.score;
      sideAGifted.value = s.sideA.score;
      sideBGifted.value = s.sideB.score;
    }
    final coinsA = s.sideA.earnings > 0 ? s.sideA.earnings : s.sideA.diamonds;
    final coinsB = s.sideB.earnings > 0 ? s.sideB.earnings : s.sideB.diamonds;
    if (!sameBattle) {
      sideADiamonds.value = 0;
      sideBDiamonds.value = 0;
    }
    _setCoins(PkBattleSide.a, coinsA);
    _setCoins(PkBattleSide.b, coinsB);
    machineState.value = s.status.name;
    outgoingInvitation.value = null;
    _applyAudiencesFromSession(s, keepWhenEmpty: sameBattle);

    if (!sameBattle) {
      _socket?.joinPkChannel(s.pkId);
      // The score messages go to the room, which a live viewer may not have
      // joined: live streams join their own live channel instead.
      if (selfRoomId.isNotEmpty) _socket?.joinPkChannel(selfRoomId);
    }
    unawaited(_fillMissingHosts());

    if (s.status == PkSessionStatus.ended ||
        s.status == PkSessionStatus.cancelled ||
        s.status == PkSessionStatus.expired ||
        s.status == PkSessionStatus.idle) {
      unawaited(_loadResult(s.pkId));
      return;
    }

    _syncClock(s, previousEndsAt: sameBattle ? previous?.endsAt : null);

    // Map server state machine → existing arena stages (no UI rewrite).
    switch (s.status) {
      case PkSessionStatus.countdown:
      case PkSessionStatus.starting:
      case PkSessionStatus.accepted:
        // A late reply must not send a running battle back to the countdown.
        if (!sameBattle || stage.value != PkArenaStage.battling) {
          stage.value = PkArenaStage.starting;
        }
        break;
      case PkSessionStatus.matching:
      case PkSessionStatus.pending:
        stage.value = PkArenaStage.waiting;
        break;
      case PkSessionStatus.punishmentRound:
      case PkSessionStatus.battleActive:
      case PkSessionStatus.live:
      default:
        stage.value = PkArenaStage.battling;
        break;
    }

    connectionNote.value = '';
    _startClock();
    _startResync();
    _enterEmbeddedLiveRoomMode();
    _ensurePkHostVideoPublishing();
    if (s.status == PkSessionStatus.punishmentRound) {
      _beginEarlyFinish();
      return;
    }
    _recomputeRemaining(tick: false);
  }

  /// Replies from the older API can leave out hosts we already looked up.
  PkSession _keepKnownHosts(PkSession fresh, PkSession known) {
    PkSideInfo merge(PkSideInfo a, PkSideInfo b) =>
        a.hostId.isNotEmpty || b.hostId.isEmpty || a.roomId != b.roomId
        ? a
        : _withHost(a, b.hostId, b.displayName, b.avatarUrl);
    return fresh.withSides(
      merge(fresh.sideA, known.sideA),
      merge(fresh.sideB, known.sideB),
    );
  }

  PkSideInfo _withHost(PkSideInfo s, String id, String name, String avatar) =>
      PkSideInfo(
        hostId: id,
        displayName: s.displayName.isEmpty || s.displayName == 'Host'
            ? name
            : s.displayName,
        avatarUrl: s.avatarUrl.isEmpty ? avatar : s.avatarUrl,
        roomId: s.roomId,
        score: s.score,
        followerCount: s.followerCount,
        diamonds: s.diamonds,
        earnings: s.earnings,
        frameUrl: s.frameUrl,
        audience: s.audience,
        topContributors: s.topContributors,
      );

  /// Without a host id that host's camera cannot play and cannot be gifted, so
  /// find who is live in that room.
  Future<void> _fillMissingHosts() async {
    final s = session.value;
    if (s == null || _hostLookupDone || s.pkId.startsWith('ui_preview_')) {
      return;
    }
    if (s.sideA.hostId.isNotEmpty && s.sideB.hostId.isNotEmpty) return;
    _hostLookupDone = true;
    var hosts = const <PkEligibleHost>[];
    try {
      hosts = await _hostsFromActiveRooms('').timeout(_requestTimeout);
      final streams = await _roomRepo
          .listLiveStreaming(limit: 50)
          .timeout(_requestTimeout, onTimeout: () => null);
      final data = streams?['data'];
      final items = data is Map ? data['items'] : data;
      if (items is List) {
        hosts = [
          ...hosts,
          for (final item in items.whereType<Map>())
            _hostFromRoomLikeMap(
              item.map((k, v) => MapEntry(k.toString(), v)),
            ),
        ];
      }
    } catch (e) {
      LoggerUtils.logWarning('PkV1: host lookup failed — $e');
    }
    final now = session.value;
    if (isClosed || now == null || now.pkId != s.pkId) return;
    PkSideInfo fill(PkSideInfo side) {
      if (side.hostId.isNotEmpty) return side;
      if (side.roomId == selfRoomId && roomHostId.isNotEmpty) {
        return _withHost(side, roomHostId, selfName, selfAvatar);
      }
      final host = hosts.firstWhereOrNull(
        (h) => h.roomId == side.roomId && h.userId.isNotEmpty,
      );
      return host == null
          ? side
          : _withHost(side, host.userId, host.displayName, host.avatarUrl);
    }

    session.value = now.withSides(fill(now.sideA), fill(now.sideB));
  }

  /// Applies a score from the server. Scores only grow, so an older reply never
  /// pulls the bar back; points shown early for own gifts are settled here.
  void _raiseScore(PkBattleSide side, int fromServer) {
    final isA = side == PkBattleSide.a;
    final shown = isA ? scoreA : scoreB;
    final confirmed = shown.value - (isA ? _pendingA : _pendingB);
    if (fromServer <= confirmed) return;
    _expectGift(side, fromServer - confirmed);
    if (isA) {
      _pendingA = 0;
    } else {
      _pendingB = 0;
    }
    shown.value = fromServer;
  }

  /// Applies a host's coins from the server. Like the score they only grow, so
  /// an older reply never takes coins back.
  void _setCoins(PkBattleSide side, int coins) {
    final shown = side == PkBattleSide.b ? sideBDiamonds : sideADiamonds;
    if (coins > shown.value) shown.value = coins;
  }

  /// Coins gifted to [side] in this battle: the most any source knows of.
  ///
  /// The server's coins and score come late, or not at all on some phones, so
  /// the gifts seen on this phone count too.
  int coinsOf(PkBattleSide side) {
    final isB = side == PkBattleSide.b;
    return math.max(
      (isB ? sideBDiamonds : sideADiamonds).value,
      math.max(
        (isB ? scoreB : scoreA).value,
        (isB ? sideBGifted : sideAGifted).value,
      ),
    );
  }

  /// Fires when [coinsOf] may have changed.
  List<RxInt> get coinSources => [
    scoreA,
    scoreB,
    sideADiamonds,
    sideBDiamonds,
    sideAGifted,
    sideBGifted,
  ];

  /// When the newest gift to each side was shown, also per sender.
  final _lastGiftAt = <String, DateTime>{};

  /// Score rises whose gift has not been shown yet.
  final _missedGifts =
      <PkBattleSide, ({Timer timer, int points, Map<String, int> fans})>{};

  /// The score of [side] rose, so somebody sent a gift. Its own message can miss
  /// this phone, most often one from the other room; it is then shown from the
  /// score, so that no gift stays unseen.
  void _expectGift(PkBattleSide side, int points) {
    final s = session.value;
    if (s == null || stage.value != PkArenaStage.battling) return;
    final waiting = _missedGifts[side];
    if (waiting != null) {
      _missedGifts[side] = (
        timer: waiting.timer,
        points: waiting.points + points,
        fans: waiting.fans,
      );
      return;
    }
    // The fans' points are still the old ones here.
    _missedGifts[side] = (
      timer: Timer(const Duration(seconds: 3), () => _showMissedGift(side)),
      points: points,
      fans: {
        for (final m in _fansOf(side))
          ZegoLiveIdUtils.sanitizeUserId(m.userId): m.points,
      },
    );
  }

  List<PkAudienceMember> _fansOf(PkBattleSide side) =>
      side == PkBattleSide.b ? sideBTopContributors : sideATopContributors;

  void _showMissedGift(PkBattleSide side) {
    final missed = _missedGifts.remove(side);
    final s = session.value;
    if (missed == null || s == null || isClosed || _resultHandled) return;
    void show(int points, [PkAudienceMember? sender]) {
      _showGiftRow(
        PkGiftEvent(
          pkId: s.pkId,
          targetSide: side,
          giftId: '',
          giftName: 'Gift',
          iconUrl: '',
          animationUrl: '',
          soundUrl: '',
          quantity: 1,
          pkPoints: points,
          senderId: sender?.userId ?? '',
          senderName: sender?.displayName ?? '',
          senderAvatar: sender?.avatarUrl ?? '',
        ),
      );
      _playPkHostCoinFly(side: side, earnedAmount: points);
    }

    var named = false;
    for (final m in _fansOf(side).toList()) {
      final points =
          m.points -
          (missed.fans[ZegoLiveIdUtils.sanitizeUserId(m.userId)] ?? 0);
      // More than the rise: an old total this phone had not seen before.
      if (points <= 0 || points > missed.points) continue;
      named = true;
      if (!_shownLately(side, m.userId)) show(points, m);
    }
    if (!named && !_shownLately(side)) show(missed.points);
  }

  String _giftAtKey(PkBattleSide side, String senderId) =>
      senderId.isEmpty
      ? side.name
      : '${side.name}|${ZegoLiveIdUtils.sanitizeUserId(senderId)}';

  /// Whether a gift to [side], from [senderId] when given, was just shown. The
  /// score can come well after its gift.
  bool _shownLately(PkBattleSide side, [String senderId = '']) {
    final at = _lastGiftAt[_giftAtKey(side, senderId)];
    return at != null &&
        DateTime.now().difference(at) < const Duration(seconds: 12);
  }

  bool _isRunning(PkSessionStatus status) =>
      status == PkSessionStatus.battleActive ||
      status == PkSessionStatus.live ||
      status == PkSessionStatus.unknown;

  /// Lines this phone's clock up with the server's.
  void _syncClock(PkSession s, {DateTime? previousEndsAt}) {
    final now = DateTime.now().toUtc();
    final serverTime = s.serverTime;
    var endsAt = s.endsAt ?? previousEndsAt;
    if (endsAt == null && s.startsAt != null && s.durationSec > 0) {
      endsAt = s.startsAt!.add(Duration(seconds: s.durationSec));
    }
    if (serverTime != null) {
      _serverOffset = serverTime.difference(now);
    } else if (s.endsAt != null &&
        s.remainingSec > 0 &&
        _isRunning(s.status)) {
      // No server time: a phone with a wrong clock would otherwise reveal the
      // winner far too early or never.
      _serverOffset = s.endsAt!
          .subtract(Duration(seconds: s.remainingSec))
          .difference(now);
    }
    if (endsAt != null && endsAt != s.endsAt) {
      session.value = s.withClock(endsAt: endsAt);
    }
    if (endsAt == null) {
      if (s.remainingSec > 0) {
        remainingSeconds.value = s.remainingSec;
      } else if (!_clockHasRun && _isRunning(s.status) && s.durationSec > 0) {
        remainingSeconds.value = s.durationSec;
      }
    }
  }

  void _ensurePkHostVideoPublishing() {
    if (!Get.isRegistered<LiveBroadcastController>()) return;
    try {
      Get.find<LiveBroadcastController>().ensurePkHostVideoReady();
    } catch (_) {}
  }

  bool _idsMatch(String left, String right) {
    final a = left.trim();
    final b = right.trim();
    if (a.isEmpty || b.isEmpty) return false;
    return a == b ||
        ZegoLiveIdUtils.sanitizeUserId(a) ==
            ZegoLiveIdUtils.sanitizeUserId(b);
  }

  /// One of the two fighting hosts. A viewer is never one, so they see
  /// themselves among the fans.
  bool _isPkSideHost(String userId, PkSession? s) =>
      _idsMatch(userId, roomHostId) ||
      (s != null &&
          (_idsMatch(userId, s.sideA.hostId) ||
              _idsMatch(userId, s.sideB.hostId)));

  List<PkAudienceMember> _filterAudienceMembers(
    List<PkAudienceMember> members,
  ) {
    final s = session.value;
    final seen = <String>{};
    _queuePhotoLookup();
    return [
      for (final m in members)
        if (m.userId.isNotEmpty &&
            !_isPkSideHost(m.userId, s) &&
            seen.add(ZegoLiveIdUtils.sanitizeUserId(m.userId)))
          _withPhoto(m),
    ];
  }

  List<RxList<PkAudienceMember>> get _peopleLists => [
    sideATopContributors,
    sideBTopContributors,
    sideAAudience,
    sideBAudience,
  ];

  /// [m] with [other], then the looked-up profile, filling what is missing.
  PkAudienceMember _withPhoto(PkAudienceMember m, [PkAudienceMember? other]) {
    final photo = UserPhotoLookup.instance.cached(m.userId);
    String pick(String own, String? a, String? b) => own.isNotEmpty
        ? own
        : (a ?? '').isNotEmpty
        ? a!
        : (b ?? '');
    final named = m.displayName.isNotEmpty && m.displayName != 'Viewer';
    final name = pick(
      named ? m.displayName : '',
      other?.displayName == 'Viewer' ? '' : other?.displayName,
      photo?.name,
    );
    return PkAudienceMember(
      userId: m.userId,
      displayName: name.isEmpty ? 'Viewer' : name,
      avatarUrl: pick(m.avatarUrl, other?.avatarUrl, photo?.avatarUrl),
      frameUrl: pick(m.frameUrl, other?.frameUrl, photo?.frameUrl),
      points: m.points,
      rank: m.rank,
    );
  }

  bool _photoLookupQueued = false;

  /// Fetches photos for people the server or Zego named without one.
  void _queuePhotoLookup() {
    if (_photoLookupQueued) return;
    _photoLookupQueued = true;
    scheduleMicrotask(() async {
      _photoLookupQueued = false;
      final pkId = session.value?.pkId ?? '';
      if (isClosed || pkId.isEmpty || pkId.startsWith('ui_preview_')) return;
      final photos = UserPhotoLookup.instance;
      final missing = <String>{
        for (final list in _peopleLists)
          for (final m in list)
            if (m.avatarUrl.isEmpty && photos.cached(m.userId) == null)
              m.userId,
      };
      if (missing.isEmpty) return;
      final found = await photos.load(missing.take(40));
      if (!found || isClosed || session.value?.pkId != pkId) return;
      for (final list in _peopleLists) {
        if (list.isNotEmpty) list.assignAll(list.map(_withPhoto).toList());
      }
    });
  }

  void _applyAudiencesFromSession(PkSession s, {required bool keepWhenEmpty}) {
    // Replies without these lists used to wipe the viewers and top gifters
    // already on screen every few seconds.
    void assign(RxList<PkAudienceMember> list, List<PkAudienceMember> fresh) {
      if (fresh.isEmpty && keepWhenEmpty) return;
      list.assignAll(_filterAudienceMembers(fresh));
    }

    assign(sideAAudience, s.sideA.audience);
    assign(sideBAudience, s.sideB.audience);
    assign(sideATopContributors, s.sideA.topContributors);
    assign(sideBTopContributors, s.sideB.topContributors);
    _mergeRoomAudience();
  }

  /// This room's side shows exactly who is in this room. The server's list also
  /// names people who left or never came, so it only fills in photos and names.
  void _mergeRoomAudience() {
    if (session.value == null || !_roomAudienceKnown) return;
    final own = isSelfSideA ? sideAAudience : sideBAudience;
    final other = isSelfSideA ? sideBAudience : sideAAudience;
    final room = _filterAudienceMembers(_roomAudience);
    bool here(PkAudienceMember m) =>
        room.any((r) => _idsMatch(r.userId, m.userId));
    own.assignAll([
      for (final known in own)
        if (here(known))
          _withPhoto(
            known,
            room.firstWhere((m) => _idsMatch(m.userId, known.userId)),
          ),
      for (final m in room)
        if (!own.any((known) => _idsMatch(known.userId, m.userId))) m,
    ]);
    // Nobody watches from both rooms.
    if (other.any(here)) other.assignAll(other.where((m) => !here(m)).toList());
  }

  /// Push the current live room's audience onto the local host's PK side.
  ///
  /// Opponent-room audience must come from the PK session / socket payload —
  /// this room only knows its own viewers.
  ///
  /// [connected] says an empty list really means an empty room. A list that was
  /// not read yet is empty too.
  void syncLocalRoomAudience(
    List<PkAudienceMember> members, {
    bool connected = false,
  }) {
    if (session.value == null) return;
    _roomAudience = members;
    if (members.isNotEmpty || connected) _roomAudienceKnown = true;
    _mergeRoomAudience();
  }

  List<PkAudienceMember> audienceForSide(PkBattleSide side) {
    switch (side) {
      case PkBattleSide.a:
        return sideAAudience.toList();
      case PkBattleSide.b:
        return sideBAudience.toList();
      default:
        return const [];
    }
  }

  /// Converts the current live room into PK UI and closes the selection arena.
  void _enterEmbeddedLiveRoomMode() {
    embeddedInLiveRoom.value = true;
    PkLiveRoomBridge.setActive(true);
    // Pop the host-selection arena so the live room (with PK overlay) is visible.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        if (Get.currentRoute.contains('pk-v1-arena') &&
            (Get.key.currentState?.canPop() ?? false)) {
          Get.back();
        }
      } catch (_) {}
    });
  }

  void _startClock() {
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _recomputeRemaining();
    });
  }

  void _startResync() {
    _resyncTimer?.cancel();
    // Periodic authoritative resync in case a socket event was missed. The
    // countdown checks faster: a missed "battle started" left the phone in the
    // starting stage, where the winner never shows early.
    var seconds = 0;
    _resyncTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final pkId = session.value?.pkId;
      if (pkId == null || pkId.startsWith('ui_preview_')) return;
      seconds++;
      final starting = stage.value == PkArenaStage.starting;
      if (!starting && stage.value != PkArenaStage.battling) return;
      if (seconds % (starting ? 2 : 5) == 0) unawaited(refreshSession(pkId));
    });
  }

  /// Battle length, worked out when the server does not send it.
  int get battleDurationSec {
    final s = session.value;
    if (s == null) return 0;
    if (s.durationSec > 0) return s.durationSec;
    final startsAt = s.startsAt;
    final endsAt = s.endsAt;
    if (startsAt != null && endsAt != null && endsAt.isAfter(startsAt)) {
      return endsAt.difference(startsAt).inSeconds;
    }
    return (_longestRemaining / 60).ceil() * 60;
  }

  /// Seconds before 00:00 at which this battle's winner shows.
  int get winnerRevealLeadSec => pkWinnerRevealLeadSec(battleDurationSec);

  void _recomputeRemaining({bool tick = true}) {
    final endsAt = session.value?.endsAt;
    if (endsAt == null) {
      // Fall back to the reported remainingSec, decrementing locally.
      if (tick && remainingSeconds.value > 0) {
        remainingSeconds.value = remainingSeconds.value - 1;
      }
    } else {
      final serverNow = DateTime.now().toUtc().add(_serverOffset);
      final remaining = endsAt.difference(serverNow).inSeconds;
      remainingSeconds.value = remaining > 0 ? remaining : 0;
    }

    if (remainingSeconds.value > 0) {
      _clockHasRun = true;
      _longestRemaining = math.max(_longestRemaining, remainingSeconds.value);
    }
    if (tick && stage.value == PkArenaStage.starting) _promoteWhenStarted();

    // Latest scores just before the reveal, so every phone names one winner.
    final pkId = session.value?.pkId ?? '';
    if (tick &&
        stage.value == PkArenaStage.battling &&
        !_finalSyncDone &&
        remainingSeconds.value <= winnerRevealLeadSec + 3 &&
        !pkId.startsWith('ui_preview_')) {
      _finalSyncDone = true;
      unawaited(refreshSession(pkId));
    }

    // Only a running battle ends by clock. In the starting stage the clock can
    // be the 5 s countdown, and the resync above moves it on.
    if (pkBattleClockShouldFinish(
      battleOnScreen: stage.value == PkArenaStage.battling,
      remainingSeconds: remainingSeconds.value,
      clockHasRun: _clockHasRun,
      alreadyHandled: _earlyFinishTriggered || _resultHandled,
      earlyFinishBufferSec: winnerRevealLeadSec,
    )) {
      _beginEarlyFinish();
    }
  }

  /// Starts the fight from the clock when the server's start message is lost.
  void _promoteWhenStarted() {
    _startingTicks++;
    final s = session.value;
    if (s == null) return;
    final startsAt = s.startsAt;
    final endsAt = s.endsAt;
    final duration = s.durationSec;
    final remaining = remainingSeconds.value;
    final bool started;
    if (startsAt != null && endsAt != null && duration > 0) {
      started =
          endsAt.difference(startsAt).inSeconds >= duration &&
          !DateTime.now().toUtc().add(_serverOffset).isBefore(startsAt) &&
          remaining <= duration;
    } else {
      // Above 15 s this is the battle clock, not the countdown.
      started = _startingTicks >= 8 && _longestRemaining > 15;
    }
    if (!started) return;
    countdownRemainingSec.value = 0;
    stage.value = PkArenaStage.battling;
  }

  /// Client-side early close: lock interactions + show the winner
  /// [winnerRevealLeadSec] before the server timer ends. Does not leave the
  /// live room.
  void _beginEarlyFinish() {
    if (_earlyFinishTriggered || _resultHandled) return;
    _earlyFinishTriggered = true;
    interactionsLocked.value = true;
    _clockTimer?.cancel();
    _resyncTimer?.cancel();

    final pkId = session.value?.pkId ?? '';
    unawaited(_finishWithServerOrLocalScores(pkId));
  }

  Future<void> _finishWithServerOrLocalScores(String pkId) async {
    if (_resultHandled) return;
    var outcome = _localResultFromScores(pkId);
    if (pkId.isNotEmpty && !pkId.startsWith('ui_preview_')) {
      // The winner is due now; a slow reply must not hold it back.
      final server = await _fetchResult(
        pkId,
        timeout: const Duration(seconds: 1),
      );
      if (isClosed || _resultHandled || session.value?.pkId != pkId) return;
      if (server != null) outcome = _withLiveScores(server, early: true);
    }
    _applyResult(outcome);
  }

  /// The server's result, or null when it is late, failed or empty.
  Future<PkResult?> _fetchResult(
    String pkId, {
    Duration timeout = const Duration(seconds: 3),
  }) async {
    try {
      final body = await _repo
          .getResult(pkId: pkId)
          .timeout(timeout, onTimeout: () => null);
      final data = PkV1Repo.dataOf(body);
      if (!PkV1Repo.isSuccess(body) || !_serverResultDeclaresOutcome(data)) {
        return null;
      }
      return PkResult.fromJson(data);
    } catch (e) {
      LoggerUtils.logWarning('PkV1: getResult failed — $e');
      return null;
    }
  }

  /// Fills gaps in a server result from the scores on screen.
  ///
  /// [early] is true before the server timer ends: the server has not picked a
  /// winner yet and often answers 0-0 or TIE, so the scores decide.
  PkResult _withLiveScores(PkResult r, {bool early = false}) {
    final a = math.max(r.scoreA, scoreA.value);
    final b = math.max(r.scoreB, scoreB.value);
    final s = session.value;
    var side = r.winnerSide;
    if (side == PkBattleSide.none) {
      // The older API names the winning room, the newer one the host.
      for (final (info, own) in [
        (s?.sideA, PkBattleSide.a),
        (s?.sideB, PkBattleSide.b),
      ]) {
        if (info == null) continue;
        if (_idsMatch(r.winnerId, info.hostId) ||
            _idsMatch(r.winnerId, info.roomId)) {
          side = own;
        }
      }
    }
    final decided = side == PkBattleSide.a || side == PkBattleSide.b;
    if (early || !decided) side = _leadingSide(a, b);
    return PkResult(
      pkId: r.pkId.isNotEmpty ? r.pkId : (s?.pkId ?? ''),
      status: PkSessionStatus.ended,
      winnerSide: side,
      winnerId: _hostIdOf(side),
      scoreA: a,
      scoreB: b,
      durationSec: r.durationSec > 0 ? r.durationSec : battleDurationSec,
    );
  }

  PkBattleSide _leadingSide(int a, int b) => a > b
      ? PkBattleSide.a
      : b > a
      ? PkBattleSide.b
      : PkBattleSide.tie;

  String _hostIdOf(PkBattleSide side) => switch (side) {
    PkBattleSide.a => session.value?.sideA.hostId ?? '',
    PkBattleSide.b => session.value?.sideB.hostId ?? '',
    _ => '',
  };

  bool _serverResultDeclaresOutcome(Map<String, dynamic> data) {
    if (data.isEmpty) return false;
    const keys = [
      'winnerSide',
      'winner_side',
      'winnerId',
      'winner_id',
      'scoreA',
      'score_a',
      'scoreB',
      'score_b',
    ];
    for (final key in keys) {
      final value = data[key];
      if (value == null) continue;
      if (value.toString().trim().isEmpty) continue;
      return true;
    }
    return false;
  }

  PkResult _localResultFromScores(String pkId) {
    final side = _leadingSide(scoreA.value, scoreB.value);
    return PkResult(
      pkId: pkId.isNotEmpty ? pkId : (session.value?.pkId ?? ''),
      status: PkSessionStatus.ended,
      winnerSide: side,
      winnerId: _hostIdOf(side),
      scoreA: scoreA.value,
      scoreB: scoreB.value,
      durationSec: battleDurationSec,
    );
  }

  String get formattedTime {
    final total = remainingSeconds.value;
    final m = (total ~/ 60).toString().padLeft(2, '0');
    final sec = (total % 60).toString().padLeft(2, '0');
    return '$m:$sec';
  }

  /// Progress of side A (0..1) for the split score bar.
  double get sideAProgress {
    final total = scoreA.value + scoreB.value;
    if (total <= 0) return 0.5;
    return scoreA.value / total;
  }

  bool get isSelfSideA {
    final s = session.value;
    if (s == null) return true;
    if (_idsMatch(s.sideA.hostId, selfUserId)) return true;
    if (_idsMatch(s.sideB.hostId, selfUserId)) return false;
    // A viewer is on the side of the room they are watching from.
    if (_idsMatch(s.sideA.hostId, roomHostId)) return true;
    if (_idsMatch(s.sideB.hostId, roomHostId)) return false;
    final room = selfRoomId.trim();
    if (room.isNotEmpty) {
      if (s.sideA.roomId.trim() == room) return true;
      if (s.sideB.roomId.trim() == room) return false;
    }
    // Last, because for a viewer it can name the wrong team.
    return s.currentUserSide != PkBattleSide.b;
  }

  /// The side [hostId], or the host of [roomId], is on here. The older API calls each room's own host
  /// Team A, so "A" from the other room can be "B" on this phone.
  PkBattleSide sideOfHost(String hostId, {String roomId = ''}) {
    final s = session.value;
    if (s == null) return PkBattleSide.none;
    if (_idsMatch(hostId, s.sideA.hostId)) return PkBattleSide.a;
    if (_idsMatch(hostId, s.sideB.hostId)) return PkBattleSide.b;
    return _sideOfRoom(roomId);
  }

  bool get isSelfHost {
    final s = session.value;
    if (s == null) return false;
    return _idsMatch(s.sideA.hostId, selfUserId) ||
        _idsMatch(s.sideB.hostId, selfUserId) ||
        // The older API can leave the host ids out.
        _idsMatch(roomHostId, selfUserId);
  }

  // ========================================================================
  // Gifting to a side (viewer action)
  // ========================================================================

  String _newClientRequestId() {
    _giftSeq += 1;
    return 'pkg_${DateTime.now().millisecondsSinceEpoch}_${selfUserId}_$_giftSeq';
  }

  /// Side a viewer most likely supports: the room they are watching from.
  PkBattleSide get defaultGiftSide =>
      isSelfSideA ? PkBattleSide.a : PkBattleSide.b;

  /// Sends [gift] to [side]. Returns true once the server has taken it.
  Future<bool> sendGiftToSide({
    required PkGiftCatalogItem gift,
    required PkBattleSide side,
    int quantity = 1,
  }) async {
    if (interactionsLocked.value || stage.value == PkArenaStage.finished) {
      _toast('PK scoring has ended — winner is being revealed');
      return false;
    }
    if (isSelfHost) {
      _toast('Hosts can’t send gifts during PK Battle');
      return false;
    }
    final s = session.value;
    if (s == null || side == PkBattleSide.none) {
      _toast('This PK Battle has ended');
      return false;
    }
    if (stage.value == PkArenaStage.starting) {
      _toast('Gifts open as soon as the battle starts');
      return false;
    }
    if (isSendingGift.value) return false;
    isSendingGift.value = true;
    try {
      return await _sendGift(s, gift, side, quantity < 1 ? 1 : quantity);
    } catch (e) {
      LoggerUtils.logWarning('PkV1: gift failed — $e');
      _toast('Gift not sent. Check your connection and try again.');
      return false;
    } finally {
      isSendingGift.value = false;
    }
  }

  Future<bool> _sendGift(
    PkSession s,
    PkGiftCatalogItem gift,
    PkBattleSide side,
    int count,
  ) async {
    final cost = math.max(0, gift.coinCost) * count;
    final diamonds = await _giftSpendDiamondsFromWallet();
    // An unread wallet is not an empty one: let the server decide.
    if (diamonds != null && diamonds < cost) {
      _toast('You need ${cost - diamonds} more diamonds to send this gift.');
      return false;
    }

    Map<String, dynamic>? body;
    var viaRoomGift = _viaActiveApi;
    if (!viaRoomGift) {
      body = await _repo.sendGift(
        pkId: s.pkId,
        giftId: gift.id,
        quantity: count,
        targetSide: pkSideToApi(side),
        clientRequestId: _newClientRequestId(),
      );
      // Only when the server clearly refused, so nobody is charged twice.
      viaRoomGift = pkGiftNeedsRoomSend(body);
    }
    if (viaRoomGift) body = await _sendGiftThroughRoom(s, gift, side, count);

    if (!PkV1Repo.isSuccess(body)) {
      final msg = PkV1Repo.messageOf(body);
      _toast(
        msg.isNotEmpty
            ? msg
            : 'Gift not sent. Check your connection and try again.',
      );
      return false;
    }

    // The winner came up while this was sending: taken, but nothing to animate.
    if (_resultHandled || session.value?.pkId != s.pkId) return true;

    final data = PkV1Repo.dataOf(body);
    // Not selfName: in a viewer's room that holds the host's name.
    final myName = _session.displayName.trim();
    _presentPkGift(
      PkGiftEvent(
        eventId: (data['transactionId'] ?? data['transaction_id'] ?? '')
            .toString(),
        pkId: s.pkId,
        targetSide: side,
        giftId: gift.id,
        giftName: gift.name,
        iconUrl: gift.iconUrl,
        animationUrl: gift.animationUrl,
        soundUrl: gift.soundUrl,
        quantity: count,
        pkPoints: gift.points * count,
        senderId: selfUserId,
        senderName: myName.isEmpty ? 'You' : myName,
        senderAvatar: (_session.displayPictureUrl ?? '').trim(),
      ),
      source: PkGiftSource.ownSend,
    );
    _announceGift(gift, side, count, s);
    var replyHasScore = false;
    // Server lists already include this gift, so they go on after the local
    // bump. The PK_SCORE_UPDATE broadcast confirms for everyone.
    if (viaRoomGift) {
      replyHasScore = data['pkBattle'] is Map || data['pk_battle'] is Map;
      applyEconomyGiftPkBattle(data);
    } else {
      final res = PkGiftSendResult.fromJson(data);
      replyHasScore = (side == PkBattleSide.b ? res.scoreB : res.scoreA) > 0;
      _raiseScore(PkBattleSide.a, res.scoreA);
      _raiseScore(PkBattleSide.b, res.scoreB);
      _setCoins(PkBattleSide.a, res.hostADiamonds);
      _setCoins(PkBattleSide.b, res.hostBDiamonds);
      if (res.topContributorsA.isNotEmpty) {
        sideATopContributors
            .assignAll(_filterAudienceMembers(res.topContributorsA));
      }
      if (res.topContributorsB.isNotEmpty) {
        sideBTopContributors
            .assignAll(_filterAudienceMembers(res.topContributorsB));
      }
    }
    // No score in the reply: move the bar now, the server's next score replaces
    // these points.
    if (!replyHasScore) {
      final points = gift.points * count;
      if (side == PkBattleSide.b) {
        _pendingB += points;
        scoreB.value += points;
      } else {
        _pendingA += points;
        scoreA.value += points;
      }
    }
    unawaited(refreshSession(s.pkId));
    return true;
  }

  void _announceGift(
    PkGiftCatalogItem gift,
    PkBattleSide side,
    int count,
    PkSession s,
  ) {
    if (!Get.isRegistered<LiveBroadcastController>()) return;
    unawaited(
      Get.find<LiveBroadcastController>().announcePkGift(
        PkGiftEvent(
          pkId: s.pkId,
          targetSide: side,
          giftId: gift.id,
          giftName: gift.name,
          iconUrl: gift.iconUrl,
          animationUrl: gift.animationUrl,
          soundUrl: gift.soundUrl,
          quantity: count,
          pkPoints: gift.points * count,
          senderId: selfUserId,
          senderName: '',
          senderAvatar: '',
        ),
        hostName: (side == PkBattleSide.b ? s.sideB : s.sideA).displayName,
        hostId: (side == PkBattleSide.b ? s.sideB : s.sideA).hostId,
      ),
    );
  }

  /// A viewer's gift read from this room's chat.
  void onRoomChatGift(PkGiftEvent gift) {
    if (_resultHandled || session.value?.pkId != gift.pkId) return;
    _presentPkGift(gift, source: PkGiftSource.roomChat);
    // The score comes from the server, never from a chat line.
    unawaited(refreshSession(gift.pkId));
  }

  /// Sends through the normal room gift API, straight to that side's host.
  /// The backend adds such gifts to the room's PK score.
  Future<Map<String, dynamic>?> _sendGiftThroughRoom(
    PkSession s,
    PkGiftCatalogItem gift,
    PkBattleSide side,
    int count,
  ) async {
    final target = side == PkBattleSide.b ? s.sideB : s.sideA;
    final live = Get.isRegistered<LiveBroadcastController>()
        ? Get.find<LiveBroadcastController>()
        : null;
    final ownRoom = side == defaultGiftSide;
    var receiverId = target.hostId.trim();
    if (receiverId.isEmpty && ownRoom) {
      receiverId = live?.receiverId.value.trim() ?? '';
    }
    var roomId = ownRoom ? (live?.economyGiftRoomId ?? '') : '';
    if (roomId.isEmpty) roomId = target.roomId.trim();
    if (receiverId.isEmpty || roomId.isEmpty) {
      return {
        'success': false,
        'message': 'This host can’t receive gifts right now.',
      };
    }
    Future<Map<String, dynamic>?> post(String room) => _economyRepo.sendGift(
      receiverId: receiverId,
      giftId: gift.id,
      roomId: room,
      quantity: count,
      sessionType: live == null || live.isLiveStreamingSession
          ? 'live_stream'
          : (live.isVideoRoom ? 'video_room' : 'audio_room'),
      isShowLoader: false,
    );
    var body = await post(roomId);
    // A live stream has two ids; some servers know only the other one.
    final other = ownRoom ? (live?.economyGiftRoomIdAlternate ?? '') : '';
    if (body != null &&
        other.isNotEmpty &&
        !isEconomyApiSuccess(body) &&
        (live?.isGiftRoomContextError(body) ?? false)) {
      body = await post(other);
    }
    if (body == null) return null;
    return {...body, 'success': isEconomyApiSuccess(body)};
  }

  /// Apply optional `pkBattle` block from `POST /gifts/send` without changing
  /// the live economy gift path — scores update when backend includes it.
  void applyEconomyGiftPkBattle(Map<String, dynamic>? responseData) {
    if (responseData == null || responseData.isEmpty) return;
    final raw = responseData['pkBattle'] ??
        responseData['pk_battle'] ??
        responseData['pk'];
    if (raw is! Map) return;
    final map = raw.map((k, v) => MapEntry(k.toString(), v));
    final pkId = (map['pkId'] ?? map['pk_id'] ?? '').toString().trim();
    final current = session.value?.pkId ?? '';
    if (pkId.isNotEmpty &&
        current.isNotEmpty &&
        !_idsMatch(pkId, current)) {
      return;
    }
    _handleScoreUpdate(Map<String, dynamic>.from(map));
  }

  /// Celebrate gift + push sender into Top Gifters for the supported side.
  void _presentPkGift(PkGiftEvent raw, {required PkGiftSource source}) {
    // The server tells everybody before it answers the sender. That answer
    // shows the gift; showing this one too would count it twice.
    if (source != PkGiftSource.ownSend &&
        isSendingGift.value &&
        _idsMatch(raw.senderId, selfUserId)) {
      return;
    }
    if (!_giftDeduper.accept(raw, source: source, selfUserId: selfUserId)) {
      return;
    }
    final event = _withCatalogMedia(raw);
    final clip = GiftMediaUtils.playableAnimation(
      event.animationUrl,
      event.iconUrl,
    );
    // A score message has these points in its score already.
    if (source != PkGiftSource.scoreUpdate) {
      if (event.targetSide == PkBattleSide.a) {
        sideAGifted.value += event.pkPoints;
      } else if (event.targetSide == PkBattleSide.b) {
        sideBGifted.value += event.pkPoints;
      }
    }
    _showGiftRow(event);
    _bumpTopGifter(
      side: event.targetSide,
      userId: event.senderId,
      name: event.senderName,
      avatar: event.senderAvatar,
      points: event.pkPoints,
    );
    if (source == PkGiftSource.ownSend) {
      unawaited(
        GiftMediaUtils.dismissSheetThenCelebrate(
          giftName: event.giftName,
          animationUrl: clip,
          soundUrl: event.soundUrl,
        ),
      );
    } else {
      // Someone else's gift must not close the gift sheet this viewer has open.
      GiftMediaUtils.showCelebration(
        giftName: event.giftName,
        animationUrl: clip,
        soundUrl: event.soundUrl,
      );
    }
    unawaited(_playPkHostCoinFlyAfterGift(event));
  }

  /// Puts a gift in its team's rows, and on the camera on short stages.
  void _showGiftRow(PkGiftEvent event) {
    lastGift.value = event;
    // Keep it up briefly.
    Future<void>.delayed(const Duration(seconds: 4), () {
      if (identical(lastGift.value, event)) lastGift.value = null;
    });
    if (event.targetSide == PkBattleSide.none) return;
    for (final sender in {'', event.senderId}) {
      _lastGiftAt[_giftAtKey(event.targetSide, sender)] = DateTime.now();
    }
    final recent = event.targetSide == PkBattleSide.b
        ? recentGiftsB
        : recentGiftsA;
    // Repeats of one gift add up in one row, so its count and coins are right.
    final i = recent.indexWhere(
      (g) =>
          g.giftId == event.giftId &&
          (_idsMatch(g.senderId, event.senderId) ||
              g.senderId == event.senderId),
    );
    recent.insert(0, i < 0 ? event : event.plus(recent.removeAt(i)));
    if (recent.length > 2) recent.removeRange(2, recent.length);
  }

  /// Socket gifts can arrive with only an id; the catalog has the rest.
  PkGiftEvent _withCatalogMedia(PkGiftEvent e) {
    final gift = giftCatalog.firstWhereOrNull((g) => g.id == e.giftId);
    if (gift == null) return e;
    String pick(String own, String other) => own.isNotEmpty ? own : other;
    return PkGiftEvent(
      eventId: e.eventId,
      pkId: e.pkId,
      targetSide: e.targetSide,
      giftId: e.giftId,
      giftName: e.giftName.isEmpty || e.giftName == 'Gift'
          ? gift.name
          : e.giftName,
      iconUrl: pick(e.iconUrl, gift.iconUrl),
      animationUrl: pick(e.animationUrl, gift.animationUrl),
      soundUrl: pick(e.soundUrl, gift.soundUrl),
      quantity: e.quantity,
      // Its price counts, also when the server says 1 point for any gift.
      pkPoints: math.max(e.pkPoints, gift.points * math.max(1, e.quantity)),
      senderId: e.senderId,
      senderName: e.senderName,
      senderAvatar: e.senderAvatar,
    );
  }

  Future<void> _playPkHostCoinFlyAfterGift(PkGiftEvent event) async {
    final earned = event.pkPoints > 0 ? event.pkPoints : event.quantity;
    if (earned <= 0 || event.targetSide == PkBattleSide.none) return;
    await GiftCelebrationOverlay.waitUntilIdle();
    if (isClosed || stage.value == PkArenaStage.finished) return;
    _playPkHostCoinFly(side: event.targetSide, earnedAmount: earned);
  }

  void _playPkHostCoinFly({
    required PkBattleSide side,
    required int earnedAmount,
  }) {
    if (earnedAmount <= 0 || side == PkBattleSide.none) return;
    final key = side == PkBattleSide.b ? hostBCoinFlyKey : hostACoinFlyKey;
    final visualCount =
        (6 + (earnedAmount / 15).ceil()).clamp(6, 16);
    unawaited(
      CoinFlyOverlay.show(
        targetKey: key,
        coinCount: visualCount,
        earnedAmount: earnedAmount,
        delay: const Duration(milliseconds: 180),
      ),
    );
  }

  void _bumpTopGifter({
    required PkBattleSide side,
    required String userId,
    required String name,
    required String avatar,
    required int points,
  }) {
    final id = userId.trim();
    if (id.isEmpty || side == PkBattleSide.none) return;
    if (_isPkSideHost(id, session.value)) return;
    final list =
        side == PkBattleSide.b ? sideBTopContributors : sideATopContributors;
    final known = list.firstWhereOrNull((m) => _idsMatch(m.userId, id));
    final member = PkAudienceMember(
      userId: id,
      displayName: name.trim().isEmpty
          ? (known?.displayName ?? 'Viewer')
          : name.trim(),
      avatarUrl: avatar.trim().isEmpty
          ? (known?.avatarUrl ?? '')
          : avatar.trim(),
      frameUrl: known?.frameUrl ?? '',
      points: (known?.points ?? 0) + points,
    );
    // Biggest supporter first, not whoever gifted last.
    final ranked = [
      for (final m in list)
        if (!identical(m, known)) m,
    ];
    final at = ranked.indexWhere((m) => m.points < member.points);
    ranked.insert(at < 0 ? ranked.length : at, _withPhoto(member));
    list.assignAll(ranked.take(5));
    _queuePhotoLookup();
  }

  // ========================================================================
  // Leave / report / end
  // ========================================================================

  Future<void> leaveBattle({String reason = 'host_forfeit'}) async {
    final s = session.value;
    if (s == null) {
      _exitBattleUi();
      return;
    }
    final body = _viaActiveApi
        ? await _legacyPkRepo.endPkBattle(
            battleId: s.pkId,
            roomId: selfRoomId,
          )
        : await _repo.leave(pkId: s.pkId, reason: reason);
    if (PkV1Repo.isSuccess(body)) {
      final data = PkV1Repo.dataOf(body);
      if (data.isNotEmpty && !_resultHandled) {
        // Server may return a forfeit/result — celebrate then restore room.
        var r = _resultFrom(data);
        if (r.winnerSide == PkBattleSide.none && r.winnerId.isEmpty) {
          // Leaving gives the win to the other host.
          r = PkResult(
            pkId: r.pkId,
            status: r.status,
            winnerSide: isSelfSideA ? PkBattleSide.b : PkBattleSide.a,
            winnerId: '',
            scoreA: r.scoreA,
            scoreB: r.scoreB,
            durationSec: r.durationSec,
          );
        }
        _applyResult(_withLiveScores(r));
      } else {
        _celebratedPkIds.add(s.pkId);
        _exitBattleUi();
      }
    } else {
      // Don't leave the live room on API failure — only exit PK UI.
      _toast(PkV1Repo.messageOf(body).isNotEmpty
          ? PkV1Repo.messageOf(body)
          : 'Could not end PK — closing locally');
      _celebratedPkIds.add(s.pkId);
      _exitBattleUi();
    }
  }

  /// Ends in-room PK and restores normal seats/live UI (never ends the room).
  void _exitBattleUi() {
    if (embeddedInLiveRoom.value || PkLiveRoomBridge.isActive.value) {
      clearEmbeddedBattle();
      return;
    }
    if (Get.key.currentState?.canPop() ?? false) {
      Get.back();
    }
  }

  /// Confirm + end PK from the live room overlay (hosts only).
  void confirmEndEmbeddedBattle() {
    final isPreview = session.value?.pkId.startsWith('ui_preview_') == true;
    Get.dialog(
      AlertDialog(
        backgroundColor: const Color(0xFF1E1230),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          isPreview ? 'Close PK preview?' : 'End PK Battle?',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        content: Text(
          isPreview
              ? 'This only hides the temporary PK UI preview.'
              : 'This ends the PK only. Your audio/video room stays open.',
          style: TextStyle(color: Colors.white.withValues(alpha: 0.75)),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: Text(
              isPreview ? 'Keep preview' : 'Keep battling',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
            ),
          ),
          TextButton(
            onPressed: () {
              Get.back();
              if (isPreview) {
                clearEmbeddedBattle();
              } else {
                leaveBattle(reason: 'host_forfeit');
              }
            },
            child: Text(
              isPreview ? 'Close preview' : 'End PK',
              style: const TextStyle(
                color: Color(0xFFFF5C7A),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> report({required String reportedUserId, required String reason}) async {
    final s = session.value;
    if (s == null) return;
    final body = await _repo.report(
      pkId: s.pkId,
      reportedUserId: reportedUserId,
      reason: reason,
    );
    _toast(PkV1Repo.isSuccess(body) ? 'Report submitted' : 'Could not report');
  }

  Future<void> _loadResult(String pkId) async {
    if (_resultHandled || _celebratedPkIds.contains(pkId)) return;
    final server = await _fetchResult(pkId);
    if (isClosed || _resultHandled) return;
    final onScreen = session.value?.pkId == pkId;
    if (server != null) {
      _applyResult(onScreen ? _withLiveScores(server) : server);
    } else if (onScreen) {
      // No answer: the scores on screen still name a winner.
      _applyResult(_localResultFromScores(pkId));
    } else if (session.value == null) {
      // Never opened. Give the room back instead of leaving an empty PK stage.
      if (embeddedInLiveRoom.value || PkLiveRoomBridge.isActive.value) {
        clearEmbeddedBattle();
      } else {
        _startAtSelection();
      }
    }
  }

  void _applyResult(PkResult r) {
    if (_resultHandled && result.value?.pkId == r.pkId) return;
    final pkId = r.pkId.isNotEmpty ? r.pkId : (session.value?.pkId ?? '');
    // No id and no battle on screen, or already shown: a late server message.
    if (pkId.isEmpty || !_celebratedPkIds.add(pkId)) return;
    _resultHandled = true;
    interactionsLocked.value = true;

    // Stop looping gift SVGA/sound from the last send before the winner shows.
    _stopPkGiftMedia();

    result.value = r;
    scoreA.value = r.scoreA;
    scoreB.value = r.scoreB;
    stage.value = PkArenaStage.finished;
    embeddedInLiveRoom.value = true;
    PkLiveRoomBridge.setActive(true);
    _clockTimer?.cancel();
    _resyncTimer?.cancel();
    _exitAfterResultTimer?.cancel();

    if (session.value == null) {
      // The battle never opened here: there is no stage to crown anyone on.
      clearEmbeddedBattle();
      return;
    }
    _holdWinnerOnStage();
  }

  /// Shortest time the winner stays, for a battle that ended with no time left.
  static const minWinnerHoldSec = 10;

  /// Keeps the battle on screen with the crown, then returns to the room.
  /// Shown early, it stays until the battle clock runs out.
  void _holdWinnerOnStage() {
    final clock = _earlyFinishTriggered
        ? math.min(remainingSeconds.value, winnerRevealLeadSec)
        : 0;
    remainingSeconds.value = clock;
    final hold = math.max(clock, minWinnerHoldSec);
    final since = DateTime.now();
    var ticks = 0;
    _exitAfterResultTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      ticks++;
      // The timer sleeps while the app is in the background.
      final gone = math.max(ticks, DateTime.now().difference(since).inSeconds);
      remainingSeconds.value = math.max(0, clock - gone);
      if (gone >= hold) clearEmbeddedBattle();
    });
  }

  void _stopPkGiftMedia() {
    lastGift.value = null;
    GiftCelebrationOverlay.dismiss(clearQueue: true);
    CoinFlyOverlay.dismiss(clearQueue: true);
  }

  // ========================================================================
  // Socket event handling
  // ========================================================================

  /// The battle an event is about. A bare `id` is not read: on a gift event
  /// that is the gift's id.
  String _eventPkId(Map<dynamic, dynamic> data) {
    for (final key in const ['pkId', 'pk_id', 'battleId', 'battle_id']) {
      final text = data[key]?.toString().trim() ?? '';
      if (text.isNotEmpty && text != 'null') return text;
    }
    for (final key in const ['session', 'battle', 'pk', 'data']) {
      final nested = data[key];
      if (nested is Map) {
        final id = _eventPkId(nested);
        if (id.isNotEmpty) return id;
      }
    }
    return '';
  }

  /// `pk_score_update` and `pk_completed`, which the server sends to everyone
  /// in both rooms. They name rooms where the PK screen uses sides.
  void onRoomPkEvent(String type, Map<String, dynamic> data) {
    final id = _eventPkId(data);
    if (id.isEmpty || _celebratedPkIds.contains(id) || _resultHandled) return;
    final s = session.value;
    if (s == null) {
      // A viewer who missed the start: the score message opens the battle.
      if (type != 'pk_completed') unawaited(refreshSession(id));
      return;
    }
    if (s.pkId != id) return;
    if (type == 'pk_completed') {
      _applyResult(_withLiveScores(_resultFrom(data)));
      return;
    }
    final mapped = _roomScores(data);
    // Rooms named by another id: ask for the scores instead.
    if (mapped.isEmpty) unawaited(refreshSession(id));
    final gift = data['lastGift'] ?? data['last_gift'];
    if (gift is Map) {
      mapped['lastGift'] = gift;
    }
    mapped['remainingSeconds'] = data['remainingSeconds'];
    _handleScoreUpdate(mapped);
  }

  /// A gift from the server, on the right team. The room or host it was sent to
  /// comes before "A" or "B", which can be the other way round on this phone.
  PkGiftEvent _giftFrom(Map<dynamic, dynamic> raw) {
    final data = raw.map((k, v) => MapEntry(k.toString(), v));
    final receiver = data['receiver'];
    if (receiver is Map) data['receiverMapId'] = receiver['id'];
    String read(List<String> keys) => keys
        .map((k) => data[k])
        .whereType<Object>()
        .where((v) => v is! Map)
        .map((v) => v.toString().trim())
        .firstWhere((v) => v.isNotEmpty, orElse: () => '');
    final event = PkGiftEvent.fromJson(data);
    final side = sideOfHost(
      read(const [
        'receiver_id',
        'receiverId',
        'target_host_id',
        'targetHostId',
        'receiverMapId',
      ]),
      roomId: read(const [
        'receiver_room_id',
        'receiverRoomId',
        'target_room_id',
        'targetRoomId',
      ]),
    );
    return side == PkBattleSide.none ? event : event.onSide(side);
  }

  PkBattleSide _sideOfRoom(String roomId) {
    final s = session.value;
    if (s == null || roomId.trim().isEmpty) return PkBattleSide.none;
    if (_idsMatch(roomId, s.sideA.roomId)) return PkBattleSide.a;
    if (_idsMatch(roomId, s.sideB.roomId)) return PkBattleSide.b;
    return PkBattleSide.none;
  }

  /// `room1Score` / `room2Score` as `scoreA` / `scoreB`. Empty when the rooms
  /// cannot be told apart; the regular refresh then brings the scores.
  Map<String, dynamic> _roomScores(Map<String, dynamic> data) {
    dynamic of(int n, String key) =>
        data['room$n$key'] ??
        data['room${n}_${key == 'Id' ? 'id' : 'score'}'];
    var first = _sideOfRoom((of(1, 'Id') ?? '').toString());
    final second = _sideOfRoom((of(2, 'Id') ?? '').toString());
    if (first == PkBattleSide.none) {
      if (second == PkBattleSide.none) return {};
      first = second == PkBattleSide.a ? PkBattleSide.b : PkBattleSide.a;
    }
    final firstIsA = first == PkBattleSide.a;
    return {
      'scoreA': of(firstIsA ? 1 : 2, 'Score'),
      'scoreB': of(firstIsA ? 2 : 1, 'Score'),
    }..removeWhere((_, value) => value == null);
  }

  PkResult _resultFrom(Map<String, dynamic> data) => PkResult.fromJson({
    ..._roomScores(data),
    ...data,
    'pkId': _eventPkId(data),
  });

  void _onSocketEvent(String event, Map<String, dynamic> data) {
    final pkId = _eventPkId(data);
    final currentPk = session.value?.pkId;
    // Ignore events for a different PK session (except invitation ones which
    // have no pkId yet).
    final isInvitationEvent = event.startsWith('PK_INVITATION');
    if (!isInvitationEvent &&
        currentPk != null &&
        currentPk.isNotEmpty &&
        pkId.isNotEmpty &&
        pkId != currentPk) {
      return;
    }

    // Late messages for a battle that was already celebrated and closed.
    if (!isInvitationEvent &&
        currentPk == null &&
        _celebratedPkIds.contains(pkId)) {
      return;
    }

    // The winner is already on screen; the server is still winding down.
    if (_resultHandled &&
        (pkId.isEmpty || pkId == currentPk) &&
        !isInvitationEvent &&
        event != 'PK_RTC_UNBRIDGE') {
      return;
    }

    switch (event) {
      case 'PK_INVITATION_ACCEPTED':
      case 'PK_STARTED':
        final nestedPkId = pkIdFromPkPayload(data);
        final id = pkId.isNotEmpty
            ? pkId
            : (nestedPkId.isNotEmpty ? nestedPkId : (currentPk ?? ''));
        if (id.isNotEmpty) {
          _stopOutgoingWait();
          refreshSession(id);
        } else if (stage.value == PkArenaStage.waiting) {
          unawaited(_pollOutgoingAcceptance(_outgoingWaitGeneration));
        }
        break;
      case 'PK_INVITATION_REJECTED':
        // Only the host who sent the invite, not everyone in the room.
        if (outgoingInvitation.value == null) break;
        _toast('Host declined the PK');
        outgoingInvitation.value = null;
        if (stage.value == PkArenaStage.waiting) _startAtSelection();
        break;
      case 'PK_INVITATION_TIMEOUT':
        if (outgoingInvitation.value != null) _toast('PK invitation timed out');
        outgoingInvitation.value = null;
        incomingInvitation.value = null;
        if (stage.value == PkArenaStage.waiting) _startAtSelection();
        break;
      case 'PK_RTC_BRIDGE':
        _handleRtcBridge(data);
        break;
      case 'PK_RTC_UNBRIDGE':
        _handleRtcUnbridge(data);
        break;
      case 'PK_COUNTDOWN_TICK':
        _handleCountdownTick(data);
        break;
      case 'PK_STATE_TRANSITION':
        _handleStateTransition(data);
        break;
      case 'PK_STATE_SYNC':
        _handleStateSync(data);
        break;
      case 'PK_SCORE_UPDATE':
      case 'PK_SCORE_UPDATED':
        // The scores can come per room instead of per side.
        _handleScoreUpdate({...data, ..._roomScores(data)});
        break;
      case 'PK_GIFT_RECEIVED':
        try {
          _presentPkGift(
            _giftFrom(data),
            source: PkGiftSource.giftEvent,
          );
        } catch (e) {
          LoggerUtils.logWarning('PkV1: gift event parse error — $e');
        }
        break;
      case 'PK_ENDED':
        final id = pkId.isNotEmpty ? pkId : (currentPk ?? '');
        if (id.isNotEmpty) _loadResult(id);
        break;
      case 'PK_RESULT':
        final r = _resultFrom(data);
        _applyResult(session.value == null ? r : _withLiveScores(r));
        break;
      case 'PK_CANCELLED':
        // Nothing on screen: a late message for a battle that already closed.
        if (session.value == null && outgoingInvitation.value == null) break;
        _toast('PK was cancelled');
        outgoingInvitation.value = null;
        if (stage.value == PkArenaStage.battling ||
            stage.value == PkArenaStage.starting) {
          final id = pkId.isNotEmpty ? pkId : (currentPk ?? '');
          if (id.isNotEmpty) {
            _loadResult(id);
          } else {
            clearEmbeddedBattle();
          }
        } else {
          _startAtSelection();
        }
        break;
      case 'PK_HOST_DISCONNECTED':
        connectionNote.value = 'Opponent reconnecting...';
        break;
      case 'PK_HOST_RECONNECTED':
        connectionNote.value = '';
        break;
      default:
        break;
    }
  }

  void _handleRtcBridge(Map<String, dynamic> data) {
    try {
      final bridge = PkRtcBridgePayload.fromJson(data);
      rtcBridge.value = bridge;
      if (bridge.pkId.isNotEmpty) {
        _socket?.joinPkChannel(bridge.pkId);
        if (bridge.bridgeChannel.isNotEmpty) {
          _socket?.joinPkChannel(bridge.bridgeChannel);
        }
      }
      // Ensure session is hydrated once bridge arrives (accept may only
      // return COUNTDOWN without a follow-up GET yet).
      if (session.value == null && bridge.pkId.isNotEmpty) {
        refreshSession(bridge.pkId);
      } else {
        _ensurePkHostVideoPublishing();
        _enterEmbeddedLiveRoomMode();
        if (stage.value == PkArenaStage.selecting ||
            stage.value == PkArenaStage.waiting) {
          stage.value = PkArenaStage.starting;
        }
      }
      LoggerUtils.logInfo(
        'PkV1: RTC bridge ready pk=${bridge.pkId} '
        'provider=${bridge.provider} channel=${bridge.bridgeChannel}',
      );
    } catch (e) {
      LoggerUtils.logWarning('PkV1: RTC bridge parse error — $e');
    }
  }

  void _handleRtcUnbridge(Map<String, dynamic> data) {
    // The winner stays on the battle screen: both cameras still need this.
    if (stage.value != PkArenaStage.finished) rtcBridge.value = null;
    final id = (data['pkId'] ?? data['pk_id'] ?? session.value?.pkId ?? '')
        .toString()
        .trim();
    if (id.isNotEmpty) {
      _socket?.leavePkChannel(id);
    }
    LoggerUtils.logInfo('PkV1: RTC unbridge pk=$id');
  }

  void _handleCountdownTick(Map<String, dynamic> data) {
    final sec = _toInt(
      data['remainingCountdownSec'] ??
          data['remaining_countdown_sec'] ??
          data['remainingSec'] ??
          data['remaining_sec'],
    );
    countdownRemainingSec.value = sec;
    machineState.value = 'COUNTDOWN';
    if (stage.value != PkArenaStage.battling &&
        stage.value != PkArenaStage.finished) {
      stage.value = PkArenaStage.starting;
    }
    final serverMs = pkServerTimeMs(data);
    if (serverMs > 0) {
      _serverOffset = DateTime.fromMillisecondsSinceEpoch(
            serverMs,
            isUtc: true,
          ).difference(DateTime.now().toUtc());
    }
  }

  void _handleStateTransition(Map<String, dynamic> data) {
    try {
      final t = PkStateTransition.fromJson(data);
      lastStateTransition.value = t;
      machineState.value = t.toState;
      if (t.serverTimeMs > 0) {
        _serverOffset = DateTime.fromMillisecondsSinceEpoch(
          t.serverTimeMs,
          isUtc: true,
        ).difference(DateTime.now().toUtc());
      }
      final to = t.toState.toUpperCase();
      if (to == 'COUNTDOWN') {
        if (stage.value == PkArenaStage.battling) return;
        stage.value = PkArenaStage.starting;
        countdownRemainingSec.value =
            t.remainingSec > 0 ? t.remainingSec : countdownRemainingSec.value;
      } else if (to == 'BATTLE_ACTIVE' || to == 'LIVE') {
        countdownRemainingSec.value = 0;
        final s = session.value;
        if (s != null) {
          // This is the real start: the end time from the countdown is stale.
          final serverNow = DateTime.now().toUtc().add(_serverOffset);
          final seconds = t.remainingSec > 0 ? t.remainingSec : t.durationSec;
          session.value = s.withClock(
            endsAt:
                t.phaseEndsAt ??
                (seconds > 0 ? serverNow.add(Duration(seconds: seconds)) : null),
            durationSec: s.durationSec > 0 ? null : t.durationSec,
          );
        }
        stage.value = PkArenaStage.battling;
        _enterEmbeddedLiveRoomMode();
        _ensurePkHostVideoPublishing();
        _startClock();
        _startResync();
        _recomputeRemaining(tick: false);
        if (s != null) unawaited(refreshSession(s.pkId));
      } else if (to == 'PUNISHMENT_ROUND' || to == 'PUNISHMENT') {
        // The fight is over: show the winner if this phone has not yet.
        if (session.value != null) _beginEarlyFinish();
      } else if (to == 'ENDED' || to == 'IDLE') {
        final id = t.pkId.isNotEmpty ? t.pkId : (session.value?.pkId ?? '');
        if (id.isNotEmpty) {
          _loadResult(id);
        } else if (t.winnerSide != PkBattleSide.none) {
          _applyResult(
            PkResult(
              pkId: t.pkId,
              status: PkSessionStatus.ended,
              winnerSide: t.winnerSide,
              winnerId: t.winnerId,
              scoreA: scoreA.value,
              scoreB: scoreB.value,
              durationSec: t.durationSec,
            ),
          );
        }
      }
      // Keep session if we already have one; otherwise refresh.
      final current = session.value?.pkId ?? '';
      if (current.isEmpty && t.pkId.isNotEmpty) {
        refreshSession(t.pkId);
      }
    } catch (e) {
      LoggerUtils.logWarning('PkV1: state transition parse error — $e');
    }
  }

  void _handleStateSync(Map<String, dynamic> data) {
    try {
      _applySession(PkSession.fromJson(data));
    } catch (e) {
      LoggerUtils.logWarning('PkV1: state sync parse error — $e');
    }
  }

  void _handleScoreUpdate(Map<String, dynamic> data) {
    // The scores the winner was picked from stay on screen.
    if (_resultHandled) return;
    final beforeA = scoreA.value;
    final beforeB = scoreB.value;
    void raiseA(dynamic v) => _raiseScore(PkBattleSide.a, _toInt(v));
    void raiseB(dynamic v) => _raiseScore(PkBattleSide.b, _toInt(v));
    final sideA = data['sideA'] ?? data['side_a'];
    final sideB = data['sideB'] ?? data['side_b'];

    // Guide shape: hostA_score / hostB_score
    if (data['hostA_score'] != null || data['host_a_score'] != null) {
      raiseA(data['hostA_score'] ?? data['host_a_score']);
    } else if (sideA is Map && sideA['score'] != null) {
      raiseA(sideA['score']);
    } else if (data['scoreA'] != null || data['score_a'] != null) {
      raiseA(data['scoreA'] ?? data['score_a']);
    }

    if (data['hostB_score'] != null || data['host_b_score'] != null) {
      raiseB(data['hostB_score'] ?? data['host_b_score']);
    } else if (sideB is Map && sideB['score'] != null) {
      raiseB(sideB['score']);
    } else if (data['scoreB'] != null || data['score_b'] != null) {
      raiseB(data['scoreB'] ?? data['score_b']);
    }

    final diamondsA = _toInt(
      data['hostA_earnings'] ??
          data['hostAEarnings'] ??
          data['hostA_diamonds'] ??
          data['hostADiamonds'] ??
          data['host_a_diamonds'] ??
          (sideA is Map ? (sideA['earnings'] ?? sideA['diamonds']) : null),
    );
    final diamondsB = _toInt(
      data['hostB_earnings'] ??
          data['hostBEarnings'] ??
          data['hostB_diamonds'] ??
          data['hostBDiamonds'] ??
          data['host_b_diamonds'] ??
          (sideB is Map ? (sideB['earnings'] ?? sideB['diamonds']) : null),
    );
    if (diamondsA > 0) {
      final deltaA = diamondsA - sideADiamonds.value;
      _setCoins(PkBattleSide.a, diamondsA);
      if (deltaA > 0 &&
          (data['lastGift'] == null &&
              data['last_gift'] == null &&
              data['gift'] == null)) {
        _playPkHostCoinFly(side: PkBattleSide.a, earnedAmount: deltaA);
      }
    }
    if (diamondsB > 0) {
      final deltaB = diamondsB - sideBDiamonds.value;
      _setCoins(PkBattleSide.b, diamondsB);
      if (deltaB > 0 &&
          (data['lastGift'] == null &&
              data['last_gift'] == null &&
              data['gift'] == null)) {
        _playPkHostCoinFly(side: PkBattleSide.b, earnedAmount: deltaB);
      }
    }

    final rem = data['remainingSec'] ??
        data['remaining_sec'] ??
        data['remainingSeconds'];
    // With an end time the clock is already exact; a late message would make it
    // jump, and could reveal the winner early.
    if (rem != null && session.value?.endsAt == null && _toInt(rem) > 0) {
      remainingSeconds.value = _toInt(rem);
    }
    final state = (data['state'] ?? data['status'] ?? '').toString().trim();
    if (state.isNotEmpty) {
      machineState.value = state;
    }

    // Top contributors stay separate from room audience.
    final contribA = PkAudienceMember.listFrom(
      data['topContributorsA'] ??
          data['top_contributors_a'] ??
          (sideA is Map
              ? (sideA['topContributors'] ?? sideA['top_contributors'])
              : null),
    );
    final contribB = PkAudienceMember.listFrom(
      data['topContributorsB'] ??
          data['top_contributors_b'] ??
          (sideB is Map
              ? (sideB['topContributors'] ?? sideB['top_contributors'])
              : null),
    );
    if (contribA.isNotEmpty) {
      sideATopContributors.assignAll(_filterAudienceMembers(contribA));
    }
    if (contribB.isNotEmpty) {
      sideBTopContributors.assignAll(_filterAudienceMembers(contribB));
    }

    final audienceA = PkAudienceMember.listFrom(
      sideA is Map
          ? (sideA['audienceList'] ?? sideA['audience_list'])
          : null,
    );
    final audienceB = PkAudienceMember.listFrom(
      sideB is Map
          ? (sideB['audienceList'] ?? sideB['audience_list'])
          : null,
    );
    // Only overwrite when the score payload includes side audience lists.
    if (sideA is Map &&
        (sideA.containsKey('audienceList') ||
            sideA.containsKey('audience_list'))) {
      sideAAudience.assignAll(_filterAudienceMembers(audienceA));
    }
    if (sideB is Map &&
        (sideB.containsKey('audienceList') ||
            sideB.containsKey('audience_list'))) {
      sideBAudience.assignAll(_filterAudienceMembers(audienceB));
    }
    _mergeRoomAudience();

    // Prefer PK_GIFT_RECEIVED for animation; lastGift is a fallback only.
    final giftRaw = data['lastGift'] ?? data['last_gift'] ?? data['gift'];
    if (giftRaw is Map) {
      try {
        var event = _giftFrom(giftRaw);
        // No team named: it is the one whose score just rose.
        final roseA = scoreA.value > beforeA;
        if (event.targetSide == PkBattleSide.none &&
            roseA != scoreB.value > beforeB) {
          event = event.onSide(roseA ? PkBattleSide.a : PkBattleSide.b);
        }
        if (event.giftId.isNotEmpty || event.giftName.isNotEmpty) {
          _presentPkGift(event, source: PkGiftSource.scoreUpdate);
        }
      } catch (_) {}
    }
  }

  int _toInt(dynamic v) {
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '') ?? 0;
  }

  /// Spendable diamonds, or null when the wallet could not be read.
  Future<int?> _giftSpendDiamondsFromWallet() async {
    try {
      final response = await _economyRepo.getWalletBalances(
        isShowLoader: false,
      );
      final data = response?['data'];
      if (!isEconomyApiSuccess(response) || data is! Map) return null;
      return giftSpendDiamonds(data);
    } catch (_) {
      return null;
    }
  }

  void _toast(String message) {
    if (message.trim().isEmpty) return;
    Get.rawSnackbar(
      message: message,
      snackPosition: SnackPosition.BOTTOM,
      margin: const EdgeInsets.all(12),
      borderRadius: 12,
      duration: const Duration(seconds: 2),
    );
  }
}
