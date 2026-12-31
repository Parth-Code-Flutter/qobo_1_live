import 'package:qobo_one_live/services/gifts/lucky_gift_reward.dart';
import 'package:qobo_one_live/services/gifts/lucky_gift_session.dart';
import 'package:qobo_one_live/utils/local_storage/controllers/local_storage_controller.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/app/user_flow/wallet/views/wallet_view.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/widgets/sud_game_picker_sheet.dart';
import 'package:qobo_one_live/constants/color_constants.dart';
import 'package:qobo_one_live/constants/zego_config.dart';
import 'package:qobo_one_live/repo/auth/auth_repo.dart';
import 'package:qobo_one_live/repo/economy/economy_api_utils.dart';
import 'package:qobo_one_live/repo/economy/economy_repo.dart';
import 'package:qobo_one_live/repo/emoji/emoji_repo.dart';
import 'package:qobo_one_live/repo/chat/chat_navigation_helper.dart';
import 'package:qobo_one_live/repo/room/room_repo.dart';
import 'package:qobo_one_live/repo/user/user_repo.dart';
import 'package:qobo_one_live/routes/app_pages.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/controllers/pk_v1_controller.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/models/v1/pk_v1_models.dart';
import 'package:qobo_one_live/services/emojis/emoji_catalog_store.dart';
import 'package:qobo_one_live/services/gifts/gift_catalog_store.dart';
import 'package:qobo_one_live/services/pk/pk_live_room_bridge.dart';
import 'package:qobo_one_live/services/pk/pk_v1_coordinator.dart';
import 'package:qobo_one_live/services/pk/pk_invitation_inbox.dart';
import 'package:qobo_one_live/repo/pk/pk_repo.dart';
import 'package:qobo_one_live/services/realtime/user_realtime_socket_service.dart';
import 'package:qobo_one_live/services/room/join_approval_service.dart';
import 'package:qobo_one_live/services/session/session_earnings_tracker.dart';
import 'package:qobo_one_live/services/user_photo_lookup.dart';
import 'package:qobo_one_live/services/user_session_controller.dart';
import 'package:qobo_one_live/utils/api_image_utils.dart';
import 'package:qobo_one_live/utils/toast_utils/app_toast.dart';
import 'package:qobo_one_live/utils/app_widgets/app_spaces.dart';
import 'package:qobo_one_live/utils/app_widgets/join_request_in_app_banner.dart';
import 'package:qobo_one_live/utils/app_dialogs/audio_room_feedback_dialog.dart';
import 'package:qobo_one_live/utils/app_dialogs/common_app_dialog.dart';
import 'package:qobo_one_live/utils/app_widgets/admin_agency_chrome.dart';
import 'package:qobo_one_live/utils/app_widgets/session_earnings_dialog.dart';
import 'package:qobo_one_live/utils/gift_share_economics.dart';
import 'package:qobo_one_live/utils/session_earnings_utils.dart';
import 'package:qobo_one_live/utils/text_utils/app_text.dart';
import 'package:qobo_one_live/utils/text_utils/text_styles.dart';
import 'package:qobo_one_live/utils/ui_utils/emoji_celebration_overlay.dart';
import 'package:qobo_one_live/utils/ui_utils/gift_celebration_overlay.dart';
import 'package:qobo_one_live/utils/ui_utils/gift_chat_celebration_tracker.dart';
import 'package:qobo_one_live/utils/ui_utils/gift_media_utils.dart';
import 'package:qobo_one_live/utils/ui_utils/coin_fly_overlay.dart';
import '../widgets/lucky_gift_trail.dart';
import 'package:qobo_one_live/services/gifts/lucky_tap_sound.dart';
import 'pk_chat_relay.dart';
import '../widgets/lucky_demo_celebration.dart';
import 'package:qobo_one_live/utils/ui_utils/avatar_fly_overlay.dart';
import 'package:qobo_one_live/repo/frame/frame_repo.dart';
import 'package:qobo_one_live/repo/frame/frame_urls.dart';
import 'package:qobo_one_live/utils/user_role.dart';
import 'package:qobo_one_live/utils/ui_utils/vip_entrance_overlay.dart';
import 'package:share_plus/share_plus.dart';
import 'package:zego_express_engine/zego_express_engine.dart';
import 'package:zego_uikit/zego_uikit.dart';
import 'package:zego_uikit_prebuilt_live_streaming/zego_uikit_prebuilt_live_streaming.dart';
import 'package:qobo_one_live/utils/zego_engine_utils.dart';
import 'package:qobo_one_live/utils/zego_live_id_utils.dart';

import '../models/audio_room_models.dart';
import '../models/room_background_theme.dart';
import '../utils/audio_seat_lock.dart';
import '../utils/live_room_profile_utils.dart';
import '../widgets/emoji_picker_bottom_sheet.dart';
import '../widgets/gift_icon_widget.dart';
import '../widgets/gifts_bottom_sheet.dart';
import '../widgets/lucky_preview_sheet.dart';
import '../widgets/follower_pk_gift_target_sheet.dart';
import '../widgets/live_filters_sheet.dart';
import '../widgets/live_stream_end_summary_dialog.dart';
import '../widgets/live_viewers_sheet.dart';
import '../widgets/room_background_sheet.dart';
import 'package:qobo_one_live/utils/app_widgets/emoji_catalog_bottom_sheet.dart';

class LiveBroadcastController extends GetxController {
  LiveBroadcastController({
    EconomyRepo? economyRepo,
    AuthRepo? authRepo,
    RoomRepo? roomRepo,
    EmojiRepo? emojiRepo,
  }) : _economyRepo = economyRepo ?? EconomyRepo(),
       _authRepo = authRepo ?? AuthRepo(),
       _roomRepo = roomRepo ?? RoomRepo(),
       _emojiRepo = emojiRepo ?? EmojiRepo();

  final EconomyRepo _economyRepo;
  final AuthRepo _authRepo;
  final RoomRepo _roomRepo;
  final EmojiRepo _emojiRepo;

  final isHost = false.obs;

  /// Host-vs-host PK overlay is replacing the seat grid / live stage.
  final isPkBattleActive = false.obs;
  final roomType = 'VIDEO'.obs;
  final roomId = ''.obs;
  final receiverId = ''.obs;

  /// Sanitized Zego user id for the live host (resolved after room login).
  final hostZegoUserId = ''.obs;
  final hasExplicitStreamingId = false.obs;
  final connectionIssue = ''.obs;

  final streamTitle = ''.obs;
  final hostName = 'Live Host'.obs;
  final hostAvatarUrl = RxnString();
  final hostAvatarFrameUrl = RxnString();
  final likesLabel = '0'.obs;
  final viewerCount = 0.obs;
  final liveViewers = <Map<String, dynamic>>[].obs;
  final isFollowingHost = false.obs;
  final isZegoConnected = false.obs;
  final liveElapsedLabel = '00:00'.obs;
  final apiLiveElapsedLabel = '00:00'.obs;

  /// Bumps when Zego user/stream list changes so seat cameras remount.
  final zegoMediaUsersTick = 0.obs;

  /// Active floating-heart animation tokens (live streaming reactions).
  final heartReactionTokens = <int>[].obs;
  var _heartReactionSeq = 0;
  Timer? _heartReactionTimer;
  Timer? _liveDurationTimer;
  DateTime? _lastHeartTapAt;
  int _apiPreviousLiveSeconds = 0;
  int? _apiCurrentLiveSeconds;
  int? _apiTotalLiveSeconds;
  DateTime? _apiLiveStartedAtUtc;

  /// Distinct audience joins observed this live (for end analytics).
  final Map<String, Map<String, dynamic>> _liveJoinRecords = {};
  var _peakAudienceCount = 0;

  final chatMessages = <Map<String, dynamic>>[].obs;
  final chatTextController = TextEditingController();

  final isMicMuted = false.obs;

  /// Loudspeaker vs earpiece for the room More sheet. Headset keeps its own icon.
  final dockSpeakerMode = 'speaker'.obs;
  final isCameraOff = false.obs;

  /// Host Go Live — front camera by default; flipped via [flipLiveCamera].
  final isFrontCamera = true.obs;

  final coinsBalance = 0.obs;
  final diamondsBalance = 0.obs;

  /// Host-only session coins shown in the room AppBar (not audience wallet).
  final sessionEarnings = SessionEarningsTracker();

  /// Per-occupant coins earned while seated this visit. Leave + rejoin => 0.
  final seatSessionCoins = <String, int>{}.obs;

  /// Target for gullak-style coin fly animation into the host earnings pill.
  final sessionEarningsBadgeKey = GlobalKey(debugLabel: 'sessionEarningsBadge');

  /// Host card avatar. Lucky gift images land here when no seat tile is on screen.
  final hostGiftFlyKey = GlobalKey(debugLabel: 'hostGiftFly');

  /// Landing spots for audience coin-fly (one GlobalKey per seated user id).
  final Map<String, GlobalKey> _seatCoinFlyKeys = {};

  /// Target for floor-audience join fly animation into the AppBar people badge.
  final floorAudienceBadgeKey = GlobalKey(debugLabel: 'floorAudienceBadge');
  final giftCatalog = <Map<String, String>>[].obs;
  final isLoadingGifts = false.obs;
  final selectedGiftReceiverId = RxnString();
  final selectedGiftReceiverName = RxnString();
  final isRoomGiftMode = true.obs;

  /// The team a gift goes to while the gift sheet is open for a PK battle.
  final pkGiftSide = Rxn<PkBattleSide>();
  final emojiCatalog = <Map<String, String>>[].obs;
  final emojiPackVersion = 1.obs;
  final isLoadingEmojis = false.obs;
  final activeSeatEmojis = <String, Map<String, String>>{}.obs;
  final selectedEmojiReceiverId = RxnString();
  final selectedEmojiReceiverName = RxnString();
  final audioRoomSeats = <AudioRoomSeatModel>[].obs;
  final floorAudience = <FloorAudienceUser>[].obs;

  /// Skip join-fly on the first floor snapshot so opening a room is quiet.
  bool _floorAudienceHydrated = false;
  final Set<String> _knownFloorAudienceIds = <String>{};
  final pendingSeatRequests = <PendingSeatRequest>[].obs;
  final viewerFollowsHost = false.obs;

  /// Current user has active SVIP. Used for entrance and room tools, not seats.
  final viewerIsSvip = false.obs;
  final myPlacement = 'floor'.obs; // seat | floor
  final audioInviteCandidates = <AudioRoomInviteCandidate>[].obs;
  final isLoadingAudioSeats = false.obs;
  final isLoadingInviteCandidates = false.obs;
  final liveBeautyEnabled = false.obs;
  final liveSmooth = 50.obs;
  final liveSkinTone = 40.obs;
  final liveBlush = 22.obs;
  final liveSharpen = 20.obs;
  bool _liveBeautyPrimed = false;
  bool _videoRoomEffectsReady = false;
  bool _videoRoomCameraOpened = false;

  /// Active room backdrop (audio rooms); synced via API + Socket.IO.
  final roomBackgroundUrl = RxnString();
  final roomBackgroundId = RxnString();
  final roomBackgroundCatalog = <RoomBackgroundTheme>[].obs;
  final isLoadingRoomBackgrounds = false.obs;
  final isChangingRoomBackground = false.obs;

  /// Host inbox for viewers waiting on join approval.
  final pendingJoinRequests = <Map<String, dynamic>>[].obs;
  final joinApprovalRequired = false.obs;

  Map<String, dynamic> _roomData = {};
  StreamSubscription<List<ZegoInRoomMessage>>? _messageSub;
  StreamSubscription<ZegoUIKitReceiveSEIEvent>? _peerChatSub;
  StreamSubscription<List<ZegoUIKitUser>>? _userSub;
  StreamSubscription<dynamic>? _mediaSub;
  void Function(Map<String, dynamic>)? _roomBackgroundSocketListener;
  void Function(Map<String, dynamic>)? _vipUserJoinedSocketListener;
  void Function(String event, Map<String, dynamic> data)?
  _liveStreamingSocketListener;
  void Function(String event, Map<String, dynamic> data)?
  _luckyRewardSocketListener;
  final Set<String> _seenLuckyRewardIds = <String>{};
  String _lastLocalLuckyWinKey = '';
  DateTime? _lastLocalLuckyWinAt;

  /// Dedupes gift celebrations triggered by Zego gift chat events (all room kinds).
  final GiftChatCelebrationTracker _giftCelebrationTracker =
      GiftChatCelebrationTracker();

  /// Play VIP entrance SVGA only once per user for this room session.
  final Set<String> _vipEntrancePlayedUserIds = <String>{};
  var _vipSeatEntranceBaselineReady = false;
  final DateTime _liveScreenOpenedAtUtc = DateTime.now().toUtc();

  Timer? _seatRefreshTimer;
  Timer? _sessionEarningsTimer;
  Timer? _joinRequestPollTimer;
  final Set<String> _promptedJoinRequestIds = <String>{};
  VoidCallback? _viewerCountListener;
  Worker? _pkActiveWorker;
  Worker? _pkAudienceWorker;
  Timer? _viewerPkPollTimer;
  var _viewerPkPollInFlight = false;
  final PkRepo _viewerPkRepo = PkRepo();
  var _exitReported = false;
  var _portalCloseStarted = false;
  var _portalLockAll = false;
  final Set<int> _portalLockedSeatNos = <int>{};
  var _hostEndConfirmed = false;
  var _giftSendInFlight = false;

  /// Lucky taps that arrived while a send was still running.
  final List<Map<String, String>> _luckyGiftQueue = [];
  var _emojiSendInFlight = false;
  final Set<String> _playedEmojiEventKeys = <String>{};
  final Map<String, Timer> _seatEmojiTimers = <String, Timer>{};

  /// True when PK forced the camera on (e.g. audio room → PK video panes).
  var _pkForcedCameraOn = false;

  /// After join, used to auto-close the room when seat sync shows removal/kick.
  var _roomMembershipConfirmed = false;
  var _currentUserOccupiedMicSeat = false;

  /// True when the user entered via push notification or in-app invite dialog.
  /// These users auto-seat on join; listing/discover users go to floor instead.
  var _joinedViaInvite = false;
  var _autoSeatAttempted = false;

  /// Profile refresh for the SVIP flag. Seat requests do not use this.
  var _svipProfileSynced = false;
  final Map<String, bool> _floorSvipCache = {};

  @override
  void onInit() {
    super.onInit();
    unawaited(_syncViewerSvipFlag());
    final args = Get.arguments;
    if (args != null && args is Map) {
      if (args.containsKey('isHost')) isHost.value = args['isHost'];
      if (args.containsKey('roomType')) roomType.value = args['roomType'];
      if (args.containsKey('roomData') && args['roomData'] != null) {
        _roomData = Map<String, dynamic>.from(args['roomData']);
        // Keep REST UUID on room_id / backendRoomId — join payloads often
        // overwrite roomId with the Zego ls_… channel used for Express.
        ZegoLiveIdUtils.pinBackendRoomId(_roomData);
        receiverId.value = _extractReceiverId(_roomData) ?? '';
        final streamingId = _extractStreamingId(_roomData);
        hasExplicitStreamingId.value = streamingId != null;
        // Live streams: Zego liveID = zegoLiveId / liveStreamingId (ls_…).
        // Backend room UUID is for REST only (see LIVE_STREAMING API doc).
        final channel = ZegoLiveIdUtils.resolveLiveChannelId(_roomData) ?? '';
        if (channel.isNotEmpty) {
          ZegoLiveIdUtils.applyLiveChannelId(_roomData);
        }
        // Re-pin after channel keys are written so gifts still get the UUID.
        ZegoLiveIdUtils.pinBackendRoomId(_roomData);
        roomId.value = channel.isNotEmpty
            ? channel
            : ZegoLiveIdUtils.sanitize(
                streamingId ?? _extractBackendRoomId(_roomData) ?? '',
              );
      }
    }
    _joinedViaInvite = _roomData['joinedViaInvite'] == true;
    joinApprovalRequired.value = JoinApprovalService.isApprovalRequired(
      _roomData,
    );
    _applyRoomRunner(_roomData);
    _hydrateHostProfile();
    if (isLiveStreamingSession) {
      final seeded = ZegoLiveIdUtils.sanitizeUserId(receiverId.value);
      if (seeded.isNotEmpty) hostZegoUserId.value = seeded;
    }
    _hydrateRoomBackground();
    _seedSessionEarningsFromRoom();
    _ingestLiveTimeLog(_roomData);
    _restoreHostSessionIfNeeded();
    _validateStreamingInput();
    loadWalletBalance();
    loadGiftCatalog();
    loadEmojiCatalog();
    _pkActiveWorker = ever<bool>(PkLiveRoomBridge.isActive, (active) {
      if (active) {
        _syncPkLocalAudience();
        ensurePkHostVideoReady();
        _listenToAudioPkPeer();
        _followPkEarnings();
      } else {
        _pkChatRelay.stop();
        _stopAudioPkPeer();
        _pkEarningsWorker?.dispose();
        _pkEarningsWorker = null;
        restoreCameraAfterPk();
        unawaited(leavePkBridgeRoom());
      }
    });
    // Live viewers joining or leaving did not reach the PK audience strip.
    _pkAudienceWorker = everAll([
      liveViewers,
      floorAudience,
      audioRoomSeats,
    ], (_) => _syncPkLocalAudience());
    _viewerPhotoWorker = ever(
      liveViewers,
      (_) => unawaited(_fillViewerPhotos()),
    );
    _startViewerPkWatch();
    // Host + audience both read the host session total for the AppBar pill.
    _startSessionEarningsPolling();
    if (isAudioVideoRoom) {
      // Open join + seat-request realtime for host and guests.
      unawaited(_bootstrapPartyRoomRealtime());
      var initialSeats = _parseAudioSeats(_roomData);
      if (initialSeats.isEmpty) {
        initialSeats = _buildFallbackAudioSeats();
      }
      if (initialSeats.isNotEmpty) {
        _setAudioRoomSeats(initialSeats);
        _seedVipEntranceBaselineFromSeats(initialSeats);
      }
      if (!isHost.value) {
        _roomMembershipConfirmed = true;
      }
      _startSeatRefreshPolling();
      _bindRoomBackgroundSocket();
    } else {
      // Live stream: still listen for VIP join entrance (gift-style overlay).
      _bindVipEntranceSocketOnly();
      _startLiveDurationTimer();
      _startContinuousHeartReactions();
      if (!isHost.value) {
        // Live-stream audience: report the join so backend viewer/heat counts
        // move. Group-call rooms already do this via joinTypedRoom.
        _reportLiveStreamViewerJoin();
      }
    }
    chatMessages.clear();
  }

  void _reportLiveStreamViewerJoin() {
    // Standalone live streaming has its own `/api/live-streaming/join` flow
    // before this screen opens. Do not call `/api/room/join` here: that is for
    // audio/video rooms and was causing duplicate/incorrect room joins.
  }

  void upsertPendingJoinRequest(Map<String, dynamic> request) {
    final requestId =
        request['request_id']?.toString().trim() ??
        request['requestId']?.toString().trim() ??
        '';
    if (requestId.isEmpty) return;
    final next = List<Map<String, dynamic>>.from(pendingJoinRequests);
    final index = next.indexWhere(
      (item) =>
          (item['request_id']?.toString() ?? item['requestId']?.toString()) ==
          requestId,
    );
    if (index >= 0) {
      next[index] = {...next[index], ...request};
    } else {
      next.insert(0, Map<String, dynamic>.from(request));
    }
    pendingJoinRequests.assignAll(next);
  }

  void removePendingJoinRequest(String requestId) {
    final id = requestId.trim();
    if (id.isEmpty) return;
    pendingJoinRequests.removeWhere(
      (item) =>
          (item['request_id']?.toString() ?? item['requestId']?.toString()) ==
          id,
    );
    _promptedJoinRequestIds.remove(id);
  }

  void markJoinRequestPrompted(String requestId) {
    final id = requestId.trim();
    if (id.isEmpty) return;
    _promptedJoinRequestIds.add(id);
  }

  Future<void> openJoinRequestsSheet() async {
    final roomApiId = audioRoomApiId.trim().isNotEmpty
        ? audioRoomApiId.trim()
        : roomId.value.trim();
    if (roomApiId.isEmpty) return;
    await JoinRequestsSheet.show(roomId: roomApiId);
  }

  void setJoinApprovalRequired(bool value) {
    joinApprovalRequired.value = value;
    _roomData['joinApprovalRequired'] = value;
  }

  /// Party rooms: open join (no join-approval). Connect socket + poll seat requests.
  Future<void> _bootstrapPartyRoomRealtime() async {
    // Join accept/reject is intentionally disabled for audio/video rooms.
    joinApprovalRequired.value = false;
    _roomData['joinApprovalRequired'] = false;

    await UserRealtimeSocketService.ensureConnected();
    final apiRoomId = audioRoomApiId.trim().isNotEmpty
        ? audioRoomApiId.trim()
        : roomId.value.trim();
    if (apiRoomId.isNotEmpty && Get.isRegistered<UserRealtimeSocketService>()) {
      await Get.find<UserRealtimeSocketService>().joinRoomChannel(apiRoomId);
    }
    _bindSeatRequestSocket();
    if (isHost.value) {
      _startSeatRequestPolling();
    }
  }

  /// The server keeps an audio room open under its admin when the host leaves.
  /// Until it says so, only the host runs the room and ending is the only exit.
  final adminCanRunRoom = false.obs;

  /// The host left and an admin runs the room.
  final hostAway = false.obs;

  var _hostPresenceKnown = false;

  /// Admins in the room now, on a seat or on the floor.
  final roomAdminIds = <String>[].obs;

  /// This user is the admin in charge while the host is away.
  bool get isActingHost =>
      hostAway.value && !isHost.value && isCurrentUserRoomAdmin;

  bool get _answersSeatRequests => isHost.value || isActingHost;

  /// Somebody other than this user and the host is admin here.
  bool get hasOtherRoomAdmin {
    final myId = _currentUserId();
    final hostId = _resolvedHostId();
    bool isOther(String id) =>
        id.trim().isNotEmpty &&
        !_userIdsMatch(id, myId) &&
        !_userIdsMatch(id, hostId);
    return roomAdminIds.any(isOther) ||
        audioRoomSeats.any(
          (seat) =>
              seat.occupied &&
              seat.isAdmin &&
              !seat.isHost &&
              isOther(seat.userId),
        );
  }

  /// The host can go and leave the room to an admin.
  bool get canLeaveRoomToAdmin =>
      isAudioRoom &&
      isHost.value &&
      adminCanRunRoom.value &&
      !isInRoomPkActive &&
      hasOtherRoomAdmin;

  /// Zego ends a call once everybody else has left. An audio room that its
  /// admin can run stays open: the server says when it is over.
  bool get staysWhenAlone =>
      isAudioRoom && adminCanRunRoom.value && !_exitReported;

  void _applyRoomRunner(dynamic data) {
    if (data is! Map || !isAudioRoom || _exitReported) return;
    if (data['adminCanRunRoom'] is bool) {
      adminCanRunRoom.value = data['adminCanRunRoom'] == true;
    }
    if (!adminCanRunRoom.value) return;
    final admins = data['adminIds'];
    if (admins is List) {
      roomAdminIds.assignAll(admins.map((id) => id.toString().trim()));
    }
    // The host came back through the room list, which opens it as a guest.
    if (data['currentUserIsHost'] == true && !isHost.value) {
      isHost.value = true;
      _startSeatRequestPolling();
    }
    if (data['hostPresent'] is! bool) return;
    if (isHost.value &&
        data['hostPresent'] == false &&
        data['currentUserIsHost'] == true) {
      unawaited(_returnToOwnRoom());
    }
    final away = data['hostPresent'] == false && !isHost.value;
    final isFirst = !_hostPresenceKnown;
    _hostPresenceKnown = true;
    if (away == hostAway.value) return;
    hostAway.value = away;
    // Joining a room whose host is already away is not news.
    if (isFirst) return;
    _showRoomToast(
      away ? 'Host left' : 'Host is back',
      away
          ? 'The room stays open with its admin.'
          : 'The host is running the room again.',
    );
  }

  DateTime? _returnedToOwnRoomAt;
  var _leavingToAdmin = false;

  /// The server marks a host as away after 60 seconds without a connection, for
  /// example with the phone locked. Only joining again undoes that.
  Future<void> _returnToOwnRoom() async {
    if (_leavingToAdmin || _exitReported) return;
    final now = DateTime.now();
    final last = _returnedToOwnRoomAt;
    if (last != null && now.difference(last) < const Duration(seconds: 10)) {
      return;
    }
    _returnedToOwnRoomAt = now;
    await _roomRepo.joinRoom(
      roomId: audioRoomApiId,
      sessionType: 'audio_room',
      isShowLoader: false,
    );
  }

  Timer? _seatRequestPollTimer;
  final Set<String> _promptedSeatRequestIds = <String>{};
  void Function(Map<String, dynamic>)? _seatRequestSocketListener;
  void Function(Map<String, dynamic>)? _floorAudienceSocketListener;
  void Function(Map<String, dynamic>)? _userKickedSocketListener;
  void Function(String event, Map<String, dynamic> data)? _emojiSocketListener;
  void Function(String event, Map<String, dynamic> data)? _seatLockSocketListener;

  void _startSeatRequestPolling() {
    if (!_answersSeatRequests) return;
    _seatRequestPollTimer?.cancel();
    unawaited(_pollPendingSeatRequests(showDialogForNew: true));
    _seatRequestPollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (_exitReported || !_answersSeatRequests) {
        _stopSeatRequestPolling();
        return;
      }
      unawaited(_pollPendingSeatRequests(showDialogForNew: true));
    });
  }

  void _stopSeatRequestPolling() {
    _seatRequestPollTimer?.cancel();
    _seatRequestPollTimer = null;
  }

  Future<void> _pollPendingSeatRequests({bool showDialogForNew = false}) async {
    if (!_answersSeatRequests || _exitReported) return;
    final apiRoomId = audioRoomApiId.trim();
    if (apiRoomId.isEmpty) return;

    Map<String, dynamic>? response;
    try {
      response = await _roomRepo.listSeatRequests(
        roomId: apiRoomId,
        isShowLoader: false,
      );
    } catch (_) {
      return;
    }
    if (response == null) return;

    final data = response['data'];
    final raw = data is List
        ? data
        : (data is Map
              ? (data['items'] ?? data['requests'] ?? data['data'])
              : null);
    final list = raw is List
        ? raw
              .whereType<Map>()
              .map(
                (e) => PendingSeatRequest.fromMap(Map<String, dynamic>.from(e)),
              )
              .where((e) => e.requestId.isNotEmpty)
              .toList()
        : <PendingSeatRequest>[];

    pendingSeatRequests.assignAll(list);
    if (!showDialogForNew) return;

    for (final item in list) {
      if (_promptedSeatRequestIds.contains(item.requestId)) continue;
      _promptedSeatRequestIds.add(item.requestId);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(showSeatRequestHostDialog(item));
      });
    }
  }

  void _applySeatsMeta(dynamic data) {
    if (data is! Map) return;
    final map = Map<String, dynamic>.from(data);
    _applyRoomRunner(map);
    if (isActingHost && _seatRequestPollTimer == null) {
      _startSeatRequestPolling();
    }

    final hostId =
        map['host_id']?.toString().trim() ??
        map['hostId']?.toString().trim() ??
        '';
    if (hostId.isNotEmpty && receiverId.value.trim().isEmpty) {
      receiverId.value = hostId;
    }

    if (map.containsKey('viewer_follows_host') ||
        map.containsKey('viewerFollowsHost')) {
      viewerFollowsHost.value =
          map['viewer_follows_host'] == true ||
          map['viewerFollowsHost'] == true;
      isFollowingHost.value = viewerFollowsHost.value;
    }

    final placement =
        (map['my_placement'] ?? map['myPlacement'])?.toString().trim() ?? '';
    if (placement.isNotEmpty) {
      myPlacement.value = placement.toLowerCase();
    } else if (map.containsKey('my_placement') ||
        map.containsKey('myPlacement')) {
      myPlacement.value = '';
    }

    final floorRaw = map['floor_audience'] ?? map['floorAudience'];
    if (floorRaw is List) {
      _applyFloorAudience(
        floorRaw
            .whereType<Map>()
            .map((e) => FloorAudienceUser.fromMap(Map<String, dynamic>.from(e)))
            .where((e) => e.userId.isNotEmpty)
            .toList(),
      );
    }

    final pendingRaw =
        map['pending_seat_requests'] ?? map['pendingSeatRequests'];
    if (pendingRaw is List) {
      final parsed = pendingRaw
          .whereType<Map>()
          .map((e) => PendingSeatRequest.fromMap(Map<String, dynamic>.from(e)))
          .where((e) => e.requestId.isNotEmpty)
          .toList();
      pendingSeatRequests.assignAll(parsed);
      if (_answersSeatRequests) {
        for (final item in parsed) {
          if (_promptedSeatRequestIds.contains(item.requestId)) continue;
          _promptedSeatRequestIds.add(item.requestId);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            unawaited(showSeatRequestHostDialog(item));
          });
        }
      }
    }

    // Room-level follower PK block (badge restore when seat.pkBattle is absent).
    _applyActiveFollowerPkMeta(
      map['active_follower_pk'] ?? map['activeFollowerPk'],
    );

    SessionEarningsUtils.ingestRoomData(sessionEarnings, map);
    _ingestLiveTimeLog(map);
    if (sessionEarnings.displayCoins > 0) {
      _rememberHostSessionIfNeeded();
    }
  }

  /// Mirrors `active_follower_pk` onto the challenger's seat when seats lag.
  void _applyActiveFollowerPkMeta(dynamic raw) {
    if (raw is! Map) return;
    final meta = Map<String, dynamic>.from(raw);
    final battleId =
        (meta['battle_id'] ?? meta['battleId'] ?? meta['id'])
            ?.toString()
            .trim() ??
        '';
    final challengerId =
        (meta['challenger_user_id'] ??
                meta['challengerUserId'] ??
                meta['challenger_id'])
            ?.toString()
            .trim() ??
        '';
    final status = (meta['status']?.toString().trim() ?? '').toLowerCase();
    if (battleId.isEmpty || challengerId.isEmpty || status.isEmpty) return;

    final badge = AudioRoomPkBattleInfo(
      battleId: battleId,
      status: status,
      mode: 'audio_follower_pk',
      active:
          status == 'waiting_opponent' ||
          status == 'duration_pending' ||
          status == 'active',
      canJoin: status == 'waiting_opponent',
    );

    var changed = false;
    final next = audioRoomSeats.map((seat) {
      if (!_userIdsMatch(seat.userId, challengerId)) return seat;
      if (seat.pkBattle?.battleId == badge.battleId &&
          seat.pkBattle?.status == badge.status &&
          seat.pkBattle?.canJoin == badge.canJoin) {
        return seat;
      }
      changed = true;
      return seat.copyWith(pkBattle: badge);
    }).toList();
    if (changed) {
      _setAudioRoomSeats(next);
    }
  }

  /// Updates [floorAudience] and flies new joiners into the AppBar people badge.
  void _applyFloorAudience(List<FloorAudienceUser> next) {
    final previousIds = Set<String>.from(_knownFloorAudienceIds);
    final nextIds = next
        .map((e) => e.userId.trim())
        .where((e) => e.isNotEmpty)
        .toSet();

    floorAudience.assignAll(next);
    _knownFloorAudienceIds
      ..clear()
      ..addAll(nextIds);

    _syncPkLocalAudience();

    if (!_floorAudienceHydrated) {
      _floorAudienceHydrated = true;
      return;
    }

    final myId = _currentUserId();
    final newcomers = next.where((user) {
      final id = user.userId.trim();
      if (id.isEmpty || previousIds.contains(id)) return false;
      // Don't animate yourself joining into your own badge.
      if (myId.isNotEmpty && _userIdsMatch(id, myId)) return false;
      return true;
    }).toList();

    for (final user in newcomers.take(2)) {
      unawaited(_playFloorJoinFlyAnimation(user));
    }
  }

  /// Feeds this room's audience into the local PK side (opponent side needs API).
  void _syncPkLocalAudience() {
    if (!isInRoomPkActive || !Get.isRegistered<PkV1Controller>()) return;
    final pk = Get.find<PkV1Controller>();
    final pkSession = pk.session.value;
    final members = <PkAudienceMember>[];
    final seen = <String>{};

    final excludeIds = <String>{
      _resolvedHostId(),
      if (isHost.value) _currentUserId(),
      if (pkSession != null) pkSession.sideA.hostId,
      if (pkSession != null) pkSession.sideB.hostId,
    }.where((id) => id.isNotEmpty).toList();

    bool isExcluded(String userId) {
      final id = userId.trim();
      if (id.isEmpty) return true;
      for (final excluded in excludeIds) {
        if (_userIdsMatch(id, excluded)) return true;
      }
      return false;
    }

    void addMember({
      required String userId,
      required String name,
      String? avatar,
    }) {
      final id = userId.trim();
      // The API sends ids with dashes and Zego without: still one person.
      if (id.isEmpty || isExcluded(id)) return;
      if (!seen.add(ZegoLiveIdUtils.sanitizeUserId(id))) return;
      members.add(
        PkAudienceMember(
          userId: id,
          displayName: name.trim().isEmpty ? 'Viewer' : name.trim(),
          avatarUrl: (avatar ?? '').trim(),
        ),
      );
    }

    for (final user in floorAudience) {
      if (isExcluded(user.userId)) continue;
      addMember(userId: user.userId, name: user.name, avatar: user.avatarUrl);
    }
    for (final seat in audioRoomSeats) {
      if (!seat.occupied) continue;
      if (seat.role.toLowerCase() == 'host') continue;
      if (isExcluded(seat.userId)) continue;
      addMember(userId: seat.userId, name: seat.name, avatar: seat.avatarUrl);
    }
    for (final viewer in liveViewers) {
      if (viewer['isHost'] == true) continue;
      if (isHost.value && viewer['isCurrentUser'] == true) continue;
      final viewerId =
          (viewer['targetId'] ??
                  viewer['userId'] ??
                  viewer['user_id'] ??
                  viewer['id'] ??
                  '')
              .toString();
      if (isExcluded(viewerId)) continue;
      addMember(
        userId: viewerId,
        name:
            (viewer['name'] ??
                    viewer['displayName'] ??
                    viewer['username'] ??
                    'Viewer')
                .toString(),
        avatar:
            (viewer['avatarUrl'] ??
                    viewer['avatar'] ??
                    viewer['displayPicture'] ??
                    '')
                .toString(),
      );
    }

    pk.syncLocalRoomAudience(
      members,
      connected: isHost.value && isZegoConnected.value,
    );
  }

  /// Main live Express canvas. PK panes borrow preview/play, then hand it back.
  int? _liveExpressCanvasViewId;
  Future<void> Function()? _reattachLiveExpressCanvas;

  void attachLiveExpressCanvas(
    int viewId,
    Future<void> Function() reattach,
  ) {
    _liveExpressCanvasViewId = viewId;
    _reattachLiveExpressCanvas = reattach;
  }

  void detachLiveExpressCanvas(int viewId) {
    if (_liveExpressCanvasViewId != viewId) return;
    _liveExpressCanvasViewId = null;
    _reattachLiveExpressCanvas = null;
  }

  Future<void> restoreLiveExpressCanvas() async {
    // PK panes own the Express canvas until the battle ends. Restoring early
    // paints both hosts back onto the hidden full-screen view.
    if (isInRoomPkActive) return;
    final restore = _reattachLiveExpressCanvas;
    if (restore == null) return;
    try {
      await restore();
    } catch (_) {}
  }

  final Set<String> _pkExtraRooms = <String>{};

  /// True only after this live engine was created in multi-room mode.
  /// A second [loginRoom] in single-room mode leaves the live room and
  /// stops both PK cameras.
  bool liveExpressMultiRoom = false;

  /// Stream ids Zego has reported inside the live room we are logged into.
  final Set<String> expressRoomStreamIds = <String>{};

  /// Bumps when [expressRoomStreamIds] changes so PK panes retry playback.
  final expressRoomStreamsTick = 0.obs;

  /// Bumps when a played stream starts or fails.
  final pkExpressPlayTick = 0.obs;

  final Set<String> _pkPlayingStreams = <String>{};
  final Map<String, int> _pkPlayErrors = <String, int>{};

  void noteExpressRoomStreamUpdate({
    required String roomId,
    required ZegoUpdateType updateType,
    required List<String> streamIds,
  }) {
    final current = liveZegoRoomId.trim();
    final incoming = roomId.trim();
    if (current.isNotEmpty &&
        incoming.isNotEmpty &&
        incoming != current &&
        ZegoLiveIdUtils.sanitize(incoming) != current) {
      return;
    }
    for (final raw in streamIds) {
      final id = raw.trim();
      if (id.isEmpty) continue;
      if (updateType == ZegoUpdateType.Delete) {
        expressRoomStreamIds.remove(id);
        _pkPlayingStreams.remove(id);
      } else {
        expressRoomStreamIds.add(id);
      }
    }
    expressRoomStreamsTick.value++;
  }

  void noteExpressPlayerState({
    required String streamId,
    required ZegoPlayerState state,
    required int errorCode,
  }) {
    final id = streamId.trim();
    if (id.isEmpty) return;
    if (state == ZegoPlayerState.Playing && errorCode == 0) {
      _pkPlayingStreams.add(id);
      _pkPlayErrors.remove(id);
    } else if (errorCode != 0 || state == ZegoPlayerState.NoPlay) {
      _pkPlayingStreams.remove(id);
      if (errorCode != 0) _pkPlayErrors[id] = errorCode;
    }
    pkExpressPlayTick.value++;
  }

  bool pkExpressStreamIsPlaying(String streamId) {
    return _pkPlayingStreams.contains(streamId.trim());
  }

  int pkExpressPlayError(String streamId) {
    return _pkPlayErrors[streamId.trim()] ?? 0;
  }

  /// Joins [roomId] beside the current live room so the other host's stream
  /// can play. No-op unless this engine was created in multi-room mode.
  Future<void> ensurePkExpressRoomJoined(String roomId) async {
    if (!liveExpressMultiRoom || !isLiveStreamingSession) return;
    final target = roomId.trim();
    final currentRoom = liveZegoRoomId.trim();
    if (target.isEmpty || target == currentRoom) return;
    if (_pkExtraRooms.contains(target)) return;
    if (!Get.isRegistered<PkV1Controller>()) return;
    final bridge = Get.find<PkV1Controller>().rtcBridge.value;
    if (bridge == null) return;

    final userId = liveZegoUserId.trim().isNotEmpty
        ? liveZegoUserId.trim()
        : _currentUserId();
    if (userId.isEmpty) return;

    final inRoomA =
        currentRoom.isNotEmpty && currentRoom == bridge.hostA.roomId.trim();
    final token = (inRoomA
            ? bridge.audienceSubscription.tokenA
            : bridge.audienceSubscription.tokenB)
        .trim();
    try {
      final config = ZegoRoomConfig.defaultConfig()..isUserStatusNotify = true;
      if (liveZegoUseTokenMode && token.isNotEmpty) config.token = token;
      final result = await ZegoExpressEngine.instance.loginRoom(
        target,
        ZegoUser(userId, userId),
        config: config,
      );
      if (result.errorCode == 0) {
        _pkExtraRooms.add(target);
      }
    } catch (_) {}
  }

  Future<void> leavePkBridgeRoom() async {
    final rooms = List<String>.from(_pkExtraRooms);
    _pkExtraRooms.clear();
    _pkPlayingStreams.clear();
    _pkPlayErrors.clear();
    for (final room in rooms) {
      if (room.isEmpty || room == liveZegoRoomId.trim()) continue;
      try {
        await ZegoExpressEngine.instance.logoutRoom(room);
      } catch (_) {}
    }
  }

  bool _pkIdsMatch(String a, String b) {
    final left = a.trim();
    final right = b.trim();
    if (left.isEmpty || right.isEmpty) return false;
    if (left == right) return true;
    final sanitizedLeft = ZegoLiveIdUtils.sanitizeUserId(left);
    final sanitizedRight = ZegoLiveIdUtils.sanitizeUserId(right);
    return sanitizedLeft.isNotEmpty && sanitizedLeft == sanitizedRight;
  }

  /// True when this PK pane is the logged-in host who is publishing.
  bool pkPaneIsLocalPublisher(String hostUserId) {
    if (!isHost.value) return false;
    return _pkIdsMatch(hostUserId, _currentUserId()) ||
        _pkIdsMatch(hostUserId, liveZegoUserId);
  }

  bool _sameZegoRoom(String a, String b) {
    final left = a.trim();
    final right = b.trim();
    if (left.isEmpty || right.isEmpty) return false;
    if (left == right) return true;
    final sanitizedLeft = ZegoLiveIdUtils.sanitize(left);
    final sanitizedRight = ZegoLiveIdUtils.sanitize(right);
    return sanitizedLeft == sanitizedRight;
  }

  /// Stream id to play for a PK host who is not the local publisher.
  ///
  /// Zego can play another room's RTC stream by stream id under the same app,
  /// without logging into that room. Hosts and audience both use this so each
  /// pane shows a camera, not the profile photo.
  String pkExpressStreamIdForHost(String hostUserId) {
    if (pkPaneIsLocalPublisher(hostUserId)) return '';
    // Read so PK panes rebuild when a stream is added, looked up, or the
    // bridge arrives.
    final _ = expressRoomStreamsTick.value;
    if (!isLiveStreamingSession) return _pkPartyRoomStreamForHost(hostUserId);

    final publish = livePublishStreamId.trim();
    final play = livePlayStreamId.trim();
    if (_pkIdsMatch(hostUserId, _resolvedHostId())) {
      if (play.isNotEmpty) return play;
    }
    if (!Get.isRegistered<PkV1Controller>()) return '';
    final pk = Get.find<PkV1Controller>();
    final bridge = pk.rtcBridge.value;
    if (bridge == null) {
      // PK_RTC_BRIDGE can be late or missing. The session still names both
      // hosts and their rooms, which is enough to find the other camera.
      final side = _pkSessionHostEntry(hostUserId);
      if (side != null) {
        final stream = _pkHostPublishStream(side);
        if (stream.isNotEmpty && stream != publish) return stream;
      }
      return _opponentStreamAlreadyInRoom(publish);
    }

    final streamA = _pkHostPublishStream(bridge.hostA);
    final streamB = _pkHostPublishStream(bridge.hostB);
    final matched = _pkIdsMatch(hostUserId, bridge.hostA.hostId)
        ? streamA
        : _pkIdsMatch(hostUserId, bridge.hostB.hostId)
        ? streamB
        : '';
    if (matched.isNotEmpty && matched != publish) return matched;

    // Host ids on the session and the bridge can differ. The camera we still
    // need is the bridge stream that is not already this room's host.
    final room = liveZegoRoomId.trim();
    final aIsHere =
        _sameZegoRoom(room, bridge.hostA.roomId) ||
        streamA == publish ||
        streamA == play;
    final bIsHere =
        _sameZegoRoom(room, bridge.hostB.roomId) ||
        streamB == publish ||
        streamB == play;
    if (aIsHere && !bIsHere && streamB.isNotEmpty && streamB != publish) {
      return streamB;
    }
    if (bIsHere && !aIsHere && streamA.isNotEmpty && streamA != publish) {
      return streamA;
    }

    final relayA = bridge.audienceSubscription.roomAStreamToPlay.trim();
    final relayB = bridge.audienceSubscription.roomBStreamToPlay.trim();
    if (_sameZegoRoom(room, bridge.hostA.roomId) &&
        relayA.isNotEmpty &&
        relayA != publish &&
        relayA != play) {
      return relayA;
    }
    if (_sameZegoRoom(room, bridge.hostB.roomId) &&
        relayB.isNotEmpty &&
        relayB != publish &&
        relayB != play) {
      return relayB;
    }
    if (!aIsHere && streamA.isNotEmpty && streamA != publish) return streamA;
    if (!bIsHere && streamB.isNotEmpty && streamB != publish) return streamB;
    return _opponentStreamAlreadyInRoom(publish);
  }

  /// Video party room PK. The host of this room is shown by the group call
  /// view, so only the other room's host gets a stream id here.
  ///
  /// Party rooms publish through ZegoUIKit as `{roomId}_{userId}_main`, not
  /// the live `stream_ls…` id.
  String _pkPartyRoomStreamForHost(String hostUserId) {
    final host = _pkBridgeHostEntry(hostUserId) ??
        _pkSessionHostEntry(hostUserId);
    if (host == null) return '';
    final hostRoom = host.roomId.trim();
    if (hostRoom.isEmpty || _sameZegoRoom(hostRoom, roomId.value)) return '';
    final user = host.hostId.trim();
    if (user.isEmpty) return '';
    // A live-stream opponent is on another Zego app and cannot be played here.
    if (ZegoLiveIdUtils.sanitize(hostRoom).startsWith('ls')) return '';
    final explicit = host.streamId.trim();
    if (explicit.endsWith('_main')) return explicit;
    return '${hostRoom}_${ZegoLiveIdUtils.sanitizeUserId(user)}_main';
  }

  PkRtcHostStream? _pkBridgeHostEntry(String hostUserId) {
    if (!Get.isRegistered<PkV1Controller>()) return null;
    final bridge = Get.find<PkV1Controller>().rtcBridge.value;
    if (bridge == null) return null;
    if (_pkIdsMatch(hostUserId, bridge.hostA.hostId)) return bridge.hostA;
    if (_pkIdsMatch(hostUserId, bridge.hostB.hostId)) return bridge.hostB;
    return null;
  }

  /// Host and room from the PK session, shaped like a bridge entry.
  PkRtcHostStream? _pkSessionHostEntry(String hostUserId) {
    if (!Get.isRegistered<PkV1Controller>()) return null;
    final session = Get.find<PkV1Controller>().session.value;
    if (session == null) return null;
    for (final side in [session.sideA, session.sideB]) {
      if (!_pkIdsMatch(hostUserId, side.hostId)) continue;
      return PkRtcHostStream(
        hostId: side.hostId,
        displayName: side.displayName,
        avatarUrl: side.avatarUrl,
        roomId: side.roomId,
        streamId: '',
        rtcToken: '',
        appId: 0,
        role: 'publisher',
      );
    }
    return null;
  }

  /// The live stream this host is publishing.
  ///
  /// Uses the bridge id when sent. Otherwise builds the
  /// `stream_{zegoLiveId}_{user}` id every live host publishes. PK payloads
  /// usually carry the backend room UUID, not the `ls_…` Zego room, so the
  /// Zego room is then looked up from the live list.
  String _pkHostPublishStream(PkRtcHostStream host) {
    final explicit = host.streamId.trim();
    if (explicit.isNotEmpty) return explicit;
    final hostId = host.hostId.trim();
    if (hostId.isEmpty) return '';
    final room = host.roomId.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '');
    if (room.startsWith('ls')) {
      final safeRoom = room.length > 128 ? room.substring(0, 128) : room;
      return 'stream_${safeRoom}_${ZegoLiveIdUtils.sanitizeUserId(hostId)}';
    }
    final cached =
        _pkLiveStreamByHost[hostId] ?? _pkLiveStreamByHost[host.roomId.trim()];
    if (cached != null && cached.isNotEmpty) return cached;
    unawaited(_lookupPkLiveStream(host));
    return '';
  }

  /// Live stream ids found for PK hosts, keyed by host id and room id.
  final Map<String, String> _pkLiveStreamByHost = <String, String>{};
  final Map<String, DateTime> _pkLiveStreamLookupAt = <String, DateTime>{};

  /// Finds [host]'s live in `GET /api/live-streaming/list` and stores the
  /// stream it publishes. Retries at most every 8 seconds while unresolved.
  Future<void> _lookupPkLiveStream(PkRtcHostStream host) async {
    final hostId = host.hostId.trim();
    final hostRoom = host.roomId.trim();
    if (hostId.isEmpty) return;
    final now = DateTime.now();
    final last = _pkLiveStreamLookupAt[hostId];
    if (last != null && now.difference(last).inSeconds < 8) return;
    _pkLiveStreamLookupAt[hostId] = now;

    String? text(Map<String, dynamic> map, List<String> keys) {
      for (final key in keys) {
        final value = map[key]?.toString().trim() ?? '';
        if (value.isNotEmpty && value != 'null') return value;
      }
      return null;
    }

    const pageSize = 50;
    try {
      for (var page = 1; page <= 4; page++) {
        final body = await _roomRepo.listLiveStreaming(
          page: page,
          limit: pageSize,
          isShowLoader: false,
        );
        final data = body?['data'];
        final items = data is List
            ? data
            : data is Map && data['items'] is List
            ? data['items'] as List
            : const [];
        for (final raw in items) {
          if (raw is! Map) continue;
          final item = Map<String, dynamic>.from(raw);
          final zego = item['zegoStreaming'] is Map
              ? Map<String, dynamic>.from(item['zegoStreaming'] as Map)
              : const <String, dynamic>{};
          final itemHost =
              text(item, const ['hostId', 'host_id', 'userId', 'user_id']) ??
              '';
          final roomIds = [
            for (final key in const [
              'id',
              'room_id',
              'roomId',
              'liveStreamingId',
              'live_streaming_id',
              'zegoLiveId',
              'zego_live_id',
            ])
              item[key]?.toString().trim() ?? '',
          ];
          final sameRoom = hostRoom.isNotEmpty && roomIds.contains(hostRoom);
          if (!sameRoom && !_pkIdsMatch(itemHost, hostId)) continue;

          var stream =
              text(item, const ['hostStreamId', 'host_stream_id']) ??
              text(zego, const ['hostStreamId', 'host_stream_id']) ??
              '';
          if (stream.isEmpty) {
            final liveId =
                text(item, const [
                  'zegoLiveId',
                  'zego_live_id',
                  'liveStreamingId',
                  'live_streaming_id',
                ]) ??
                text(zego, const ['roomId', 'room_id', 'liveId']) ??
                '';
            if (liveId.isEmpty) continue;
            final user = itemHost.isNotEmpty ? itemHost : hostId;
            stream =
                'stream_${ZegoLiveIdUtils.sanitize(liveId)}_'
                '${ZegoLiveIdUtils.sanitizeUserId(user)}';
          }
          _pkLiveStreamByHost[hostId] = stream;
          if (hostRoom.isNotEmpty) _pkLiveStreamByHost[hostRoom] = stream;
          debugPrint('PK opponent live stream for $hostId: $stream');
          expressRoomStreamsTick.value++;
          return;
        }
        if (items.length < pageSize) break;
      }
    } catch (_) {}
  }

  /// A stream in this room that is not the host already on camera.
  String _opponentStreamAlreadyInRoom(String publish) {
    final play = livePlayStreamId.trim();
    for (final id in expressRoomStreamIds) {
      final stream = id.trim();
      if (stream.isEmpty || stream == publish || stream == play) continue;
      return stream;
    }
    return '';
  }

  /// Room id for `ZegoPlayerConfig.roomID` when playing a PK stream.
  ///
  /// Zego ignores it in single-room mode and, in multi-room mode, only
  /// accepts a room we are logged into. The other host's stream plays by id
  /// from the room we are already in, so this live and its camera stay up.
  String pkExpressRoomIdForStream(String streamId) {
    if (!isLiveStreamingSession) return roomId.value.trim();
    return liveZegoRoomId.trim();
  }

  /// Ensures host media is ready when PK battle starts.
  ///
  /// Video rooms: force camera + mic on for live PK panes.
  /// Audio rooms: voice-only — keep camera off (avatar/cover panes only).
  /// Live streams and video rooms keep both hosts on camera for the whole PK.
  bool get pkRequiresHostVideo => isLiveStreamingSession || isVideoRoom;

  void ensurePkHostVideoReady() {
    if (!isHost.value) return;
    if (!pkRequiresHostVideo) {
      _ensurePkHostMicOnly();
      Future.delayed(const Duration(milliseconds: 400), _ensurePkHostMicOnly);
      Future.delayed(const Duration(milliseconds: 1000), _ensurePkHostMicOnly);
      return;
    }
    _turnOnPkHostMedia();
    Future.delayed(const Duration(milliseconds: 400), _turnOnPkHostMedia);
    Future.delayed(const Duration(milliseconds: 1000), _turnOnPkHostMedia);
    Future.delayed(const Duration(milliseconds: 2000), _turnOnPkHostMedia);
  }

  /// Audio-room PK: mic on, camera stays off.
  void _ensurePkHostMicOnly() {
    if (!isHost.value || !isAudioRoom) return;
    try {
      ZegoUIKit().turnMicrophoneOn(true);
      ZegoUIKit().turnCameraOn(false);
      isMicMuted.value = false;
      isCameraOff.value = true;
      _pkForcedCameraOn = false;
    } catch (_) {}
  }

  void _turnOnPkHostMedia() {
    if (!isHost.value) return;
    // Audio-room PK stays voice-only. Live and video-room PK keep cameras on.
    if (!pkRequiresHostVideo) {
      _ensurePkHostMicOnly();
      return;
    }
    if (isLiveStreamingSession) {
      // Standalone live runs on Zego Express (not the prebuilt controller);
      // the live view applies isCameraOff through enableCamera.
      isCameraOff.value = false;
      try {
        unawaited(
          ZegoExpressEngine.instance.enableCamera(true).catchError((_) {}),
        );
      } catch (_) {}
      return;
    }
    try {
      if (isAudioVideoRoom) {
        // Party video rooms use the group-call Zego engine (not live-streaming).
        ZegoUIKit().turnCameraOn(true);
        ZegoUIKit().turnMicrophoneOn(true);
        isCameraOff.value = false;
        isMicMuted.value = false;
        _pkForcedCameraOn = true;
        unawaited(setPartyCamera(true));
        return;
      }
      // Live-stream host path.
      final av = ZegoUIKitPrebuiltLiveStreamingController().audioVideo;
      av.camera.turnOn(true);
      av.microphone.turnOn(true);
      isCameraOff.value = false;
      isMicMuted.value = false;
      _pkForcedCameraOn = true;
    } catch (_) {
      // Engine may still be warming up; retries from ensurePkHostVideoReady cover it.
    }
  }

  /// After PK ends, turn camera back off for audio rooms (voice-only again).
  void restoreCameraAfterPk() {
    if (!_pkForcedCameraOn) return;
    _pkForcedCameraOn = false;
    if (isVideoRoom) return;
    try {
      if (isAudioVideoRoom) {
        ZegoUIKit().turnCameraOn(false);
      } else {
        ZegoUIKitPrebuiltLiveStreamingController().audioVideo.camera.turnOn(
          false,
        );
      }
      isCameraOff.value = true;
    } catch (_) {}
  }

  Future<void> _playFloorJoinFlyAnimation(FloorAudienceUser user) async {
    try {
      await AvatarFlyOverlay.show(
        targetKey: floorAudienceBadgeKey,
        name: user.name.trim().isEmpty ? 'Guest' : user.name.trim(),
        avatarUrl: user.avatarUrl,
      );
    } catch (_) {}
  }

  /// Host: turn on join approval + poll pending join requests.
  /// Kept for live-stream / legacy; party rooms use [_bootstrapPartyRoomRealtime].
  // ignore: unused_element
  Future<void> _bootstrapHostJoinApproval() async {
    await _ensureJoinApprovalEnabled();
    await UserRealtimeSocketService.ensureConnected();
    final apiRoomId = audioRoomApiId.trim().isNotEmpty
        ? audioRoomApiId.trim()
        : roomId.value.trim();
    if (apiRoomId.isNotEmpty && Get.isRegistered<UserRealtimeSocketService>()) {
      await Get.find<UserRealtimeSocketService>().joinRoomChannel(apiRoomId);
    }
    _startJoinRequestPolling();
  }

  Future<void> _ensureJoinApprovalEnabled() async {
    final apiRoomId = audioRoomApiId.trim().isNotEmpty
        ? audioRoomApiId.trim()
        : roomId.value.trim();
    if (apiRoomId.isEmpty) return;

    if (!joinApprovalRequired.value) {
      joinApprovalRequired.value = true;
      _roomData['joinApprovalRequired'] = true;
    }

    try {
      final response = await _roomRepo.updateRoomSettings(
        roomId: apiRoomId,
        joinApprovalRequired: true,
        isShowLoader: false,
      );
      if (JoinApprovalService.isApiSuccess(response)) {
        setJoinApprovalRequired(true);
      }
    } catch (_) {
      // Settings API may be unavailable; polling + create flag still help.
    }
  }

  void _startJoinRequestPolling() {
    if (!isHost.value) return;
    _joinRequestPollTimer?.cancel();
    unawaited(_pollPendingJoinRequests(showDialogForNew: true));
    _joinRequestPollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (_exitReported || !isHost.value) {
        _stopJoinRequestPolling();
        return;
      }
      unawaited(_pollPendingJoinRequests(showDialogForNew: true));
    });
  }

  void _stopJoinRequestPolling() {
    _joinRequestPollTimer?.cancel();
    _joinRequestPollTimer = null;
  }

  Future<void> _pollPendingJoinRequests({bool showDialogForNew = false}) async {
    if (!isHost.value || _exitReported) return;
    final apiRoomId = audioRoomApiId.trim().isNotEmpty
        ? audioRoomApiId.trim()
        : roomId.value.trim();
    if (apiRoomId.isEmpty) return;

    Map<String, dynamic>? response;
    try {
      response = await _roomRepo.listJoinRequests(
        roomId: apiRoomId,
        status: 'pending',
        isShowLoader: false,
      );
    } catch (_) {
      return;
    }
    if (response == null) return;

    final data = response['data'];
    final map = data is Map
        ? Map<String, dynamic>.from(data)
        : <String, dynamic>{};
    final raw = map['items'] ?? map['requests'] ?? data;
    final list = raw is List
        ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];

    for (final item in list) {
      final requestId =
          item['request_id']?.toString().trim() ??
          item['requestId']?.toString().trim() ??
          '';
      if (requestId.isEmpty) continue;

      upsertPendingJoinRequest({
        ...item,
        'request_id': requestId,
        'room_id':
            item['room_id']?.toString() ??
            item['roomId']?.toString() ??
            apiRoomId,
        'status': 'pending',
        'type': 'join_request',
      });

      if (!showDialogForNew || _promptedJoinRequestIds.contains(requestId)) {
        continue;
      }
      _promptedJoinRequestIds.add(requestId);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(
          JoinRequestInAppBanner.tryShowFromMap({
            ...item,
            'type': 'join_request',
            'request_id': requestId,
            'room_id':
                item['room_id']?.toString() ??
                item['roomId']?.toString() ??
                apiRoomId,
          }),
        );
      });
    }
  }

  void _hydrateRoomBackground() {
    final url = ApiImageUtils.normalize(
      readRoomField(_roomData, [
        'backgroundImage',
        'background_image',
        'backgroundUrl',
        'background_url',
      ]),
    );
    final id = readRoomField(_roomData, ['backgroundId', 'background_id']);
    roomBackgroundUrl.value = (url != null && url.isNotEmpty) ? url : null;
    roomBackgroundId.value = (id != null && id.isNotEmpty) ? id : null;
  }

  void _hydrateHostProfile() {
    final session = Get.isRegistered<UserSessionController>()
        ? Get.find<UserSessionController>()
        : null;

    hostName.value = resolveHostName(
      isHost: isHost.value,
      sessionName: session?.displayName ?? '',
      roomData: _roomData,
    );
    hostAvatarUrl.value = resolveHostAvatarUrl(
      isHost: isHost.value,
      sessionAvatarUrl: session?.displayPictureUrl,
      roomData: _roomData,
    );
    hostAvatarFrameUrl.value = resolveHostAvatarFrameUrl(
      isHost: isHost.value,
      sessionFrameUrl: session?.profileFrameUrl,
      roomData: _roomData,
    );
    streamTitle.value =
        readRoomField(_roomData, ['name', 'title', 'streamName']) ??
        hostName.value;

    final engagement = readEngagementCount(_roomData);
    likesLabel.value = formatCompactCount(engagement);

    if (receiverId.value.trim().isEmpty) {
      final hostId = resolveHostId(_roomData);
      if (hostId != null) receiverId.value = hostId;
    }
    if (isHost.value && session != null && receiverId.value.trim().isEmpty) {
      receiverId.value = session.userId;
    }

    final following =
        _roomData['isFollowing'] == true ||
        _roomData['isFollowed'] == true ||
        readNestedHost(_roomData)?['isFollowing'] == true;
    isFollowingHost.value = following;
  }

  Future<void> loadWalletBalance() async {
    final response = await _economyRepo.getWalletBalances(isShowLoader: false);
    final data = response?['data'];
    if (isEconomyApiSuccess(response) && data is Map) {
      coinsBalance.value = parseWalletAmount(
        data['coins'] ?? data['coin'] ?? data['balance'] ?? data['coinBalance'],
      );
      diamondsBalance.value = giftSpendDiamonds(data);
    }
  }

  /// Fresh wallet `diamonds` for the gift-send check. Coins are left as-is.
  Future<int> _giftSpendDiamondsFromWallet() async {
    final response = await _economyRepo.getWalletBalances(isShowLoader: false);
    final data = response?['data'];
    if (isEconomyApiSuccess(response) && data is Map) {
      final diamonds = giftSpendDiamonds(data);
      diamondsBalance.value = diamonds;
      return diamonds;
    }
    return diamondsBalance.value;
  }

  void _seedSessionEarningsFromRoom() {
    SessionEarningsUtils.ingestRoomData(sessionEarnings, _roomData);
    _rememberHostSessionIfNeeded();
  }

  void _rememberHostSessionIfNeeded() {
    final coins = sessionEarnings.displayCoins;
    if (coins <= 0) return;
    HostSessionRoomStore.remember(audioRoomApiId, coins);
    HostSessionRoomStore.remember(roomId.value, coins);
  }

  /// Audience leave/rejoin creates a new tracker at 0 — restore host AppBar total.
  void _restoreHostSessionIfNeeded() {
    if (sessionEarnings.displayCoins > 0) {
      _rememberHostSessionIfNeeded();
      return;
    }
    final cached = [
      HostSessionRoomStore.peek(audioRoomApiId),
      HostSessionRoomStore.peek(roomId.value),
    ].fold<int>(0, (max, value) => value > max ? value : max);
    if (cached <= 0) return;
    sessionEarnings.setFromTotals(
      coins: cached,
      diamonds: sessionEarnings.diamondsEarned.value,
    );
  }

  String get _sessionEarningsType {
    if (isLiveStreamingSession) return 'live_stream';
    if (isVideoRoom) return 'video_room';
    return 'audio_room';
  }

  String _resolvedHostId() {
    return resolveHostId(_roomData) ?? receiverId.value.trim();
  }

  bool _seatIsRoomHost(AudioRoomSeatModel seat) {
    if (seat.isHost) return true;
    return _userIdsMatch(seat.userId, _resolvedHostId());
  }

  int _sessionCoinsForUserId(String userId) {
    final id = userId.trim();
    if (id.isEmpty) return 0;
    final direct = seatSessionCoins[id];
    if (direct != null) return direct;
    for (final entry in seatSessionCoins.entries) {
      if (_userIdsMatch(entry.key, id)) return entry.value;
    }
    return 0;
  }

  /// Seat chip: 0 on join, then this-visit gift credits. Host stays on seat 1.
  int sessionCoinsForSeat(AudioRoomSeatModel seat) {
    if (!shouldShowSeatSessionCoins(seat)) return 0;
    return _sessionCoinsForUserId(seat.userId);
  }

  bool shouldShowSeatSessionCoins(AudioRoomSeatModel seat) {
    return seat.occupied && seat.userId.trim().isNotEmpty;
  }

  void _setAudioRoomSeats(
    List<AudioRoomSeatModel> seats, {
    bool syncLocksFromSeats = true,
  }) {
    if (syncLocksFromSeats) {
      for (final seat in seats) {
        // Seat 1 is the host seat. A fetch cannot lock it.
        if (seat.seatNo <= 1) continue;
        if (seat.isLocked) {
          _portalLockedSeatNos.add(seat.seatNo);
        } else {
          _portalLockedSeatNos.remove(seat.seatNo);
        }
      }
    }
    final next = _withPortalSeatLocks(seats);
    audioRoomSeats.assignAll(next);
    _syncSeatSessionOccupants(next);
  }

  /// Bulk lock from the app or the User Portal.
  ///
  /// Seats 2..N lock when [lockAll] is true or their number is listed.
  /// Seat 1 stays open unless [lockAll] is true.
  void applyPortalSeatLocks({
    required bool lockAll,
    required List<int> lockedSeats,
  }) {
    _portalLockAll = lockAll;
    _portalLockedSeatNos.clear();
    if (lockAll) {
      for (final seat in audioRoomSeats) {
        if (seat.seatNo > 1) _portalLockedSeatNos.add(seat.seatNo);
      }
    } else {
      _portalLockedSeatNos.addAll(lockedSeats.where((seatNo) => seatNo > 1));
    }
    _setAudioRoomSeats(audioRoomSeats.toList(), syncLocksFromSeats: false);
  }

  List<AudioRoomSeatModel> _withPortalSeatLocks(
    List<AudioRoomSeatModel> seats,
  ) {
    return seats
        .map((seat) {
          // lockAll only forces the host seat here. Guest locks live in
          // the set, so a later unlock of one seat is not overwritten.
          final locked = audioSeatIsLocked(
            seatNo: seat.seatNo,
            lockAll: seat.seatNo <= 1 && _portalLockAll,
            lockedSeats: _portalLockedSeatNos,
          );
          if (seat.isLocked == locked) return seat;
          return seat.copyWith(isLocked: locked);
        })
        .toList(growable: false);
  }

  /// True when this voice-room seat should show the lock and reject a sit.
  bool isAudioSeatLocked(int seatNo) {
    for (final seat in audioRoomSeats) {
      if (seat.seatNo == seatNo) return seat.isLocked;
    }
    return audioSeatIsLocked(
      seatNo: seatNo,
      lockAll: seatNo <= 1 && _portalLockAll,
      lockedSeats: _portalLockedSeatNos,
    );
  }

  bool _isSeatLocked(int seatNo) => isAudioSeatLocked(seatNo);

  void showSeatLockedToast() {
    _showRoomToast(
      'Seat',
      'This seat is locked by the host/admin',
      isWarning: true,
    );
  }

  /// Host or room admin locks or unlocks a guest mic. Seat 1 stays the host seat.
  Future<void> setAudioSeatLocked({
    required int seatNo,
    required bool lock,
  }) async {
    if (!isAudioRoom || !canManageAudioRoomMembers) return;
    if (seatNo <= 1) {
      _showRoomToast(
        'Seat',
        'The host seat cannot be locked.',
        isWarning: true,
      );
      return;
    }
    final response = await _roomRepo.micAction(
      roomId: audioRoomApiId,
      seatId: seatNo,
      action: lock ? 'lock' : 'unlock',
      isShowLoader: true,
    );
    if (_isApiSuccess(response)) {
      await _applyMicActionSeatsResponse(response);
      _showRoomToast(
        'Seat',
        lock ? 'Seat $seatNo locked.' : 'Seat $seatNo unlocked.',
      );
      return;
    }
    _showRoomApiError(
      'Seat',
      response,
      lock ? 'Unable to lock this seat.' : 'Unable to unlock this seat.',
    );
  }

  /// `seat_updated` for one mic. A null user clears the person on that seat.
  void applySeatUpdated(Map<String, dynamic> seat) {
    final seatNo = int.tryParse(
          (seat['seatNo'] ?? seat['seatId'] ?? seat['seat_id'] ?? '')
              .toString(),
        ) ??
        0;
    if (seatNo <= 0) return;
    final locked = seatNo > 1 && _socketFlag(seat['isLocked'] ?? seat['locked']);
    final muted = _socketFlag(seat['isMuted'] ?? seat['muted']);
    final userRaw = seat['userId'] ?? seat['user_id'];
    final clearOccupant = userRaw == null || userRaw.toString().trim().isEmpty;
    if (seatNo > 1) {
      if (locked) {
        _portalLockedSeatNos.add(seatNo);
      } else {
        _portalLockedSeatNos.remove(seatNo);
      }
    }
    final next = audioRoomSeats
        .map((item) {
          if (item.seatNo != seatNo) return item;
          if (clearOccupant) {
            return AudioRoomSeatModel(
              seatNo: item.seatNo,
              isMuted: muted,
              isLocked: locked,
            );
          }
          return item.copyWith(isMuted: muted, isLocked: locked);
        })
        .toList(growable: false);
    _setAudioRoomSeats(next, syncLocksFromSeats: false);
  }

  bool _socketFlag(dynamic value) {
    if (value is bool) return value;
    final text = value?.toString().trim().toLowerCase() ?? '';
    return text == 'true' || text == '1';
  }

  /// True when a portal close/ban targets the room this screen is in.
  bool matchesPortalRoom(String? roomId, String? liveStreamingId) {
    bool hit(String? raw) {
      final id = raw?.trim() ?? '';
      if (id.isEmpty) return false;
      if (id == audioRoomApiId.trim()) return true;
      if (id == liveStreamingApiId.trim()) return true;
      if (id == this.roomId.value.trim()) return true;
      if (id == liveZegoRoomId.trim()) return true;
      return false;
    }

    if (!hit(roomId) && !hit(liveStreamingId)) return false;
    return true;
  }

  /// Monitor closed this live or room. Leaves Zego and this screen.
  /// Does not call the host end API — the portal already closed it.
  Future<void> forceClosedByPortal({
    required String reason,
    bool showDialog = true,
  }) async {
    if (_portalCloseStarted || _exitReported) return;
    _portalCloseStarted = true;
    _exitReported = true;
    _stopSeatRefreshPolling();
    await _stopZegoAfterPortalClose();
    if (Get.isBottomSheetOpen == true) Get.back();
    if (showDialog) {
      final message = reason.trim().isEmpty
          ? 'This room was closed.'
          : reason.trim();
      await CommonAppDialog.showGet<void>(
        title: 'Room closed',
        message: message,
        icon: Icons.videocam_off_rounded,
        iconAccent: AdminAgencyUi.rose,
        barrierDismissible: false,
        actions: const [
          CommonAppDialogAction(label: 'OK', isPrimary: true),
        ],
      );
    }
    await _closeLiveStreamLocally();
  }

  Future<void> _stopZegoAfterPortalClose() async {
    try {
      if (isLiveStreamingSession) {
        if (isHost.value) {
          await ZegoExpressEngine.instance.stopPublishingStream();
          await ZegoExpressEngine.instance.stopPreview();
        }
        final room = liveZegoRoomId.trim();
        if (room.isNotEmpty) {
          await ZegoExpressEngine.instance.logoutRoom(room);
        }
        return;
      }
      // Without an answer the closed room would stay on screen.
      await ZegoUIKit().leaveRoom().timeout(const Duration(seconds: 3));
    } catch (_) {}
  }

  /// Drop audience coins when they leave so a rejoin starts at 0.
  /// Host AppBar / host seat session is never cleared here.
  void _syncSeatSessionOccupants(List<AudioRoomSeatModel> seats) {
    final present = <String>{};
    for (final seat in seats) {
      final id = seat.userId.trim();
      if (seat.occupied && id.isNotEmpty) present.add(id);
    }
    final hostId = _resolvedHostId();

    var changed = false;
    final stale = seatSessionCoins.keys
        .where((id) => !present.any((live) => _userIdsMatch(live, id)))
        .toList();
    for (final id in stale) {
      if (hostId.isNotEmpty && _userIdsMatch(id, hostId)) continue;
      seatSessionCoins.remove(id);
      _seatCoinFlyKeys.remove(id);
      changed = true;
    }
    for (final id in present) {
      final already = seatSessionCoins.keys.any(
        (existing) => _userIdsMatch(existing, id),
      );
      if (!already) {
        seatSessionCoins[id] = 0;
        changed = true;
      }
    }
    if (changed) seatSessionCoins.refresh();
  }

  void _addSeatSessionCoins(String userId, int amount) {
    if (amount <= 0) return;
    final id = userId.trim();
    if (id.isEmpty) return;
    var key = id;
    for (final existing in seatSessionCoins.keys) {
      if (_userIdsMatch(existing, id)) {
        key = existing;
        break;
      }
    }
    seatSessionCoins[key] = (seatSessionCoins[key] ?? 0) + amount;
  }

  void _startSessionEarningsPolling() {
    _sessionEarningsTimer?.cancel();
    unawaited(_refreshSessionEarnings());
    _sessionEarningsTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_exitReported) {
        _stopSessionEarningsPolling();
        return;
      }
      unawaited(_refreshSessionEarnings());
    });
  }

  void _stopSessionEarningsPolling() {
    _sessionEarningsTimer?.cancel();
    _sessionEarningsTimer = null;
  }

  Future<void> _refreshSessionEarnings() async {
    if (_exitReported) return;
    final roomIds = _sessionEarningsRoomIds();
    if (roomIds.isEmpty) return;

    // Spec: room_id may be backend UUID or Zego live id — try both if needed.
    for (final roomApiId in roomIds) {
      if (_exitReported) return;
      final response = await _roomRepo.getSessionEarnings(
        roomId: roomApiId,
        sessionType: _sessionEarningsType,
        isShowLoader: false,
      );
      SessionEarningsUtils.ingestApiEnvelope(sessionEarnings, response);
      _ingestLiveTimeLog(response);
      debugPrint(
        '[session-earnings] room=$roomApiId type=$_sessionEarningsType '
        'display=${sessionEarnings.displayCoins} raw=$response',
      );
      if (sessionEarnings.displayCoins > 0) break;
    }
    // A total without the battle's gifts must not take them back.
    _creditPkEarnings();
    if (sessionEarnings.displayCoins > 0) {
      _rememberHostSessionIfNeeded();
    } else {
      _restoreHostSessionIfNeeded();
    }
  }

  Worker? _pkEarningsWorker;
  String _pkEarningsPkId = '';
  int _pkEarningsBase = 0;
  int _pkCoinsBase = 0;

  /// The least this host has earned, counting the battle's gifts.
  int _pkEarningsFloor = 0;

  /// PK gifts are announced for show only, so the host's own earnings stood
  /// still during a battle, at the top of the room and in the withdraw popup.
  void _followPkEarnings() {
    if (!Get.isRegistered<PkV1Controller>()) return;
    _pkEarningsWorker?.dispose();
    _creditPkEarnings();
    _pkEarningsWorker = everAll(
      Get.find<PkV1Controller>().coinSources,
      (_) => _creditPkEarnings(),
    );
  }

  /// Raises the earnings to at least what the battle brought. Never adds on top
  /// of a server total that has these gifts already.
  void _creditPkEarnings() {
    if (_exitReported) return;
    final pk = Get.isRegistered<PkV1Controller>()
        ? Get.find<PkV1Controller>()
        : null;
    final pkId = pk?.session.value?.pkId ?? '';
    if (pk != null && pkId.isNotEmpty) {
      final coins = pk.coinsOf(pk.defaultGiftSide);
      if (pkId != _pkEarningsPkId) {
        _pkEarningsPkId = pkId;
        _pkEarningsBase = sessionEarnings.displayCoins;
        _pkCoinsBase = coins;
      }
      _pkEarningsFloor = math.max(
        _pkEarningsFloor,
        _pkEarningsBase +
            GiftShareEconomics.netAfterCommission(coins - _pkCoinsBase),
      );
    }
    final missing = _pkEarningsFloor - sessionEarnings.displayCoins;
    if (missing <= 0) return;
    sessionEarnings.applyDelta(coins: missing);
    _rememberHostSessionIfNeeded();
  }

  /// Ids the session-earnings GET may accept (UUID first, then Zego channel).
  List<String> _sessionEarningsRoomIds() {
    final ids = <String>[];
    void add(String? value) {
      final id = value?.trim() ?? '';
      if (id.isEmpty || ids.contains(id)) return;
      ids.add(id);
    }

    add(audioRoomApiId);
    add(_extractBackendRoomId(_roomData));
    add(_roomData['room_id']?.toString());
    add(_roomData['roomId']?.toString());
    add(_roomData['zegoLiveId']?.toString());
    add(_roomData['channelName']?.toString());
    add(roomId.value);
    return ids;
  }

  void _applySessionEarningsFromGiftResponse({
    required Map<String, dynamic>? response,
    required int fallbackGiftPrice,
    required String scope,
    String? receiverId,
  }) {
    // Party rooms credit the host pill via [_bumpSeatDiamonds].
    if (isAudioVideoRoom) return;

    final hostId = _resolvedHostId();
    if (hostId.isEmpty) return;

    // Sender never earns. Room gifts credit peers via chat on live streams.
    final normalized = scope.trim().toLowerCase();
    if (normalized == 'room') return;

    SessionEarningsUtils.ingestGiftResponse(
      tracker: sessionEarnings,
      response: response,
      hostUserId: hostId,
      earnerUserId: hostId,
      hostReceivesRoomGifts: false,
      roomParticipantsEarn: false,
      fallbackGiftPrice: fallbackGiftPrice,
      scope: scope,
      receiverId: receiverId,
    );
  }

  /// Whether the room host earns from this gift (AppBar host session).
  bool _hostEarnsGift({
    required String scope,
    String? receiverId,
    String? senderId,
    List<String>? creditedUserIds,
  }) {
    final hostId = _resolvedHostId();
    if (hostId.isEmpty) return false;
    final from = senderId?.trim() ?? '';
    if (from.isNotEmpty && _userIdsMatch(from, hostId)) {
      return false;
    }

    if (creditedUserIds != null && creditedUserIds.isNotEmpty) {
      return creditedUserIds.any((id) => _userIdsMatch(id, hostId));
    }

    final normalized = scope.trim().toLowerCase();
    if (normalized == 'room') {
      if (isAudioVideoRoom) {
        return audioRoomSeats.any(
          (seat) => seat.occupied && _seatIsRoomHost(seat),
        );
      }
      return true;
    }
    final to = receiverId?.trim() ?? '';
    return to.isNotEmpty && _userIdsMatch(to, hostId);
  }

  /// Whether this occupied seat should receive this gift credit.
  bool _seatMatchesGiftCredit(
    AudioRoomSeatModel seat, {
    required String scope,
    String? receiverId,
    String? excludeUserId,
    List<String>? creditedUserIds,
  }) {
    if (!seat.occupied) return false;
    final exclude = excludeUserId?.trim() ?? '';
    if (exclude.isNotEmpty && _userIdsMatch(seat.userId, exclude)) {
      return false;
    }
    final credited = creditedUserIds
        ?.map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final normalized = scope.trim().toLowerCase();
    final targetId = normalized == 'room' ? '' : (receiverId?.trim() ?? '');
    if (normalized != 'room' &&
        targetId.isEmpty &&
        (credited == null || credited.isEmpty)) {
      return false;
    }
    final matchCredited =
        credited != null &&
        credited.isNotEmpty &&
        credited.any((id) => _userIdsMatch(id, seat.userId));
    final matchRoom =
        normalized == 'room' && (credited == null || credited.isEmpty);
    final matchUser =
        normalized != 'room' && _userIdsMatch(seat.userId, targetId);
    return matchCredited || matchRoom || matchUser;
  }

  /// Audience (non-host) seats that earned from this gift — coin-fly targets.
  List<String> _creditedAudienceSeatUserIds({
    required String scope,
    String? receiverId,
    String? excludeUserId,
    List<String>? creditedUserIds,
  }) {
    if (!isAudioVideoRoom) return const [];
    final hostId = _resolvedHostId();
    final ids = <String>[];
    for (final seat in audioRoomSeats) {
      if (!_seatMatchesGiftCredit(
        seat,
        scope: scope,
        receiverId: receiverId,
        excludeUserId: excludeUserId,
        creditedUserIds: creditedUserIds,
      )) {
        continue;
      }
      final userId = seat.userId.trim();
      if (userId.isEmpty) continue;
      if (hostId.isNotEmpty && _userIdsMatch(userId, hostId)) continue;
      if (ids.any((id) => _userIdsMatch(id, userId))) continue;
      ids.add(userId);
    }
    return ids;
  }

  /// Key on the on-stage tile so coins can land on that audience seat.
  GlobalKey seatCoinFlyKeyFor(String userId) {
    final id = userId.trim();
    return _seatCoinFlyKeys.putIfAbsent(
      id,
      () => GlobalKey(debugLabel: 'seatCoinFly_$id'),
    );
  }

  bool _luckyPreviewOpen = false;
  Future<void> _luckyRoomShare = Future<void>.value();
  LuckyGiftSession? _luckySession;
  String _luckyOwner = '';
  String _luckyToken = '';
  PkBattleSide? _luckyPkSide;
  final _luckySheetKey = GlobalKey();
  final _luckyTapSound = LuckyTapSound();

  /// One Lucky session for every send surface (Lucky sheet and Lucky gifts).
  Future<LuckyGiftSession?> _ensureLuckySession() async {
    final owner = _currentUserId();
    final token = await LocalStorage.shared.getToken();
    if (isClosed) return null;
    if (token.isEmpty || owner.isEmpty) {
      _showRoomToast(
        'Lucky gift not sent',
        'Please sign in again to send Lucky gifts.',
        isError: true,
      );
      return null;
    }
    // A new sign-in needs its own token, or every send is refused.
    if (_luckySession != null &&
        _luckyOwner == owner &&
        _luckyToken == token) {
      return _luckySession;
    }
    _luckySession?.dispose();
    _luckyOwner = owner;
    _luckyToken = token;
    _luckySession = LuckyGiftSession(
      repo: LuckyGiftRepo(),
      token: token,
      isOwner: () => !isClosed && _currentUserId() == owner,
      // The Lucky sheet shows this itself. Anywhere else it was never seen.
      onProblem: (message) {
        if (_luckyPreviewOpen) return;
        _showRoomToast('Lucky gift not sent', message, isError: true);
      },
      onSuccess: (gift, data, host) {
        _applyPkBattleFromEconomyGiftResponse({'data': data});
        if (!_luckyPreviewOpen) {
          _playLuckyGiftImageFly(gift: {'icon': gift.icon}, receiverId: host);
        }
        final reward = data['luckyReward'] is Map
            ? data['luckyReward'] as Map
            : {};
        final balance = readLuckyDiamondBalance(data);
        if (balance != null) {
          diamondsBalance.value = balance;
        }
        if (data['remaining_coins'] != null) {
          coinsBalance.value = parseWalletAmount(data['remaining_coins']);
        }
        final total = data['luckyRewardCoins'] ?? reward['rewardCoins'];
        final won = luckySendShouldBroadcast(data) && luckyRewardWasWon(data);
        if (won) {
          final wonTotal = parseWalletAmount(total);
          final tx =
              (data['transaction_id'] ??
                      data['transactionId'] ??
                      data['clientGiftId'])
                  ?.toString()
                  .trim() ??
              '';
          if (tx.isNotEmpty) _seenLuckyRewardIds.add(tx);
          _lastLocalLuckyWinKey = '${gift.name}|$wonTotal';
          _lastLocalLuckyWinAt = DateTime.now();
          chatMessages.add({
            'sender': 'You',
            'message': 'You won $wonTotal coins on ${gift.name}',
            'translation': '',
            'isTranslated': false,
            'isSystem': true,
          });
          // The sheet may already be closed when the win arrives.
          final context =
              _luckySheetKey.currentContext ?? Get.overlayContext;
          if (context != null && context.mounted) {
            LuckyDemoCelebration.show(
              context,
              reward: true,
              total: wonTotal,
              bonus: parseWalletAmount(
                data['luckyRewardBonus'] ?? reward['rewardBonus'],
              ),
              combo: parseWalletAmount(
                data['combo'] ??
                    reward['currentCombo'] ??
                    _luckySession?.combos[gift.id],
              ),
            );
          }
        }
        if (balance == null) {
          unawaited(
            loadWalletBalance().then((_) {
              if (!isClosed &&
                  _luckyOwner == owner &&
                  _luckySession?.busy == false) {
                _luckySession?.updateBalance(diamondsBalance.value);
              }
            }),
          );
        }
        if (luckySendShouldBroadcast(data)) {
          _luckyRoomShare = _luckyRoomShare
              .catchError((_) {})
              .then((_) => _shareLuckyGiftWithRoom(gift, data, host));
        }
      },
    )..balance = diamondsBalance.value;
    return _luckySession;
  }

  /// Sends a catalog lucky gift through `POST /api/gifts/lucky/send`.
  Future<void> _sendLuckyFromGiftMap(Map<String, String> gift) async {
    final session = await _ensureLuckySession();
    if (session == null || isClosed) return;
    final to = _luckyTarget(
      pkGiftSide.value,
      receiver: selectedGiftReceiverId.value,
    );
    session.tap(LuckyGift.fromJson(gift), host: to.host, channel: to.channel);
  }

  /// Who gets a Lucky gift, and the room it belongs to. In a PK battle that is
  /// the host of [side], the viewer's own team when none was picked. Otherwise
  /// it is [receiver], or the room's host when nobody was picked.
  ({String host, String channel}) _luckyTarget(
    PkBattleSide? side, {
    String? receiver,
  }) {
    final owner = _currentUserId();
    var host = receiver?.trim() ?? '';
    if (host.isEmpty) host = receiverId.value.trim();
    var channel = economyGiftRoomId;
    final pk = isInRoomPkActive && Get.isRegistered<PkV1Controller>()
        ? Get.find<PkV1Controller>()
        : null;
    final battle = pk?.session.value;
    if (pk != null && battle != null) {
      final team = side ?? pk.defaultGiftSide;
      final info = team == PkBattleSide.b ? battle.sideB : battle.sideA;
      if (info.hostId.trim().isNotEmpty) host = info.hostId.trim();
      if (team != pk.defaultGiftSide && info.roomId.trim().isNotEmpty) {
        channel = info.roomId.trim();
      }
    }
    // An empty host_id makes the server throw, so the signed-in user is sent.
    return (host: host.isEmpty ? owner : host, channel: channel);
  }

  /// Opens the room game picker. The room stays underneath the game.
  void openRoomGames() {
    final context = Get.context;
    final roomId = economyGiftRoomId.trim();
    final userId = _currentUserId().trim();
    if (context == null || !context.mounted) return;
    if (roomId.isEmpty || userId.isEmpty) {
      AppToast.showError(context, 'Stay in the room to open a game.');
      return;
    }
    Get.bottomSheet(
      SudGamePickerSheet(userId: userId, roomId: roomId),
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
    );
  }

  Future<void> openLuckyPreviewSheet({
    PkBattleSide? pkSide,
    String? receiver,
  }) async {
    if (_luckyPreviewOpen || isClosed) return;
    _luckyPreviewOpen = true;
    _luckyPkSide = pkSide;
    try {
      final session = await _ensureLuckySession();
      if (session == null) return;
      _luckyTapSound.open();
      _luckySession!.resetPreview();
      unawaited(_luckySession!.load());
      // The balance may have changed since the last Lucky send, for example
      // after a recharge.
      session.updateBalance(diamondsBalance.value);
      unawaited(
        loadWalletBalance().then((_) {
          if (!isClosed && identical(_luckySession, session) && !session.busy) {
            session.updateBalance(diamondsBalance.value);
          }
        }),
      );
      await Get.bottomSheet<void>(
        LuckyPreviewSheet(
          key: _luckySheetKey,
          session: session,
          onSoundStart: (gift) {
            _luckyTapSound.arm(
              gift.name,
              _luckySession!.gifts.indexWhere((g) => g.id == gift.id),
            );
          },
          onSoundStop: _luckyTapSound.release,
          onSelected: (gift, origin) {
            // Visual repetitions never repeat the API request or coin charge.
            // Get.context belongs to Navigator itself, above its Overlay.
            // Resolve effects from the mounted sheet inside that Overlay.
            final continued = _luckySession!.continuesFromLastTap(gift.id);
            final context = _luckySheetKey.currentContext;
            if (context != null && context.mounted) {
              // Coins stay on their own overlay. They must not block the gift flight.
              if (!continued && !LuckyDemoCelebration.rewardVisible) {
                LuckyDemoCelebration.show(context, reward: false);
              }
              final size = MediaQuery.sizeOf(context);
              LuckyGiftTrail.show(
                context,
                origin: origin,
                target: Offset(
                  size.width / 2,
                  MediaQuery.paddingOf(context).top + size.height * .19,
                ),
                icon: gift.icon,
              );
            }

            final to = _luckyTarget(_luckyPkSide, receiver: receiver);
            _luckySession!.tap(gift, host: to.host, channel: to.channel);
          },
        ),
        backgroundColor: Colors.transparent,
        isScrollControlled: true,
      );
    } finally {
      _luckyTapSound.close();
      _luckySession?.cancelQueued();
      _luckyPreviewOpen = false;
    }
  }

  /// Announces a paid lucky send on the same channel a normal gift uses.
  ///
  /// Peers already play `🎁` chat lines. This does not charge again and does
  /// not change the normal gift send path.
  Future<void> _shareLuckyGiftWithRoom(
    LuckyGift gift,
    Map data,
    String host,
  ) async {
    if (isClosed) return;
    final reward = data['luckyReward'] is Map ? data['luckyReward'] as Map : {};
    final catalogGift = <String, String>{
      'id': gift.id,
      'name': gift.name,
      'icon': gift.icon,
      'animationUrl': gift.animation,
      'soundUrl': gift.sound ?? '',
    };
    final response = <String, dynamic>{'data': data};
    final animationUrl = GiftMediaUtils.animationUrlFromResponse(
      response,
      catalogGift,
    );
    final soundUrl = GiftMediaUtils.soundUrlFromResponse(response, catalogGift);
    final combo = parseWalletAmount(
      data['combo'] ?? reward['currentCombo'] ?? 1,
    );
    final hit =
        (data['transaction_id'] ??
                data['transactionId'] ??
                data['clientGiftId'] ??
                '${gift.id}-$combo-${DateTime.now().microsecondsSinceEpoch}')
            .toString();
    final giftLabel = GiftMediaUtils.buildChatLabel(
      giftName: gift.name,
      giftIcon: gift.icon,
      animationUrl: animationUrl,
      soundUrl: soundUrl,
      scope: 'user',
      senderId: _currentUserId(),
      receiverId: host,
      giftId: gift.id,
      comboIndex: combo < 1 ? 1 : combo,
      comboTotal: 99,
      hitId: hit,
      displayOnly: true,
    );
    try {
      final sentOk = isLiveStreamingSession
          ? await _sendExpressLiveMessage(giftLabel)
          : await ZegoUIKit().sendInRoomMessage(giftLabel);
      if (!sentOk && !isLiveStreamingSession) {
        chatMessages.add({
          'sender': 'You',
          'message': stripGiftAnimMarker(giftLabel),
          'translation': '',
          'isTranslated': false,
          'isSystem': true,
        });
      }
    } catch (_) {
      chatMessages.add({
        'sender': 'You',
        'message': stripGiftAnimMarker(giftLabel),
        'translation': '',
        'isTranslated': false,
        'isSystem': true,
      });
    }
  }

  /// Lucky gift images use the same flight as coins, aimed at this person.
  void _playLuckyGiftImageFly({
    required Map<String, String> gift,
    required String receiverId,
    Offset? startFrom,
  }) {
    final icon = (gift['icon'] ?? '').trim();
    if (icon.isEmpty) return;

    BuildContext? context;
    try {
      context = Get.context ?? Get.key.currentContext;
    } catch (_) {
      context = null;
    }
    if (startFrom == null && context != null) {
      final size = MediaQuery.sizeOf(context);
      startFrom = Offset(size.width * 0.5, size.height * 0.5);
    }

    unawaited(
      CoinFlyOverlay.show(
        targetKey: _luckyGiftFlyTarget(receiverId),
        coinCount: 1,
        centerGiftFlight: true,
        delay: const Duration(milliseconds: 40),
        enqueueIfBusy: true,
        fallbackIfMissing: true,
        startFrom: startFrom,
        flyVisual: (size) => GiftIconWidget(
          icon: icon,
          size: size,
          emojiSize: size * 0.75,
          animate: false,
        ),
      ),
    );
  }

  GlobalKey _luckyGiftFlyTarget(String receiverId) {
    final id = receiverId.trim();
    if (id.isNotEmpty) {
      final seatKey = _seatCoinFlyKeys[id];
      final seatContext = seatKey?.currentContext;
      if (seatContext != null && seatContext.mounted) return seatKey!;
    }
    return hostGiftFlyKey;
  }

  /// Optimistic in-visit seat coins for gift recipients (not lifetime diamonds).
  ///
  /// Room gifts credit occupied seats except [excludeUserId] (sender).
  /// Floor audience is never bumped. Host credits also update the AppBar pill.
  void _bumpSeatDiamonds({
    required String scope,
    String? receiverId,
    required int amount,
    String? excludeUserId,
    List<String>? creditedUserIds,
  }) {
    if (amount <= 0 || !isAudioVideoRoom) return;

    var hostCredited = false;
    var seatedCredit = false;
    for (final seat in audioRoomSeats) {
      if (!_seatMatchesGiftCredit(
        seat,
        scope: scope,
        receiverId: receiverId,
        excludeUserId: excludeUserId,
        creditedUserIds: creditedUserIds,
      )) {
        continue;
      }
      seatedCredit = true;
      _addSeatSessionCoins(seat.userId, amount);
      if (_seatIsRoomHost(seat)) {
        hostCredited = true;
      }
    }
    if (seatedCredit) seatSessionCoins.refresh();
    if (hostCredited) {
      sessionEarnings.applyDelta(coins: amount, diamonds: amount);
      _rememberHostSessionIfNeeded();
    }
  }

  /// Host AppBar coin-fly. Do not change target / timing — audience uses seats.
  void _playEarningsCoinFlyAnimation(int earnedCoins) {
    final visualCount = earnedCoins > 0
        ? (6 + (earnedCoins / 15).ceil()).clamp(6, 16)
        : 10;
    unawaited(
      CoinFlyOverlay.show(
        targetKey: sessionEarningsBadgeKey,
        coinCount: visualCount,
        earnedAmount: earnedCoins,
        delay: const Duration(milliseconds: 220),
      ),
    );
  }

  /// After the gift SVGA: host AppBar fly (unchanged) then audience-seat flies.
  Future<void> _playGiftCoinFliesAfterCelebration({
    required int hostEarnedCoins,
    required List<String> audienceUserIds,
    required int amountEach,
  }) async {
    final playHostFly = isHost.value && hostEarnedCoins > 0;
    if (!playHostFly && audienceUserIds.isEmpty) return;

    await GiftCelebrationOverlay.waitUntilIdle();
    if (_exitReported) return;
    if (playHostFly) {
      _playEarningsCoinFlyAnimation(hostEarnedCoins);
    }

    if (!isAudioVideoRoom || amountEach <= 0 || audienceUserIds.isEmpty) {
      return;
    }
    var enqueue = playHostFly;
    for (final userId in audienceUserIds) {
      _playAudienceSeatCoinFly(
        userId: userId,
        earnedCoins: amountEach,
        enqueueIfBusy: enqueue,
      );
      enqueue = true;
    }
  }

  /// Coins rise from the bottom and land on that audience member's seat.
  void _playAudienceSeatCoinFly({
    required String userId,
    required int earnedCoins,
    required bool enqueueIfBusy,
  }) {
    if (userId.trim().isEmpty) return;
    if (_userIdsMatch(userId, _resolvedHostId())) return;
    final visualCount = earnedCoins > 0
        ? (6 + (earnedCoins / 15).ceil()).clamp(6, 16)
        : 10;
    unawaited(
      CoinFlyOverlay.show(
        targetKey: seatCoinFlyKeyFor(userId),
        coinCount: visualCount,
        earnedAmount: earnedCoins,
        delay: const Duration(milliseconds: 220),
        enqueueIfBusy: enqueueIfBusy,
        fallbackIfMissing: false,
      ),
    );
  }

  /// Host-only session earnings dialog. Audience taps on the AppBar are ignored.
  void openSessionEarningsDialog() {
    if (!isHost.value) return;
    SessionEarningsDialog.show(
      tracker: sessionEarnings,
      onWithdraw: openWithdrawalWallet,
      unitLabel: 'coins',
    );
  }

  void openWithdrawalWallet() {
    WalletView.openCashOut();
  }

  List<String> get giftCategories {
    if (giftCatalog.isEmpty) return const [];
    final categories = <String>{};
    for (final gift in giftCatalog) {
      final category = gift['category']?.trim();
      if (category != null && category.isNotEmpty) {
        categories.add(category);
      }
    }
    final sorted = categories.toList()..sort();
    return sorted.isEmpty ? const ['Gifts'] : sorted;
  }

  List<Map<String, String>> giftsForCategory(String category) {
    if (giftCatalog.isEmpty) return const [];
    final normalized = category.trim().toLowerCase();
    if (normalized == 'gifts' || normalized == 'all') {
      return giftCatalog.toList();
    }
    final filtered = giftCatalog
        .where((gift) => (gift['category'] ?? '').toLowerCase() == normalized)
        .toList();
    return filtered.isNotEmpty ? filtered : giftCatalog.toList();
  }

  Future<void> loadEmojiCatalog() async {
    final store = EmojiCatalogStore.ensureRegistered();
    try {
      await store.applyTo(target: emojiCatalog, isLoading: isLoadingEmojis);
      if (store.packVersion > 0) {
        emojiPackVersion.value = store.packVersion;
      }
    } catch (_) {
      isLoadingEmojis.value = false;
    }
    // Unicode stand-ins only when the shared list never arrived.
    // A saved catalog is left as-is so a later open is not replaced.
    if (emojiCatalog.isEmpty) {
      emojiCatalog.assignAll(_fallbackEmojiCatalog());
    }
  }

  List<Map<String, String>> _fallbackEmojiCatalog() {
    const seeds = [
      ('heart_eyes', 'Heart Eyes', '😍', 'expressive'),
      ('joy', 'Laughing Tears', '😂', 'expressive'),
      ('rose', 'Rose', '🌹', 'reaction'),
      ('fire', 'Fire', '🔥', 'trending'),
      ('clap', 'Clap', '👏', 'reaction'),
      ('heart', 'Heart', '❤️', 'reaction'),
      ('party', 'Party', '🥳', 'celebration'),
      ('sparkles', 'Sparkles', '✨', 'vip'),
    ];
    return seeds
        .map(
          (seed) => {
            'id': seed.$1,
            'name': seed.$2,
            'image': seed.$3,
            'code': seed.$3,
            'category': seed.$4,
          },
        )
        .toList();
  }

  String? _readEmojiField(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final value = map[key];
      if (value == null) continue;
      final text = value.toString().trim();
      if (text.isNotEmpty && text.toLowerCase() != 'null') return text;
    }
    return null;
  }

  void openEmojiSheet({String? receiverId, String? receiverName}) {
    // Live-stream / PK comment bar: insert emoji into the chat composer.
    if (isLiveStreamingSession || isInRoomPkActive) {
      openCommentEmojiPicker();
      return;
    }
    final senderId = _currentUserId();
    if (senderId.isEmpty) {
      _showRoomToast(
        'Emoji not available',
        'Your user id is missing from the room member data.',
        isError: true,
      );
      return;
    }

    selectedEmojiReceiverId.value = receiverId?.trim();
    selectedEmojiReceiverName.value = receiverName?.trim().isNotEmpty == true
        ? receiverName!.trim()
        : null;

    if (emojiCatalog.isEmpty && !isLoadingEmojis.value) {
      unawaited(loadEmojiCatalog());
    }

    if (Get.isDialogOpen == true) Get.back<void>();
    if (Get.isBottomSheetOpen == true) Get.back<void>();

    Future.delayed(const Duration(milliseconds: 140), () {
      Get.bottomSheet(
        const EmojiPickerBottomSheet(),
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        barrierColor: Colors.black.withValues(alpha: 0.58),
      );
    });
  }

  /// Inserts an emoji character into the live / PK comment field.
  void openCommentEmojiPicker() {
    if (emojiCatalog.isEmpty && !isLoadingEmojis.value) {
      unawaited(loadEmojiCatalog());
    }
    if (Get.isDialogOpen == true) Get.back<void>();
    if (Get.isBottomSheetOpen == true) Get.back<void>();

    Future.delayed(const Duration(milliseconds: 120), () {
      Get.bottomSheet(
        Obx(() {
          final items = emojiCatalog.isNotEmpty
              ? emojiCatalog.toList()
              : _fallbackEmojiCatalog();
          return EmojiCatalogBottomSheet(
            items: items,
            isLoading: isLoadingEmojis.value && items.isEmpty,
            title: 'Comment emoji',
            subtitle: 'Tap to add to your message',
            onTap: (emoji) {
              final code =
                  (emoji['code'] ?? emoji['char'] ?? emoji['emoji'] ?? '')
                      .trim();
              if (code.isEmpty) return;
              final ctrl = chatTextController;
              final text = ctrl.text;
              final sel = ctrl.selection;
              final start = sel.isValid ? sel.start : text.length;
              final end = sel.isValid ? sel.end : text.length;
              final next = text.replaceRange(start, end, code);
              ctrl.value = TextEditingValue(
                text: next,
                selection: TextSelection.collapsed(offset: start + code.length),
              );
              Get.back<void>();
            },
          );
        }),
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        barrierColor: Colors.black.withValues(alpha: 0.58),
      );
    });
  }

  Future<void> sendEmoji(Map<String, String> emoji) async {
    if (_emojiSendInFlight) return;

    final emojiId = emoji['id']?.trim() ?? '';
    final senderId = _currentUserId();
    final currentRoomId = audioRoomApiId.isNotEmpty
        ? audioRoomApiId
        : roomId.value.trim();
    final liveEmojiStreamId = liveStreamingApiId.trim();
    final targetSessionId = isLiveStreamingSession
        ? liveEmojiStreamId
        : currentRoomId;
    if (emojiId.isEmpty || senderId.isEmpty || targetSessionId.isEmpty) {
      _showRoomToast(
        'Emoji not sent',
        'Emoji, sender, or room id is missing.',
        isError: true,
      );
      return;
    }

    final clientReqId = 'emoji_${DateTime.now().microsecondsSinceEpoch}';
    final packVersion =
        int.tryParse(emoji['packVersion'] ?? '') ?? emojiPackVersion.value;
    final sessionType = isVideoRoom ? 'video_room' : 'audio_room';

    _emojiSendInFlight = true;
    try {
      final response = isLiveStreamingSession
          ? await _emojiRepo.sendLiveStreamingEmoji(
              liveStreamingId: liveEmojiStreamId,
              emojiId: emojiId,
              packVersion: packVersion,
              clientEventId: clientReqId,
            )
          : await _emojiRepo.sendRoomEmoji(
              roomId: currentRoomId,
              emojiId: emojiId,
              sessionType: sessionType,
              packVersion: packVersion,
              clientEventId: clientReqId,
            );

      if (!isEconomyApiSuccess(response)) {
        _showRoomToast(
          'Emoji not sent',
          response?['message']?.toString() ?? 'Unable to send this emoji.',
          isError: true,
        );
        return;
      }

      if (Get.isBottomSheetOpen == true) Get.back<void>();
      final selectedEmoji = _emojiById(emojiId) ?? Map.of(emoji);
      final sentEmoji = _mergeEmojiForPlayback(
        selectedEmoji,
        _emojiFromResponse(response),
      );
      sentEmoji['packVersion'] = packVersion.toString();
      _showSeatEmojiReaction(senderId: senderId, emoji: sentEmoji);
      unawaited(_broadcastEmojiMarker(sentEmoji, clientReqId));
    } finally {
      _emojiSendInFlight = false;
    }
  }

  Map<String, String>? _emojiFromResponse(Map<String, dynamic>? response) {
    Map<String, dynamic>? asMap(dynamic value) {
      if (value is Map) return Map<String, dynamic>.from(value);
      return null;
    }

    final data = asMap(response?['data']) ?? const <String, dynamic>{};
    final emoji =
        asMap(data['emoji']) ??
        asMap(response?['emoji']) ??
        asMap(data['data']);
    final source = emoji ?? data;

    final id = _readEmojiField(source, const ['id', '_id', 'emojiId']) ?? '';
    final image = _readEmojiMediaField(source);
    final code = _readEmojiField(source, const ['code', 'unicode', 'emoji']);
    if ((image == null || image.isEmpty) && (code == null || code.isEmpty)) {
      return null;
    }
    return {
      'id': id,
      'name':
          _readEmojiField(source, const [
            'name',
            'emojiName',
            'emoji_name',
            'title',
            'label',
          ]) ??
          'Emoji',
      'image': image ?? code ?? '😊',
      'animationUrl': image ?? code ?? '😊',
      'code': code ?? '',
      'packVersion':
          _readEmojiField(source, const ['packVersion', 'pack_version']) ??
          emojiPackVersion.value.toString(),
      'category':
          _readEmojiField(source, const ['category', 'type']) ?? 'emoji',
    };
  }

  Map<String, String>? seatEmojiFor(String userId) {
    final key = _seatEmojiKey(userId);
    if (key.isEmpty) return null;
    return activeSeatEmojis[key];
  }

  String? _readEmojiMediaField(Map<String, dynamic> map) {
    // Prefer animated media over static thumbnails so seat reactions play GIFs.
    final directAnimated = _readEmojiField(map, const [
      'gifUrl',
      'gif_url',
      'animationUrl',
      'animation_url',
      'emojiAnimation',
      'emoji_animation',
      'animatedImage',
      'animated_image',
      'mediaUrl',
      'media_url',
    ]);
    if (directAnimated != null) return directAnimated;

    final animationRaw = map['animation'];
    if (animationRaw is Map) {
      final animation = Map<String, dynamic>.from(animationRaw);
      final nestedAnimated = _readEmojiField(animation, const [
        'animationUrl',
        'animation_url',
        'gifUrl',
        'gif_url',
        'mediaUrl',
        'media_url',
        'url',
      ]);
      if (nestedAnimated != null) return nestedAnimated;
    }

    return _readEmojiField(map, const [
      'image',
      'emojiImage',
      'emoji_image',
      'previewUrl',
      'preview_url',
      'thumbnail',
      'thumb',
      'url',
      'icon',
      'svg',
    ]);
  }

  Map<String, String> _mergeEmojiForPlayback(
    Map<String, String> preferred,
    Map<String, String>? fallback,
  ) {
    final merged = <String, String>{...?fallback, ...preferred};
    final animated =
        _firstUsableEmojiMedia(preferred) ?? _firstUsableEmojiMedia(fallback);
    if (animated != null) {
      merged['image'] = animated;
      merged['animationUrl'] = animated;
    }
    merged['id'] = (merged['id'] ?? fallback?['id'] ?? preferred['id'] ?? '')
        .trim();
    merged['name'] =
        (merged['name'] ?? fallback?['name'] ?? preferred['name'] ?? 'Emoji')
            .trim();
    merged['code'] = (merged['code'] ?? fallback?['code'] ?? '').trim();
    return merged;
  }

  String? _firstUsableEmojiMedia(Map<String, String>? emoji) {
    if (emoji == null) return null;
    for (final key in const ['animationUrl', 'image', 'gifUrl', 'mediaUrl']) {
      final value = emoji[key]?.trim();
      if (value != null && value.isNotEmpty && value.toLowerCase() != 'null') {
        return value;
      }
    }
    return null;
  }

  void _showSeatEmojiReaction({
    required String senderId,
    required Map<String, String> emoji,
  }) {
    final key = _seatEmojiKey(senderId);
    if (key.isEmpty) return;

    activeSeatEmojis[key] = {
      ...Map<String, String>.from(emoji),
      'playbackNonce': DateTime.now().microsecondsSinceEpoch.toString(),
    };
    _seatEmojiTimers.remove(key)?.cancel();
    _seatEmojiTimers[key] = Timer(const Duration(milliseconds: 2600), () {
      activeSeatEmojis.remove(key);
      _seatEmojiTimers.remove(key);
    });
  }

  String _seatEmojiKey(String userId) {
    final raw = userId.trim();
    if (raw.isEmpty) return '';
    return ZegoLiveIdUtils.sanitizeUserId(raw);
  }

  Future<void> _broadcastEmojiMarker(
    Map<String, String> emoji,
    String clientReqId,
  ) async {
    final label = _buildEmojiMarker(emoji: emoji, clientReqId: clientReqId);
    try {
      await ZegoUIKit().sendInRoomMessage(label);
    } catch (_) {
      // Socket events remain the primary delivery channel; Zego chat is fallback.
    }
  }

  String _buildEmojiMarker({
    required Map<String, String> emoji,
    required String clientReqId,
  }) {
    final fields = <String, String>{
      'clientReqId': clientReqId,
      'senderId': _currentUserId(),
      'roomId': audioRoomApiId.isNotEmpty ? audioRoomApiId : roomId.value,
      'emojiId': emoji['id'] ?? '',
      'code': emoji['code'] ?? '',
      'image': emoji['image'] ?? '',
      'animationUrl': emoji['animationUrl'] ?? emoji['image'] ?? '',
      'packVersion': emoji['packVersion'] ?? emojiPackVersion.value.toString(),
      'name': emoji['name'] ?? 'Emoji',
    };
    final marker = fields.entries
        .map((e) => '${e.key}=${Uri.encodeComponent(e.value)}')
        .join(';');
    return '[emoji_anim:$marker]';
  }

  bool _isEmojiMarker(String message) {
    return message.contains('[emoji_anim:');
  }

  Map<String, String> _parseEmojiMarker(String message) {
    final start = message.indexOf('[emoji_anim:');
    if (start < 0) return const {};
    final end = message.indexOf(']', start);
    if (end < 0) return const {};
    final raw = message.substring(start + '[emoji_anim:'.length, end);
    final result = <String, String>{};
    for (final pair in raw.split(';')) {
      final equals = pair.indexOf('=');
      if (equals <= 0) continue;
      result[pair.substring(0, equals)] = Uri.decodeComponent(
        pair.substring(equals + 1),
      );
    }
    return result;
  }

  Map<String, String>? _emojiById(String emojiId) {
    final id = emojiId.trim();
    if (id.isEmpty) return null;
    for (final emoji in emojiCatalog) {
      if ((emoji['id'] ?? '').trim() == id) return emoji;
    }
    return null;
  }

  bool get canOpenZego => connectionIssue.value.isEmpty;

  Map<String, dynamic> get liveZegoStreamingData {
    Map<String, dynamic>? asMap(dynamic value) {
      if (value is Map) return Map<String, dynamic>.from(value);
      return null;
    }

    final nested =
        asMap(_roomData['room']) ??
        asMap(_roomData['liveStreaming']) ??
        asMap(_roomData['live_streaming']) ??
        const <String, dynamic>{};

    return asMap(_roomData['zegoStreaming']) ??
        asMap(_roomData['zego_streaming']) ??
        asMap(nested['zegoStreaming']) ??
        asMap(nested['zego_streaming']) ??
        const <String, dynamic>{};
  }

  int get liveZegoAppId {
    final zego = liveZegoStreamingData;
    final raw =
        zego['appId'] ??
        zego['appID'] ??
        zego['app_id'] ??
        _roomData['appId'] ??
        _roomData['appID'] ??
        _roomData['app_id'];
    final backendAppId = raw is int ? raw : int.tryParse(raw?.toString() ?? '');
    if (backendAppId == ZegoConfig.liveAppId) return backendAppId!;
    return ZegoConfig.liveAppId;
  }

  String get liveZegoAppSign {
    final sign = _liveZegoRawAppSign;
    final backendAppId =
        int.tryParse(
          (liveZegoStreamingData['appId'] ??
                  liveZegoStreamingData['appID'] ??
                  liveZegoStreamingData['app_id'] ??
                  '')
              .toString(),
        ) ??
        ZegoConfig.liveAppId;
    final backendMatchesMobileProject = backendAppId == ZegoConfig.liveAppId;
    return backendMatchesMobileProject && _isValidZegoAppSign(sign)
        ? sign
        : ZegoConfig.liveAppSign;
  }

  String get _liveZegoRawAppSign {
    final zego = liveZegoStreamingData;
    final value =
        zego['appSign'] ??
        zego['app_sign'] ??
        zego['appSignature'] ??
        _roomData['appSign'] ??
        _roomData['app_sign'];
    return value?.toString().trim() ?? '';
  }

  bool _isValidZegoAppSign(String value) {
    return RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(value.trim());
  }

  bool get liveZegoUseAppSignMode {
    final zego = liveZegoStreamingData;
    final raw =
        zego['appSignMode'] ??
        zego['app_sign_mode'] ??
        zego['useAppSignMode'] ??
        zego['use_app_sign_mode'] ??
        _roomData['appSignMode'] ??
        _roomData['app_sign_mode'] ??
        _roomData['useAppSignMode'] ??
        _roomData['use_app_sign_mode'];
    if (raw is bool) return raw;
    final text = raw?.toString().trim().toLowerCase();
    if (text == 'true' || text == '1' || text == 'yes') return true;
    if (text == 'false' || text == '0' || text == 'no') return false;

    // Backend may return both AppSign and Token04 without an explicit mode flag.
    // In that case prefer AppSign mode; sending Token04 while token auth is off
    // in ZEGOCLOUD console causes room login failed (1001004).
    if (_isValidZegoAppSign(_liveZegoRawAppSign)) return true;
    return liveZegoToken.isEmpty;
  }

  bool get liveZegoUseTokenMode {
    // New ZEGOCLOUD live-streaming project is configured for AppSign mode.
    // Backend may still return stale/old Token04 values while it catches up;
    // using those tokens causes room auth failures like 1002033.
    if (_isValidZegoAppSign(liveZegoAppSign)) return false;

    final zego = liveZegoStreamingData;
    final raw =
        zego['tokenMode'] ??
        zego['token_mode'] ??
        zego['useTokenMode'] ??
        zego['use_token_mode'] ??
        zego['tokenAuthEnabled'] ??
        zego['token_auth_enabled'] ??
        _roomData['tokenMode'] ??
        _roomData['token_mode'] ??
        _roomData['useTokenMode'] ??
        _roomData['use_token_mode'] ??
        _roomData['tokenAuthEnabled'] ??
        _roomData['token_auth_enabled'];
    if (raw is bool) return raw;
    final text = raw?.toString().trim().toLowerCase();
    if (text == 'true' || text == '1' || text == 'yes') return true;
    if (text == 'false' || text == '0' || text == 'no') return false;
    return !liveZegoUseAppSignMode && liveZegoToken.isNotEmpty;
  }

  String get liveZegoUserId {
    final zego = liveZegoStreamingData;
    final value =
        zego['userId'] ??
        zego['user_id'] ??
        zego['zegoUserId'] ??
        zego['zego_user_id'] ??
        _roomData['userId'] ??
        _roomData['user_id'];
    final rawUserId = value?.toString().trim() ?? '';
    if (rawUserId.isNotEmpty && rawUserId != 'null') return rawUserId;

    final userId = ZegoLiveIdUtils.sanitizeUserId(rawUserId);
    if (userId.isNotEmpty) return userId;
    return _currentUserId();
  }

  String get liveZegoRoomId {
    final zego = liveZegoStreamingData;
    final zegoRoomId =
        (zego['roomId'] ??
                zego['room_id'] ??
                zego['liveId'] ??
                zego['live_id'] ??
                zego['zegoLiveId'] ??
                zego['zego_live_id'] ??
                zego['channelName'] ??
                zego['channel_name'])
            ?.toString()
            .trim();
    if (zegoRoomId != null && zegoRoomId.isNotEmpty && zegoRoomId != 'null') {
      return ZegoLiveIdUtils.sanitize(zegoRoomId);
    }
    return roomId.value.trim();
  }

  String get liveZegoToken {
    final zego = liveZegoStreamingData;
    final value =
        zego['token'] ??
        zego['zegoToken'] ??
        zego['zego_token'] ??
        _roomData['zegoToken'] ??
        _roomData['zego_token'];
    return value?.toString().trim() ?? '';
  }

  String get liveHostStreamId {
    final zego = liveZegoStreamingData;
    final value =
        zego['hostStreamId'] ??
        zego['host_stream_id'] ??
        zego['playStreamId'] ??
        zego['play_stream_id'] ??
        zego['streamId'] ??
        zego['stream_id'] ??
        _roomData['hostStreamId'] ??
        _roomData['host_stream_id'];
    final streamId = value?.toString().trim() ?? '';
    if (streamId.isNotEmpty) return streamId;
    return _fallbackLiveStreamId(_resolvedHostId());
  }

  String get livePublishStreamId {
    final zego = liveZegoStreamingData;
    final value =
        zego['publishStreamId'] ??
        zego['publish_stream_id'] ??
        zego['streamId'] ??
        zego['stream_id'] ??
        zego['zegoStreamId'] ??
        zego['zego_stream_id'] ??
        _roomData['publishStreamId'] ??
        _roomData['publish_stream_id'];
    final streamId = value?.toString().trim() ?? '';
    if (streamId.isNotEmpty) return streamId;
    return _fallbackLiveStreamId(_currentUserId());
  }

  String get livePlayStreamId {
    final zego = liveZegoStreamingData;
    final value =
        zego['playStreamId'] ??
        zego['play_stream_id'] ??
        zego['hostStreamId'] ??
        zego['host_stream_id'] ??
        zego['streamId'] ??
        zego['stream_id'] ??
        _roomData['playStreamId'] ??
        _roomData['play_stream_id'] ??
        _roomData['hostStreamId'] ??
        _roomData['host_stream_id'];
    final streamId = value?.toString().trim() ?? '';
    if (streamId.isNotEmpty) return streamId;
    return _fallbackLiveStreamId(_resolvedHostId());
  }

  String _fallbackLiveStreamId(String userId) {
    final room = liveZegoRoomId.trim();
    final user = ZegoLiveIdUtils.sanitizeUserId(userId);
    if (room.isEmpty || user.isEmpty) return '';
    return 'stream_${room}_$user';
  }

  void setConnectionIssue(String message) {
    connectionIssue.value = message;
  }

  void clearConnectionIssue() {
    if (connectionIssue.value.isEmpty) return;
    connectionIssue.value = '';
  }

  /// Live streaming (one-to-many Zego live) — not an audio/video party room.
  bool get isLiveStreamingSession {
    final nav = _normalizedNavRoomType;
    if (nav == 'LIVE_STREAM' || nav == 'LIVESTREAM') return true;
    return _isLiveStreamPayloadType(
      readRoomField(_roomData, ['type', 'roomType'])?.toLowerCase(),
    );
  }

  /// Video party room (group call with camera) — false for audio rooms and
  /// true for live streams only so the live overlay hides the audio stage.
  bool get isVideoRoom {
    if (isLiveStreamingSession) return true;
    if (!isAudioVideoRoom) return roomType.value.toUpperCase() != 'AUDIO';
    if (_normalizedNavRoomType == 'AUDIO') return false;
    if (_normalizedNavRoomType == 'VIDEO') return true;
    final payloadType = readRoomField(_roomData, [
      'type',
      'roomType',
    ])?.toLowerCase();
    return payloadType != 'audio';
  }

  /// Audio / video party rooms use Zego group-call UI — never live streaming.
  bool get isAudioVideoRoom => _isAudioVideoRoomPayload();

  bool get isAudioRoom => isAudioVideoRoom && !isVideoRoom;

  bool get isGroupCallRoom => isAudioVideoRoom;

  /// True when the logged-in user occupies a mic seat marked admin by
  /// `GET /api/room/seats` (`isAdmin: true`), or is listed in its `adminIds`.
  bool get isCurrentUserRoomAdmin {
    final myId = _currentUserId();
    if (myId.isEmpty) return false;
    for (final seat in audioRoomSeats) {
      if (!seat.occupied || !seat.isAdmin) continue;
      if (_userIdsMatch(seat.userId, myId)) return true;
    }
    return roomAdminIds.any((id) => _userIdsMatch(id, myId));
  }

  /// Host or room admin — can mute/kick/manage members and change background.
  bool get canManageAudioRoomMembers => isHost.value || isCurrentUserRoomAdmin;

  String get _normalizedNavRoomType =>
      roomType.value.toUpperCase().replaceAll('-', '_').replaceAll(' ', '_');

  /// Gift icon stays visible for host and audience even when alone.
  /// Send is still gated by [hasGiftAudience] inside [sendGift].
  bool get canSendGifts => true;

  /// Party-room gifts credit **mic seats only** (not floor audience).
  List<String> _roomGiftRecipientIds({String? excludeUserId}) {
    if (isAudioVideoRoom) {
      return _seatedGiftRecipientIds(excludeUserId: excludeUserId);
    }
    final exclude = excludeUserId?.trim() ?? '';
    final ids = <String>[];
    void addId(String raw) {
      final id = raw.trim();
      if (id.isEmpty) return;
      if (exclude.isNotEmpty && _userIdsMatch(id, exclude)) return;
      if (ids.any((existing) => _userIdsMatch(existing, id))) return;
      ids.add(id);
    }

    final hostId = receiverId.value.trim();
    if (hostId.isNotEmpty) addId(hostId);
    for (final viewer in liveViewers) {
      addId((viewer['targetId'] ?? viewer['id'])?.toString() ?? '');
    }
    return ids;
  }

  bool get hasGiftAudience {
    if (isAudioVideoRoom) {
      return _seatedGiftRecipientIds(
        excludeUserId: _currentUserId(),
      ).isNotEmpty;
    }
    if (hasOtherParticipantsBesideHost) return true;
    // Live-stream guest already joined — host is the receive target.
    if (!isHost.value) return true;
    return false;
  }

  /// Seated user ids that can receive a room gift (non-empty id, not [excludeUserId]).
  List<String> _seatedGiftRecipientIds({String? excludeUserId}) {
    final exclude = excludeUserId?.trim() ?? '';
    final ids = <String>[];
    for (final seat in audioRoomSeats) {
      final id = seat.userId.trim();
      if (id.isEmpty) continue;
      if (!seat.occupied) continue;
      // The host's seat is kept for them, but they are not here.
      if (hostAway.value && seat.isHost) continue;
      if (exclude.isNotEmpty && _userIdsMatch(id, exclude)) continue;
      if (ids.any((existing) => _userIdsMatch(existing, id))) continue;
      ids.add(id);
    }
    return ids;
  }

  /// True when at least one non-host person is present (seat, viewer, or Zego user).
  bool get hasOtherParticipantsBesideHost {
    if (viewerCount.value > 1) return true;

    for (final viewer in liveViewers) {
      if (viewer['isHost'] == true) continue;
      return true;
    }

    final hostId = receiverId.value.trim();
    for (final seat in audioRoomSeats) {
      if (!seat.occupied) continue;
      if (seat.isHost) continue;
      if (hostId.isNotEmpty && _userIdsMatch(seat.userId, hostId)) continue;
      return true;
    }

    return false;
  }

  /// Zego can emit call-end lifecycle events during participant changes.
  /// Hosts may leave the route only after explicitly confirming room end.
  bool get canProcessGroupCallEnd =>
      !isHost.value || (_hostEndConfirmed && _exitReported);

  String get giftTargetLabel {
    if (isRoomGiftMode.value) return 'Everyone in this room';
    final name = selectedGiftReceiverName.value?.trim();
    return name?.isNotEmpty == true ? name! : hostName.value;
  }

  String get giftSheetDescription => pkGiftSide.value != null
      ? 'The host receives 80% after a 20% platform fee.'
      : isRoomGiftMode.value
      ? (isAudioVideoRoom
            ? 'Shared equally with others on a mic seat after a 20% fee. You are not included.'
            : 'Shared equally with everyone else in this live after a 20% fee. You are not included.')
      : 'Sent to $giftTargetLabel. They receive 80% after a 20% platform fee.';

  /// Called after Zego room login — ensures host camera publishes and binds chat/users.
  void onZegoRoomLogined() {
    isZegoConnected.value = true;
    _bindZegoListeners();
    _refreshHostZegoUserId();

    if (isLiveStreamingSession) return;
    if (!isHost.value || !isVideoRoom) return;
    _turnOnHostMedia();
    Future.delayed(const Duration(milliseconds: 700), _turnOnHostMedia);
  }

  /// A one-to-one call takes the Zego engine. This is not a lost connection.
  void pauseForCall() {
    try {
      // Keep a muted mic muted when the room connects again.
      syncDockAudioState();
    } catch (_) {}
    // The people and messages of the call are not those of this room.
    _messageSub?.cancel();
    _userSub?.cancel();
    _mediaSub?.cancel();
    isZegoConnected.value = false;
    clearConnectionIssue();
  }

  void onExpressLiveRoomLogined() {
    isZegoConnected.value = true;
    clearConnectionIssue();
  }

  void onExpressLiveRoomDisconnected(String message) {
    isZegoConnected.value = false;
    setConnectionIssue(message);
  }

  void _turnOnHostMedia() {
    try {
      final av = ZegoUIKitPrebuiltLiveStreamingController().audioVideo;
      av.camera.turnOn(true);
      av.microphone.turnOn(true);
      isCameraOff.value = false;
      isMicMuted.value = false;
    } catch (_) {
      // Zego controller not ready yet — turnOnCameraWhenJoining handles it.
    }
  }

  void _bindZegoListeners() {
    final zego = ZegoUIKitPrebuiltLiveStreamingController();

    // Listen on the base UIKit message bus instead of the prebuilt facade
    // (`zego.message.stream()`): the facade's internal relay can bind before
    // the Zego core streams exist (engine re-init between room/live App IDs),
    // which silently drops peer chat + gift events for everyone in the live.
    // Binding here is safe because this runs after the room is logged in.
    _messageSub?.cancel();
    final kit = ZegoUIKit();
    _messageSub = kit.getInRoomMessageListStream().listen(_syncChatFromZego);
    _syncChatFromZego(kit.getInRoomMessages());

    _userSub?.cancel();
    _mediaSub?.cancel();
    _userSub = zego.user.stream(includeFakeUser: false).listen(_syncViewers);
    _mediaSub = kit.getAudioVideoListStream().listen((_) {
      zegoMediaUsersTick.value++;
    });

    if (_viewerCountListener != null) {
      zego.user.countNotifier.removeListener(_viewerCountListener!);
    }
    _viewerCountListener = _onViewerCountChanged;
    zego.user.countNotifier.addListener(_viewerCountListener!);
    _onViewerCountChanged();

    Future.microtask(() {
      try {
        _syncViewers(ZegoUIKit().getAllUsers());
      } catch (_) {}
    });
  }

  /// Group-call rooms share the same Zego message bus but not the live-stream
  /// controller facade. Subscribe through the base UIKit for peer gift events.
  void _bindGroupCallMessageListener() {
    _messageSub?.cancel();
    final zego = ZegoUIKit();
    _messageSub = zego.getInRoomMessageListStream().listen(_syncChatFromZego);
    _syncChatFromZego(zego.getInRoomMessages());
    _peerChatSub?.cancel();
    _peerChatSub = zego.getReceiveCustomSEIStream().listen(
      (event) => _onPkPeerChat(event.sei),
    );
  }

  // --- Chat between the two rooms of a PK ---

  late final _pkChatRelay = PkChatRelay((packet) async {
    if (!isLiveStreamingSession) {
      await ZegoUIKit().sendCustomSEI(packet);
      return;
    }
    final bytes = utf8.encode(jsonEncode(packet));
    await ZegoExpressEngine.instance.sendSEI(bytes, bytes.length);
  });

  /// Lines from the other room, with how many own-room lines came before each.
  final _pkPeerLines = <(int, Map<String, dynamic>)>[];

  /// Own-room messages the host has already looked at. Null before the first
  /// list, which is history.
  Set<String>? _checkedChatKeys;

  Timer? _audioPkPeerTimer;
  String _audioPkPeerStream = '';

  String get _pkChatRoomId =>
      (isLiveStreamingSession ? liveZegoRoomId : roomId.value).trim();

  String get _runningPkId {
    if (!isInRoomPkActive || !Get.isRegistered<PkV1Controller>()) return '';
    return Get.find<PkV1Controller>().session.value?.pkId ?? '';
  }

  /// Hosts only: passes a line of this room on to the other team.
  void _relayPkChat(String name, String text) {
    if (!isHost.value || _runningPkId.isEmpty) return;
    if (GiftMediaUtils.isGiftChatMessage(text) || _isEmojiMarker(text)) return;
    _pkChatRelay.relay(
      pkId: _runningPkId,
      roomId: _pkChatRoomId,
      name: name,
      text: text,
    );
  }

  /// Hosts only: shows a gift sent in this room to the other team as well.
  void _relayPkGift(PkGiftEvent gift, String text) {
    if (!isHost.value || _runningPkId.isEmpty) return;
    final s = Get.find<PkV1Controller>().session.value!;
    final target = gift.targetSide == PkBattleSide.b ? s.sideB : s.sideA;
    _pkChatRelay.relay(
      pkId: gift.pkId,
      roomId: _pkChatRoomId,
      name: gift.senderName,
      text: text,
      gift: (
        hostId: target.hostId,
        hostRoomId: target.roomId,
        giftId: gift.giftId,
        animationUrl: gift.animationUrl,
        soundUrl: gift.soundUrl,
        quantity: gift.quantity,
        points: gift.pkPoints,
        senderId: gift.senderId,
        senderAvatar: gift.senderAvatar,
      ),
    );
  }

  /// Data attached to a played live stream.
  void receiveExpressStreamData(List<int> data) {
    try {
      final packet = jsonDecode(utf8.decode(data));
      if (packet is Map<String, dynamic>) _onPkPeerChat(packet);
    } catch (_) {
      // Not ours: cameras and encoders attach their own data.
    }
  }

  void _onPkPeerChat(Map<String, dynamic> packet) {
    if (isClosed) return;
    final line = _pkChatRelay.receive(
      packet,
      pkId: _runningPkId,
      roomId: _pkChatRoomId,
    );
    if (line == null) return;
    final row = <String, dynamic>{
      'sender': line.name,
      'message': line.text,
      'translation': '',
      'isTranslated': false,
      'isSystem': line.gift != null,
    };
    if (!isLiveStreamingSession) {
      // Zego sends the whole list on every message; keep the place of this one.
      _pkPeerLines.add((chatMessages.length - _pkPeerLines.length, row));
    }
    chatMessages.add(row);
    final gift = line.gift;
    if (gift == null) return;
    final pk = Get.find<PkV1Controller>();
    pk.onRoomChatGift(
      PkGiftEvent(
        pkId: _runningPkId,
        targetSide: pk.sideOfHost(gift.hostId, roomId: gift.hostRoomId),
        giftId: gift.giftId,
        giftName: 'Gift',
        iconUrl: '',
        animationUrl: gift.animationUrl,
        soundUrl: gift.soundUrl,
        quantity: gift.quantity,
        pkPoints: gift.points,
        senderId: gift.senderId,
        senderName: line.name,
        senderAvatar: gift.senderAvatar,
      ),
    );
  }

  /// Audio rooms show no camera of the other host, so nothing played that
  /// stream and its chat had no way in. Played silently, as before.
  void _listenToAudioPkPeer() {
    _audioPkPeerTimer?.cancel();
    if (!isAudioRoom) return;
    void tryPlay() {
      if (_audioPkPeerStream.isNotEmpty || !isZegoConnected.value) return;
      if (_runningPkId.isEmpty) return;
      final session = Get.find<PkV1Controller>().session.value!;
      for (final side in [session.sideA, session.sideB]) {
        final stream = _pkPartyRoomStreamForHost(side.hostId);
        if (stream.isEmpty) continue;
        _audioPkPeerStream = stream;
        unawaited(_playSilently(stream));
        return;
      }
    }

    tryPlay();
    _audioPkPeerTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => tryPlay(),
    );
  }

  Future<void> _playSilently(String stream) async {
    try {
      final engine = ZegoExpressEngine.instance;
      await engine.setPlayVolume(stream, 0);
      await engine.startPlayingStream(stream);
      await engine.setPlayVolume(stream, 0);
    } catch (_) {
      if (_audioPkPeerStream == stream) _audioPkPeerStream = '';
    }
  }

  void _stopAudioPkPeer() {
    _audioPkPeerTimer?.cancel();
    _audioPkPeerTimer = null;
    final stream = _audioPkPeerStream;
    _audioPkPeerStream = '';
    if (stream.isEmpty) return;
    unawaited(
      Future(
        () => ZegoExpressEngine.instance.stopPlayingStream(stream),
      ).catchError((_) {}),
    );
  }

  void _onViewerCountChanged() {
    viewerCount.value =
        ZegoUIKitPrebuiltLiveStreamingController().user.countNotifier.value;
  }

  /// Keeps the Zego host id in sync for [LiveHostVideoFill] on audience devices.
  void _refreshHostZegoUserId([List<ZegoUIKitUser>? users]) {
    if (!isLiveStreamingSession) return;

    final payloadHost = ZegoLiveIdUtils.sanitizeUserId(_resolvedHostId());
    if (payloadHost.isNotEmpty) {
      hostZegoUserId.value = payloadHost;
      return;
    }

    try {
      final localId = ZegoUIKit().getLocalUser().id;
      final avUsers = users ?? ZegoUIKit().getAudioVideoList();
      for (final user in avUsers) {
        if (user.id == localId) continue;
        hostZegoUserId.value = ZegoLiveIdUtils.sanitizeUserId(user.id);
        return;
      }
      final allUsers = users ?? ZegoUIKit().getAllUsers();
      for (final user in allUsers) {
        if (user.id == localId) continue;
        hostZegoUserId.value = ZegoLiveIdUtils.sanitizeUserId(user.id);
        return;
      }
    } catch (_) {}
  }

  void _syncViewers(List<ZegoUIKitUser> users) {
    _refreshHostZegoUserId(users);
    final normalizedHostId = ZegoLiveIdUtils.sanitizeUserId(
      hostZegoUserId.value.isNotEmpty ? hostZegoUserId.value : receiverId.value,
    );
    final hostTargetId = receiverId.value.trim();
    final session = Get.isRegistered<UserSessionController>()
        ? Get.find<UserSessionController>()
        : null;
    final mySanitized = ZegoLiveIdUtils.sanitizeUserId(
      session?.userId.isNotEmpty == true ? session!.userId : '',
    );

    zegoMediaUsersTick.value++;
    final previousById = _viewersById();
    liveViewers.assignAll(
      users.map((user) {
        final normalizedUserId = ZegoLiveIdUtils.sanitizeUserId(user.id);
        final isHostUser =
            normalizedHostId.isNotEmpty && normalizedUserId == normalizedHostId;
        final isCurrentUser =
            mySanitized.isNotEmpty && normalizedUserId == mySanitized;
        return _viewerRow(
          id: user.id,
          targetId: isHostUser && hostTargetId.isNotEmpty
              ? hostTargetId
              : ZegoLiveIdUtils.toApiUserId(user.id),
          name: user.name.isNotEmpty ? user.name : 'Viewer',
          isHostUser: isHostUser,
          isCurrentUser: isCurrentUser,
          avatarUrl: isHostUser ? hostAvatarUrl.value : null,
          previous: previousById[ZegoLiveIdUtils.sanitizeUserId(user.id)],
        );
      }),
    );
    _syncPkLocalAudience();
  }

  void _syncChatFromZego(List<ZegoInRoomMessage> messages) {
    final session = Get.isRegistered<UserSessionController>()
        ? Get.find<UserSessionController>()
        : null;
    final myId = ZegoLiveIdUtils.sanitizeUserId(
      session?.userId.isNotEmpty == true
          ? session!.userId
          : 'user_${session?.hashCode ?? 0}',
    );

    final lines = messages
        .where((message) => !_isEmojiMarker(message.message))
        .map((message) => _mapZegoMessage(message, myId))
        .toList();
    for (final (i, (before, line)) in _pkPeerLines.indexed) {
      final at = before + i;
      lines.insert(at > lines.length ? lines.length : at, line);
    }
    chatMessages.assignAll(lines);

    final checked = _checkedChatKeys;
    _checkedChatKeys ??= {};
    for (final message in messages) {
      // Own lines go out from [sendMessage].
      if (ZegoLiveIdUtils.sanitizeUserId(message.user.id) == myId) continue;
      final key = '${message.messageID}_${message.timestamp}';
      if (!_checkedChatKeys!.add(key) || checked == null) continue;
      _relayPkChat(message.user.name, message.message);
    }

    // When someone else shares a gift in the room, play the celebration.
    _maybeCelebrateIncomingGift(messages, myId);
    _maybeCelebrateIncomingEmoji(messages, myId);
  }

  /// Plays the gift SVGA/sound for peer (non-self) gift chat events in any room
  /// (audio, video, live stream). Same protocol as 1:1 calls.
  void _maybeCelebrateIncomingGift(
    List<ZegoInRoomMessage> messages,
    String myUserId,
  ) {
    _giftCelebrationTracker.onGiftMessages(
      myUserId: myUserId,
      events: messages
          .where((m) => GiftMediaUtils.isGiftChatMessage(m.message))
          .map(
            (m) => (
              key: '${m.messageID}_${m.timestamp}',
              senderId: ZegoLiveIdUtils.sanitizeUserId(m.user.id),
              message: m.message,
            ),
          ),
      giftCatalog: giftCatalog.toList(),
      shownElsewhere: _showPeerPkGift,
      onPeerGift: (event) {
        unawaited(
          _handlePeerGiftEarnings(event.message, senderId: event.senderId),
        );
      },
    );
  }

  /// Tells the room about a PK gift: a chat line for everyone, and the gift
  /// itself on phones that miss the server's PK event.
  Future<void> announcePkGift(
    PkGiftEvent gift, {
    String hostName = '',
    String hostId = '',
  }) async {
    unawaited(loadWalletBalance());
    final count = gift.quantity > 1 ? ' x${gift.quantity}' : '';
    final to = hostName.trim().isEmpty ? '' : ' to ${hostName.trim()}';
    final label = GiftMediaUtils.buildChatLabel(
      giftName: '${gift.giftName}$count$to',
      giftIcon: gift.iconUrl,
      animationUrl: gift.animationUrl,
      soundUrl: gift.soundUrl,
      senderId: _currentUserId(),
      // Any id marks it as a gift to one person, not to the whole room.
      receiverId: 'pk',
      giftId: gift.giftId,
      hitId:
          'pk~${gift.pkId}~${pkSideToApi(gift.targetSide)}~'
          '${gift.quantity}~${gift.pkPoints}~'
          '${DateTime.now().millisecondsSinceEpoch}~$hostId',
      // The server already counted it. Peers must not add earnings again.
      displayOnly: true,
    );
    try {
      final sent = isLiveStreamingSession
          ? await _sendExpressLiveMessage(label)
          : await ZegoUIKit().sendInRoomMessage(label);
      if (sent) return;
    } catch (_) {}
    if (isClosed) return;
    chatMessages.add({
      'sender': 'You',
      'message': stripGiftAnimMarker(label),
      'translation': '',
      'isTranslated': false,
      'isSystem': true,
    });
  }

  /// Shows a viewer's PK gift on the PK stage. False when it is not one, or its
  /// battle is not on this screen.
  bool _showPeerPkGift(GiftChatEvent event) {
    final hit = RegExp(
      r'\[\[giftHit:pk~([^\]]*)\]\]',
    ).firstMatch(event.message)?.group(1)?.split('~');
    if (hit == null || hit.length < 4) return false;
    if (!Get.isRegistered<PkV1Controller>()) return false;
    final pk = Get.find<PkV1Controller>();
    if (pk.session.value?.pkId != hit[0]) return false;
    final senderId = ZegoLiveIdUtils.toApiUserId(event.senderId);
    final row = liveViewers.firstWhereOrNull(
      (v) => _userIdsMatch(v['id']?.toString() ?? '', event.senderId),
    );
    final giftId =
        RegExp(
          r'\[\[giftId:([^\]]*)\]\]',
        ).firstMatch(event.message)?.group(1) ??
        '';
    var side = pk.sideOfHost(hit.length > 5 ? hit[5] : '');
    if (side == PkBattleSide.none) side = pkSideFromRaw(hit[1]);
    final gift = PkGiftEvent(
      pkId: hit[0],
      targetSide: side,
      giftId: giftId,
      giftName: 'Gift',
      iconUrl: '',
      animationUrl: parseGiftAnimUrl(event.message) ?? '',
      soundUrl: parseGiftSoundUrl(event.message) ?? '',
      quantity: int.tryParse(hit[2]) ?? 1,
      pkPoints: int.tryParse(hit[3]) ?? 0,
      senderId: senderId,
      senderName: row?['name']?.toString() ?? 'Viewer',
      senderAvatar: row?['avatarUrl']?.toString() ?? '',
    );
    pk.onRoomChatGift(gift);
    _relayPkGift(gift, stripGiftAnimMarker(event.message));
    return true;
  }

  void _maybeCelebrateIncomingEmoji(
    List<ZegoInRoomMessage> messages,
    String myUserId,
  ) {
    for (final message in messages) {
      final text = message.message;
      if (!_isEmojiMarker(text)) continue;
      final marker = _parseEmojiMarker(text);
      if (marker.isEmpty) continue;

      final senderId = marker['senderId'] ?? message.user.id;
      if (_userIdsMatch(senderId, myUserId)) continue;

      final key =
          marker['clientReqId'] ??
          '${message.messageID}_${message.timestamp}_$senderId';
      if (!_playedEmojiEventKeys.add(key)) continue;

      final markerEmoji = {
        'id': marker['emojiId'] ?? '',
        'name': marker['name'] ?? 'Emoji',
        'image': marker['animationUrl'] ?? marker['image'] ?? '',
        'animationUrl': marker['animationUrl'] ?? marker['image'] ?? '',
        'code': marker['code'] ?? '',
        'category': 'emoji',
      };
      final emoji = _mergeEmojiForPlayback(
        _emojiById(marker['emojiId'] ?? '') ?? markerEmoji,
        markerEmoji,
      );
      _showSeatEmojiReaction(senderId: senderId, emoji: emoji);
    }
  }

  /// Updates seat diamonds + local session earnings when a peer gift arrives.
  Future<void> _handlePeerGiftEarnings(
    String chatMessage, {
    required String senderId,
  }) async {
    // Lucky sends are announced for the animation only. They must not
    // change seat diamonds or host earnings the way a paid room gift does.
    if (chatMessage.contains('[[giftDisplayOnly:1]]')) return;
    final scope = parseGiftScope(chatMessage);
    final receiverId = parseGiftReceiverId(chatMessage);
    final fromId = parseGiftSenderId(chatMessage) ?? senderId;
    final price =
        parseGiftPrice(chatMessage) ??
        _giftPriceFromCatalogMessage(chatMessage);
    final creditedIds = parseGiftCreditedUserIds(chatMessage);
    final amountEach = parseGiftAmountEach(chatMessage);
    final creditAmount = GiftShareEconomics.creditAmount(
      coinsSpent: price,
      isRoomShare: scope == 'room',
      recipientCount: creditedIds.isNotEmpty
          ? creditedIds.length
          : _roomGiftRecipientIds(excludeUserId: fromId).length,
      apiAmountEach: amountEach,
    );

    // Room → seated users only (or credited_user_ids when present).
    if (creditAmount > 0) {
      _bumpSeatDiamonds(
        scope: scope,
        receiverId: receiverId,
        amount: creditAmount,
        excludeUserId: fromId,
        creditedUserIds: creditedIds,
      );
    }
    if (isAudioVideoRoom) {
      unawaited(loadAudioRoomSeats());
    }

    final hostEarns = _hostEarnsGift(
      scope: scope,
      receiverId: receiverId,
      senderId: fromId,
      creditedUserIds: creditedIds,
    );
    var hostEarned = 0;
    if (hostEarns && !_exitReported) {
      if (!isAudioVideoRoom) {
        final before = sessionEarnings.displayCoins;
        hostEarned = SessionEarningsUtils.ingestIncomingGiftChat(
          tracker: sessionEarnings,
          chatMessage: chatMessage,
          giftCatalog: giftCatalog.toList(),
          earnsGift: true,
        );
        if (hostEarned <= 0 && creditAmount > 0) {
          sessionEarnings.applyDelta(coins: creditAmount);
          hostEarned = creditAmount;
        } else if (hostEarned <= 0) {
          await _refreshSessionEarnings();
          hostEarned = sessionEarnings.displayCoins - before;
        }
      } else {
        hostEarned = creditAmount;
      }
    }

    unawaited(
      _playGiftCoinFliesAfterCelebration(
        hostEarnedCoins: hostEarned > 0
            ? hostEarned
            : (hostEarns && creditAmount > 0 ? creditAmount : 0),
        audienceUserIds: _creditedAudienceSeatUserIds(
          scope: scope,
          receiverId: receiverId,
          excludeUserId: fromId,
          creditedUserIds: creditedIds,
        ),
        amountEach: creditAmount,
      ),
    );
  }

  int _giftPriceFromCatalogMessage(String chatMessage) {
    final name = GiftMediaUtils.giftNameFromChatLabel(
      chatMessage,
    ).toLowerCase();
    if (name.isNotEmpty && name != 'gift') {
      for (final gift in giftCatalog) {
        if ((gift['name'] ?? '').trim().toLowerCase() == name) {
          return int.tryParse(gift['price'] ?? '0') ?? 0;
        }
      }
    }
    return 0;
  }

  bool _currentUserIsSvip() {
    if (viewerIsSvip.value) return true;
    if (!Get.isRegistered<UserSessionController>()) return false;
    return Get.find<UserSessionController>().isSvipMember;
  }

  /// Followers and the host sit immediately. VIP and SVIP request like everyone else.
  bool get viewerSitsWithoutApproval =>
      isHost.value || viewerFollowsHost.value;

  Future<void> _syncViewerSvipFlag() async {
    if (!Get.isRegistered<UserSessionController>()) return;
    final session = Get.find<UserSessionController>();
    // Local expiry can be empty after a purchase on another install.
    // Profile vipLevel 5 is what the server sends for Niks.
    if (!_svipProfileSynced) {
      _svipProfileSynced = true;
      final refreshed = await session.refreshProfileFromApi(
        isShowLoader: false,
      );
      if (!refreshed) await session.refreshSvipMembership();
    } else {
      await session.refreshSvipMembership();
    }
    final active = session.isSvipMember;
    if (viewerIsSvip.value != active) viewerIsSvip.value = active;
  }

  /// Floor rows often omit vip level. Confirm SVIP once, then cache it.
  Future<bool> _isFloorUserSvip(FloorAudienceUser user) async {
    if (user.isSvip) return true;
    final id = user.userId.trim();
    if (id.isEmpty) return false;
    final cached = _floorSvipCache[id];
    if (cached != null) return cached;
    final response = await UserRepo().getPublicProfile(
      userId: id,
      isShowLoader: false,
    );
    final data = response?['data'];
    final map = data is Map
        ? Map<String, dynamic>.from(data)
        : <String, dynamic>{};
    final nested = map['user'];
    final active = readAudioUserIsSvip(
      map,
      nested is Map ? Map<String, dynamic>.from(nested) : null,
    );
    _floorSvipCache[id] = active;
    return active;
  }

  /// Seat payloads often omit SVIP. Cache the public-profile result.
  bool isKnownSvipUser(String userId) => _floorSvipCache[userId.trim()] == true;

  Future<bool> _targetIsSvip(AudioRoomSeatModel seat) async {
    // Party-room payloads do not send vipLevel. Niks arrives as isVIP.
    if (seat.isSvip || seat.isVip) return true;
    final id = seat.userId.trim();
    if (id.isEmpty) return false;
    return _isFloorUserSvip(
      FloorAudienceUser(userId: id, name: seat.name, isVip: seat.isVip),
    );
  }

  Future<bool> _blockSvipModeration(
    AudioRoomSeatModel seat,
    String action,
  ) async {
    if (!await _targetIsSvip(seat)) return false;
    _showRoomToast(
      action,
      'SVIP members cannot be muted or removed by the host.',
      isWarning: true,
    );
    return true;
  }

  Map<String, dynamic> _mapZegoMessage(
    ZegoInRoomMessage message,
    String myUserId,
  ) {
    final senderName = message.user.name.isNotEmpty
        ? message.user.name
        : 'Viewer';
    final isMine = message.user.id == myUserId;
    final text = message.message;
    final isGift = text.startsWith('🎁 ');

    final isSvip = isMine && !isGift && _currentUserIsSvip();

    return {
      'sender': isMine ? 'You' : senderName,
      // Hide the embedded animation marker from the chat bubble.
      'message': isGift ? stripGiftAnimMarker(text) : text,
      'translation': '',
      'isTranslated': false,
      'isSystem': isGift,
      // Only this user's own lines. Other viewers need the room payload.
      'isSvip': isSvip,
    };
  }

  void handleZegoLoginFailed(int errorCode) {
    isZegoConnected.value = false;
    connectionIssue.value =
        'Could not join live room (error $errorCode). '
        'Verify Zego App ID / App Sign in the console.';
    if (Get.isSnackbarOpen) {
      Get.closeAllSnackbars();
    }
    _showRoomToast('Live stream', connectionIssue.value, isError: true);
  }

  void onGroupCallRoomConnected({bool bindMessages = true}) {
    isZegoConnected.value = true;
    if (connectionIssue.value.isNotEmpty) {
      connectionIssue.value = '';
    }
    if (bindMessages) {
      _bindGroupCallMessageListener();
    }
    _bindGroupCallUserListener();
    if (isVideoRoom) {
      unawaited(_openVideoRoomCameraWithBeauty());
    }
  }

  /// Keep viewer/participant count reactive for gift visibility in video rooms.
  void _bindGroupCallUserListener() {
    _userSub?.cancel();
    _mediaSub?.cancel();
    try {
      final kit = ZegoUIKit();
      _syncGroupCallUsers(kit.getAllUsers());
      _userSub = kit.getUserListStream().listen(_syncGroupCallUsers);
      _mediaSub = kit.getAudioVideoListStream().listen((_) {
        zegoMediaUsersTick.value++;
      });
    } catch (_) {
      // Zego user stream may not be ready yet on first connect.
    }
  }

  void _syncGroupCallUsers(List<ZegoUIKitUser> users) {
    viewerCount.value = users.length;
    zegoMediaUsersTick.value++;
    _syncViewers(users);
  }

  void handleGroupCallRoomLoginFailed(int errorCode) {
    if (isZegoConnected.value) return;
    _showGroupCallLoginError(errorCode: errorCode);
  }

  void handleGroupCallRoomError(ZegoUIKitError error) {
    final method = error.method.toLowerCase();
    final isLoginError =
        error.code == ZegoUIKitErrorCode.roomLoginError ||
        method.contains('loginroom') ||
        method.contains('joinroom');

    // The prebuilt call error stream also reports participant media/device
    // errors. Those are not local room-login failures and must not alarm hosts.
    if (!isLoginError || isZegoConnected.value) return;
    _showGroupCallLoginError(errorCode: error.code);
  }

  void _showGroupCallLoginError({required int errorCode}) {
    isZegoConnected.value = false;
    connectionIssue.value =
        'Could not join room (error $errorCode). Please try again.';
    if (Get.isSnackbarOpen) {
      Get.closeAllSnackbars();
    }
    _showRoomToast('Room call', connectionIssue.value, isError: true);
  }

  void _validateStreamingInput() {
    final liveId = roomId.value.trim();
    if (liveId.isEmpty || liveId == 'test_room' || liveId == 'null') {
      connectionIssue.value = isGroupCallRoom
          ? 'Room id is missing. Please ask backend to return room_id, roomId, zegoLiveId, or channelName.'
          : 'Live stream id is missing. Please ask backend to return zegoLiveId or channelName for this room.';
      return;
    }

    // Hosts publish live streams on the backend room id, so audience payloads
    // that only carry a backend room id can still join the right Zego channel.
    connectionIssue.value = '';
  }

  String? _extractStreamingId(Map<String, dynamic> roomData) {
    const keys = [
      'zegoLiveId',
      'zego_live_id',
      'zegoRoomId',
      'zego_room_id',
      'channelName',
      'channel_name',
      'liveStreamingId',
      'livestreamingId',
      'live_streaming_id',
      'liveStreamId',
      'live_id',
      'liveId',
    ];

    return _firstNonEmpty(roomData, keys);
  }

  String? _extractBackendRoomId(Map<String, dynamic> roomData) {
    // Prefer real REST room UUIDs / ObjectIds. Skip Zego `ls_…` channel ids —
    // send-gift and other economy APIs reject those as roomId.
    Map<String, dynamic>? asMap(dynamic value) {
      if (value is Map) return Map<String, dynamic>.from(value);
      return null;
    }

    final nested =
        asMap(roomData['room']) ??
        asMap(roomData['liveStreaming']) ??
        asMap(roomData['live_streaming']) ??
        asMap(roomData['data']) ??
        const <String, dynamic>{};

    const preferredKeys = [
      'backendRoomId',
      'backend_room_id',
      'roomUuid',
      'room_uuid',
      'room_id',
      'roomId',
      '_id',
      'id',
    ];

    String? pick(Map<String, dynamic> source, List<String> keys) {
      for (final key in keys) {
        final value = _firstNonEmpty(source, [key]);
        if (value == null || value.isEmpty) continue;
        if (_isZegoLiveChannelId(value)) continue;
        return value.trim();
      }
      return null;
    }

    final fromPreferred =
        pick(roomData, preferredKeys) ?? pick(nested, preferredKeys);
    if (fromPreferred != null) return fromPreferred;

    // Legacy live payloads sometimes only carry the REST id on streaming keys.
    const legacyKeys = [
      'liveStreamingId',
      'live_streaming_id',
      'liveStreamId',
      'live_id',
      'liveId',
    ];
    return pick(roomData, legacyKeys) ?? pick(nested, legacyKeys);
  }

  bool _isZegoLiveChannelId(String value) {
    return ZegoLiveIdUtils.isZegoLiveChannelId(value);
  }

  String? _extractReceiverId(Map<String, dynamic> roomData) {
    return resolveHostId(roomData);
  }

  String? _firstNonEmpty(Map<String, dynamic> roomData, List<String> keys) {
    return readRoomField(roomData, keys);
  }

  /// WhatsApp-status-style heart burst (live streaming only).
  void triggerHeartReaction({int count = 16, int staggerMs = 120}) {
    if (!isLiveStreamingSession) return;
    _emitHeartReactionBurst(count: count, staggerMs: staggerMs);
  }

  /// Tap-to-heart on the live video plane (throttled to avoid frame drops).
  void onLiveVideoTap() {
    if (!isLiveStreamingSession) return;
    final now = DateTime.now();
    if (_lastHeartTapAt != null &&
        now.difference(_lastHeartTapAt!) < const Duration(milliseconds: 160)) {
      return;
    }
    _lastHeartTapAt = now;
    triggerHeartReaction(count: 12, staggerMs: 95);
  }

  void _startContinuousHeartReactions() {
    if (!isLiveStreamingSession || _heartReactionTimer != null) return;
    Timer(const Duration(milliseconds: 900), () {
      if (!isClosed && isLiveStreamingSession) {
        _emitHeartReactionBurst(count: 7, staggerMs: 130);
      }
    });
    _heartReactionTimer = Timer.periodic(const Duration(milliseconds: 4200), (
      _,
    ) {
      if (!isClosed && isLiveStreamingSession) {
        _emitHeartReactionBurst(count: 7, staggerMs: 130);
      }
    });
  }

  void _stopContinuousHeartReactions() {
    _heartReactionTimer?.cancel();
    _heartReactionTimer = null;
    heartReactionTokens.clear();
  }

  void _emitHeartReactionBurst({required int count, required int staggerMs}) {
    // Send a richer burst so audience reactions feel lively in the live room.
    for (var i = 0; i < count; i++) {
      Future<void>.delayed(Duration(milliseconds: staggerMs * i), () {
        if (!isClosed) {
          _heartReactionSeq++;
          heartReactionTokens.add(_heartReactionSeq);
        }
      });
    }
  }

  void removeHeartReactionToken(int token) {
    heartReactionTokens.remove(token);
  }

  void _startLiveDurationTimer() {
    if (!isLiveStreamingSession || _liveDurationTimer != null) return;
    _updateLiveDurationLabels();
    _liveDurationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!isClosed && isLiveStreamingSession) {
        _updateLiveDurationLabels();
      }
    });
  }

  void _stopLiveDurationTimer() {
    _liveDurationTimer?.cancel();
    _liveDurationTimer = null;
  }

  void _updateLiveDurationLabels() {
    final startedAt = _resolveLiveStartedAtUtc();
    final localSeconds = DateTime.now()
        .toUtc()
        .difference(startedAt)
        .inSeconds
        .clamp(0, 1 << 31);
    final currentSeconds = _apiCurrentLiveSeconds == null
        ? localSeconds
        : (_apiCurrentLiveSeconds! > localSeconds
              ? _apiCurrentLiveSeconds!
              : localSeconds);
    liveElapsedLabel.value = _formatLiveElapsed(
      Duration(seconds: currentSeconds),
    );

    final apiSeconds =
        _apiTotalLiveSeconds ?? (_apiPreviousLiveSeconds + currentSeconds);
    apiLiveElapsedLabel.value = _formatLiveElapsed(
      Duration(seconds: apiSeconds),
    );
  }

  void _ingestLiveTimeLog(dynamic raw) {
    if (!isLiveStreamingSession) return;
    final maps = _collectLiveTimeMaps(raw);
    if (maps.isEmpty) return;

    final startedAt = _readDateTimeFromMaps(maps, const [
      'startedAt',
      'started_at',
      'createdAt',
      'created_at',
    ]);
    if (startedAt != null) {
      _apiLiveStartedAtUtc = startedAt.toUtc();
    }

    final previousSeconds = _readSecondsFromMaps(
      maps,
      secondsKeys: const ['previousLiveSeconds', 'previous_live_seconds'],
      hoursKeys: const ['previousLiveHours', 'previous_live_hours'],
    );
    if (previousSeconds != null) {
      _apiPreviousLiveSeconds = previousSeconds;
    }

    _apiCurrentLiveSeconds = _readSecondsFromMaps(
      maps,
      secondsKeys: const [
        'durationSeconds',
        'duration_seconds',
        'sessionDurationSeconds',
        'session_duration_seconds',
      ],
      hoursKeys: const [
        'durationHours',
        'duration_hours',
        'sessionDurationHours',
        'session_duration_hours',
      ],
    );

    _apiTotalLiveSeconds = _readSecondsFromMaps(
      maps,
      secondsKeys: const ['totalLiveSeconds', 'total_live_seconds'],
      hoursKeys: const ['totalLiveHours', 'total_live_hours'],
    );
    _updateLiveDurationLabels();
  }

  List<Map<String, dynamic>> _collectLiveTimeMaps(dynamic raw) {
    final maps = <Map<String, dynamic>>[];
    void visit(dynamic value) {
      if (value is! Map) return;
      final map = Map<String, dynamic>.from(value);
      maps.add(map);
      for (final key in const [
        'data',
        'room',
        'liveStreaming',
        'live_streaming',
        'liveStreamDetails',
        'live_stream_details',
        'sessionEarnings',
        'session_earnings',
        'earnings',
      ]) {
        visit(map[key]);
      }
    }

    visit(raw);
    return maps;
  }

  int? _readSecondsFromMaps(
    List<Map<String, dynamic>> maps, {
    required List<String> secondsKeys,
    required List<String> hoursKeys,
  }) {
    final seconds = _readNumberFromMaps(maps, secondsKeys);
    if (seconds != null) {
      return seconds.round().clamp(0, 1 << 31);
    }
    final hours = _readNumberFromMaps(maps, hoursKeys);
    if (hours == null) return null;
    return (hours * 3600).round().clamp(0, 1 << 31);
  }

  num? _readNumberFromMaps(List<Map<String, dynamic>> maps, List<String> keys) {
    for (final map in maps) {
      for (final key in keys) {
        final value = map[key];
        if (value is num) return value;
        if (value is String) {
          final parsed = num.tryParse(value.trim());
          if (parsed != null) return parsed;
        }
      }
    }
    return null;
  }

  DateTime? _readDateTimeFromMaps(
    List<Map<String, dynamic>> maps,
    List<String> keys,
  ) {
    for (final map in maps) {
      for (final key in keys) {
        final value = map[key]?.toString().trim() ?? '';
        if (value.isEmpty) continue;
        final parsed = DateTime.tryParse(value);
        if (parsed != null) return parsed;
      }
    }
    return null;
  }

  String _formatLiveElapsed(Duration duration) {
    final seconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final remainingSeconds = seconds % 60;
    final minuteLabel = minutes.toString().padLeft(2, '0');
    final secondLabel = remainingSeconds.toString().padLeft(2, '0');
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:$minuteLabel:$secondLabel';
    }
    return '$minuteLabel:$secondLabel';
  }

  Future<void> sendMessage() async {
    final text = chatTextController.text.trim();
    if (text.isEmpty) return;

    final badWords = ['bad', 'scam', 'spam', 'abuse', 'hate', 'cheat', 'fraud'];
    var moderatedText = text;
    var containsBadWord = false;

    for (final word in badWords) {
      if (moderatedText.toLowerCase().contains(word)) {
        containsBadWord = true;
        final replacement = '*' * word.length;
        moderatedText = moderatedText.replaceAll(
          RegExp(word, caseSensitive: false),
          replacement,
        );
      }
    }

    chatTextController.clear();

    // Always really send. A message kept only on this phone looked sent while
    // nobody else in the room could read it.
    var sent = await _sendRoomText(moderatedText);
    if (!sent) {
      await Future<void>.delayed(const Duration(milliseconds: 700));
      if (isClosed) return;
      sent = await _sendRoomText(moderatedText);
    }
    if (!sent) {
      if (isClosed) return;
      // Give the words back so they can be sent again.
      if (chatTextController.text.isEmpty) chatTextController.text = text;
      _showRoomToast(
        'Message not sent',
        'Check your connection and try again.',
        isError: true,
      );
      return;
    }

    _relayPkChat(
      Get.isRegistered<UserSessionController>()
          ? Get.find<UserSessionController>().displayName
          : hostName.value,
      moderatedText,
    );

    if (containsBadWord) {
      _showRoomToast(
        'Moderation Filter',
        'Your comment was automatically filtered to keep the room safe.',
        isWarning: true,
      );
    }
  }

  Future<bool> _sendRoomText(String text) async {
    try {
      // Group-call (audio/video) rooms have no live-streaming facade mounted,
      // so their chat must go through the base UIKit message bus directly.
      return isLiveStreamingSession
          ? await _sendExpressLiveMessage(text)
          : isGroupCallRoom
          ? await ZegoUIKit().sendInRoomMessage(text)
          : await ZegoUIKitPrebuiltLiveStreamingController().message.send(text);
    } catch (_) {
      return false;
    }
  }

  Future<bool> _sendExpressLiveMessage(String message) async {
    final room = liveZegoRoomId.trim();
    if (room.isEmpty) return false;
    final result = await ZegoExpressEngine.instance.sendBroadcastMessage(
      room,
      message,
    );
    final sent = result.errorCode == 0;
    if (sent) {
      final isGift = GiftMediaUtils.isGiftChatMessage(message);
      chatMessages.add({
        'sender': 'You',
        'message': isGift ? stripGiftAnimMarker(message) : message,
        'translation': '',
        'isTranslated': false,
        'isSystem': isGift,
        'isSvip': !isGift && _currentUserIsSvip(),
      });
    }
    return sent;
  }

  void receiveExpressLiveMessages(List<ZegoBroadcastMessageInfo> messages) {
    if (messages.isEmpty) return;
    final localId = ZegoLiveIdUtils.sanitizeUserId(_currentUserId());
    final incoming = <Map<String, dynamic>>[];
    final giftEvents = <GiftChatEvent>[];

    for (final message in messages) {
      final senderId = ZegoLiveIdUtils.sanitizeUserId(message.fromUser.userID);
      if (senderId.isNotEmpty && senderId == localId) continue;
      final text = message.message;
      if (GiftMediaUtils.isGiftChatMessage(text)) {
        giftEvents.add((
          key: 'express_${message.messageID}_${message.sendTime}_$senderId',
          senderId: senderId,
          message: text,
        ));
        incoming.add({
          'sender': message.fromUser.userName.trim().isEmpty
              ? 'Viewer'
              : message.fromUser.userName.trim(),
          'message': stripGiftAnimMarker(text),
          'translation': '',
          'isTranslated': false,
          'isSystem': true,
        });
        continue;
      }
      incoming.add({
        'sender': message.fromUser.userName.trim().isEmpty
            ? 'Viewer'
            : message.fromUser.userName.trim(),
        'message': text,
        'translation': '',
        'isTranslated': false,
        'isSystem': false,
      });
      _relayPkChat(message.fromUser.userName, text);
    }

    if (giftEvents.isNotEmpty) {
      _giftCelebrationTracker
        ..expectNoHistory()
        ..onGiftMessages(
        myUserId: localId,
        shownElsewhere: _showPeerPkGift,
        events: giftEvents,
        giftCatalog: giftCatalog.toList(),
        onPeerGift: (event) {
          unawaited(
            _handlePeerGiftEarnings(event.message, senderId: event.senderId),
          );
        },
      );
    }

    if (incoming.isNotEmpty) {
      chatMessages.addAll(incoming);
    }
  }

  /// Removes Express room users that left the live channel.
  void removeExpressLiveUsers(Iterable<String> userIds) {
    if (!isLiveStreamingSession) return;
    final ids = userIds.map((id) => id.trim()).where((id) => id.isNotEmpty);
    if (ids.isEmpty) return;
    _markLiveJoinLeft(ids);
    liveViewers.removeWhere((item) {
      final id = item['id']?.toString() ?? '';
      return ids.any((left) => _userIdsMatch(left, id));
    });
    viewerCount.value = liveViewers.length;
    _updatePeakAudienceCount();
  }

  /// Keeps [liveViewers] in sync for Express live (UIKit user stream is not mounted).
  void syncExpressLiveUsers({
    required List<({String id, String name})> users,
    required bool replaceAll,
  }) {
    if (!isLiveStreamingSession) return;
    final normalizedHostId = ZegoLiveIdUtils.sanitizeUserId(
      hostZegoUserId.value.isNotEmpty ? hostZegoUserId.value : receiverId.value,
    );
    final hostTargetId = receiverId.value.trim();
    final mySanitized = ZegoLiveIdUtils.sanitizeUserId(_currentUserId());

    final previousById = _viewersById();
    List<Map<String, dynamic>> mapped() {
      return users.map((user) {
        final normalizedUserId = ZegoLiveIdUtils.sanitizeUserId(user.id);
        final isHostUser =
            normalizedHostId.isNotEmpty && normalizedUserId == normalizedHostId;
        final isCurrentUser =
            mySanitized.isNotEmpty && normalizedUserId == mySanitized;
        return _viewerRow(
          id: user.id,
          targetId: isHostUser && hostTargetId.isNotEmpty
              ? hostTargetId
              : ZegoLiveIdUtils.toApiUserId(user.id),
          name: user.name.trim().isNotEmpty ? user.name.trim() : 'Viewer',
          isHostUser: isHostUser,
          isCurrentUser: isCurrentUser,
          avatarUrl: isHostUser ? hostAvatarUrl.value : null,
          previous: previousById[ZegoLiveIdUtils.sanitizeUserId(user.id)],
        );
      }).toList();
    }

    if (replaceAll) {
      liveViewers.assignAll(mapped());
    } else {
      final next = liveViewers.toList();
      for (final viewer in mapped()) {
        final id = viewer['id']?.toString() ?? '';
        final index = next.indexWhere(
          (item) => _userIdsMatch(item['id']?.toString() ?? '', id),
        );
        if (index >= 0) {
          next[index] = {...next[index], ...viewer};
        } else {
          next.add(viewer);
        }
      }
      liveViewers.assignAll(next);
    }
    viewerCount.value = liveViewers.length;
    _recordLiveJoinsFromViewers(mapped());
    _updatePeakAudienceCount();
  }

  void _recordLiveJoinsFromViewers(List<Map<String, dynamic>> viewers) {
    if (!isLiveStreamingSession || !isHost.value) return;
    final now = DateTime.now().toUtc().toIso8601String();
    for (final viewer in viewers) {
      final id = (viewer['targetId'] ?? viewer['id'])?.toString().trim() ?? '';
      if (id.isEmpty) continue;
      final isHostUser = viewer['isHost'] == true;
      final existing = _liveJoinRecords[id];
      if (existing != null) continue;
      _liveJoinRecords[id] = {
        'userId': id,
        'userName': viewer['name']?.toString() ?? '',
        'role': isHostUser ? 'host' : 'audience',
        'joinedAt': now,
      };
    }
  }

  void _updatePeakAudienceCount() {
    if (!isLiveStreamingSession) return;
    final audience = liveViewers.where((v) => v['isHost'] != true).length;
    if (audience > _peakAudienceCount) {
      _peakAudienceCount = audience;
    }
  }

  void _markLiveJoinLeft(Iterable<String> userIds) {
    if (!isLiveStreamingSession || !isHost.value) return;
    final leftAt = DateTime.now().toUtc().toIso8601String();
    for (final raw in userIds) {
      final id = raw.trim();
      if (id.isEmpty) continue;
      final record = _liveJoinRecords[id];
      if (record == null) continue;
      if (record['leftAt'] != null) continue;
      final joinedAt = DateTime.tryParse(record['joinedAt']?.toString() ?? '');
      final left = DateTime.tryParse(leftAt);
      final watch = (joinedAt != null && left != null)
          ? left.difference(joinedAt).inSeconds.clamp(0, 1 << 31)
          : null;
      _liveJoinRecords[id] = {
        ...record,
        'leftAt': leftAt,
        if (watch != null) 'watchDurationSeconds': watch,
      };
    }
  }

  Future<void> translateMessage(int index) async {
    if (index < 0 || index >= chatMessages.length) return;
    final msg = chatMessages[index];
    final text = msg['message']?.toString() ?? '';
    if (text.isEmpty || msg['isSystem'] == true) return;

    if (msg['translation'] != null &&
        msg['translation'].toString().isNotEmpty) {
      final currentVal = msg['isTranslated'] ?? false;
      chatMessages[index] = {...msg, 'isTranslated': !currentVal};
      return;
    }

    try {
      final response = await _roomRepo.translateText(
        text: text,
        targetLang: 'en',
        isShowLoader: false,
      );
      final translated =
          response?['data']?['translatedText']?.toString() ??
          response?['data']?['text']?.toString();
      if (translated != null && translated.isNotEmpty) {
        chatMessages[index] = {
          ...msg,
          'translation': translated,
          'isTranslated': true,
        };
        return;
      }
    } catch (_) {}

    _showRoomToast(
      'Translation',
      'This message is already in your native language.',
      isWarning: true,
    );
  }

  Future<void> loadGiftCatalog() {
    return GiftCatalogStore.ensureRegistered().applyTo(
      target: giftCatalog,
      isLoading: isLoadingGifts,
    );
  }

  /// Drops lucky taps that have not been sent yet. The sheet calls this on close.
  void cancelPendingLuckyGifts() {
    _luckyGiftQueue.clear();
  }

  Future<void> sendGift(
    Map<String, String> gift, {
    int comboCount = 1,
    bool keepSheetOpen = false,
  }) async {
    if (GiftMediaUtils.isLuckyCategory(gift['category']) ||
        gift['isLucky'] == 'true') {
      await _sendLuckyFromGiftMap(gift);
      return;
    }
    if (_giftSendInFlight) {
      if (keepSheetOpen) {
        _luckyGiftQueue.add(Map<String, String>.from(gift));
      }
      return;
    }

    // Live hosts cannot send gifts (self or room share) per product rule.
    if (isLiveStreamingSession && isHost.value) {
      if (keepSheetOpen) _luckyGiftQueue.clear();
      _showRoomToast(
        'Gift disabled',
        'Hosts cannot send gifts during their own live stream.',
        isWarning: true,
      );
      return;
    }

    final count = comboCount < 1 ? 1 : comboCount;
    final int price = int.tryParse(gift['price'] ?? '0') ?? 0;
    final totalCost = price * count;
    final spendableDiamonds = await _giftSpendDiamondsFromWallet();
    if (!canAffordGift(
      diamonds: spendableDiamonds,
      giftPrice: price,
      count: count,
    )) {
      if (keepSheetOpen) _luckyGiftQueue.clear();
      _showRoomToast(
        'Insufficient Coins',
        'You need ${totalCost - spendableDiamonds} more diamonds to send this gift.',
        isError: true,
      );
      return;
    }

    final giftId = (gift['id'] ?? gift['_id'] ?? gift['giftId'] ?? '')
        .toString()
        .trim();
    // Party rooms: backend UUID. Live: liveStreamingId (often ls_…) with UUID retry.
    var currentRoomId = economyGiftRoomId;
    final scope = isRoomGiftMode.value ? 'room' : 'user';
    final currentReceiverId = scope == 'room'
        ? ''
        : (selectedGiftReceiverId.value?.trim().isNotEmpty == true
              ? selectedGiftReceiverId.value!.trim()
              : receiverId.value.trim());

    // Keep seats fresh so room-gift gating matches backend seated recipients.
    if (scope == 'room' && isAudioVideoRoom) {
      await loadAudioRoomSeats(showErrors: false);
    }

    final myId = _currentUserId();
    if (scope == 'user' &&
        currentReceiverId.isNotEmpty &&
        _userIdsMatch(currentReceiverId, myId)) {
      if (keepSheetOpen) _luckyGiftQueue.clear();
      _showRoomToast(
        'Gift not sent',
        'You cannot send a gift to yourself.',
        isError: true,
      );
      return;
    }

    final seatedRecipients = scope == 'room'
        ? _roomGiftRecipientIds(excludeUserId: myId)
        : const <String>[];

    // Share-to-all: sender pays the catalog price once; 80% is split among others.
    if (scope == 'room') {
      if (seatedRecipients.isEmpty) {
        if (keepSheetOpen) _luckyGiftQueue.clear();
        _showRoomToast(
          'No audience',
          isAudioVideoRoom
              ? 'No other seated users can receive this gift. Wait until someone is on a mic seat.'
              : "There's no audience to share gifts. Please wait for someone to join",
          isWarning: true,
        );
        return;
      }
    }

    if (giftId.isEmpty ||
        currentRoomId.isEmpty ||
        (scope == 'user' && currentReceiverId.isEmpty)) {
      final missing = <String>[
        if (giftId.isEmpty) 'gift id',
        if (currentRoomId.isEmpty) 'room id',
        if (scope == 'user' && currentReceiverId.isEmpty) 'receiver id',
      ].join(', ');
      if (keepSheetOpen) _luckyGiftQueue.clear();
      _showRoomToast(
        'Gift not sent',
        'Missing $missing from live room data.',
        isError: true,
      );
      return;
    }

    final sessionType = isAudioVideoRoom
        ? (isVideoRoom ? 'video_room' : 'audio_room')
        : 'live_stream';

    _giftSendInFlight = true;
    var sent = 0;
    var dropLuckyQueue = false;
    try {
      for (var i = 0; i < count; i++) {
        Future<Map<String, dynamic>?> postGift({
          required String roomIdForGift,
          required String giftScope,
          String? receiver,
          List<String>? seated,
        }) {
          return _economyRepo.sendGift(
            receiverId: giftScope == 'room' ? null : receiver,
            giftId: giftId,
            roomId: roomIdForGift,
            scope: giftScope,
            seatedUserIds: giftScope == 'room' ? seated : null,
            sessionType: sessionType,
            isShowLoader: !keepSheetOpen && i == 0,
          );
        }

        var response = await postGift(
          roomIdForGift: currentRoomId,
          giftScope: scope,
          receiver: currentReceiverId,
          seated: seatedRecipients,
        );

        // Live: if primary id (often ls_…) is rejected, retry UUID (or vice versa).
        final alternateRoomId = economyGiftRoomIdAlternate;
        if (!isEconomyApiSuccess(response) &&
            isLiveStreamingSession &&
            alternateRoomId.isNotEmpty &&
            isGiftRoomContextError(response)) {
          response = await postGift(
            roomIdForGift: alternateRoomId,
            giftScope: scope,
            receiver: currentReceiverId,
            seated: seatedRecipients,
          );
          if (isEconomyApiSuccess(response)) {
            currentRoomId = alternateRoomId;
          }
        }

        // Backend `scope=room` often ignores seatedUserIds and says no seats even
        // when we sent them. Live streams have no mic seats — fall back to a
        // direct user gift (host for audience room-shares, or the sole peer).
        if (!isEconomyApiSuccess(response) &&
            scope == 'room' &&
            seatedRecipients.isNotEmpty &&
            _isNoSeatedUsersGiftError(response)) {
          final fallbackReceiver = isLiveStreamingSession
              ? () {
                  final hostId = receiverId.value.trim();
                  if (hostId.isNotEmpty && !_userIdsMatch(hostId, myId)) {
                    return hostId;
                  }
                  return seatedRecipients.first;
                }()
              : (seatedRecipients.length == 1 ? seatedRecipients.first : null);
          if (fallbackReceiver != null) {
            response = await postGift(
              roomIdForGift: currentRoomId,
              giftScope: 'user',
              receiver: fallbackReceiver,
            );
            if (!isEconomyApiSuccess(response) &&
                isLiveStreamingSession &&
                alternateRoomId.isNotEmpty) {
              response = await postGift(
                roomIdForGift: alternateRoomId,
                giftScope: 'user',
                receiver: fallbackReceiver,
              );
            }
          }
        }

        if (!isEconomyApiSuccess(response)) {
          dropLuckyQueue = keepSheetOpen;
          _showRoomToast(
            sent == 0 ? 'Gift not sent' : 'Combo stopped',
            sent == 0
                ? (response?['message']?.toString() ??
                      'Unable to send this gift.')
                : 'Sent $sent of $count. ${response?['message'] ?? 'Unable to send the rest.'}',
            isError: true,
          );
          break;
        }

        sent++;
        await _handleGiftSendSuccess(
          gift: gift,
          price: price,
          scope: scope,
          myId: myId,
          currentReceiverId: currentReceiverId,
          response: response,
          creditedFallbackIds: seatedRecipients,
          playCelebration: false,
          playCoinFly: !keepSheetOpen,
          comboIndex: sent,
          comboTotal: count,
        );
        if (keepSheetOpen) {
          _playLuckyGiftImageFly(gift: gift, receiverId: currentReceiverId);
        }

        // Lucky gifts stay in the open sheet so the next tap can send again.
        // Other gifts close the sheet, then play the full-screen clip.
        if (!keepSheetOpen && sent == 1) {
          if (Get.isBottomSheetOpen == true) {
            Get.back<void>();
          }
          await Future<void>.delayed(const Duration(milliseconds: 300));
        }
        if (!keepSheetOpen) {
          GiftMediaUtils.showCelebration(
            giftName: gift['name'],
            animationUrl: GiftMediaUtils.animationUrlFromResponse(
              response,
              gift,
            ),
            soundUrl: GiftMediaUtils.soundUrlFromResponse(response, gift),
            enqueueIfBusy: sent > 1,
          );
        }
      }
    } finally {
      _giftSendInFlight = false;
      if (dropLuckyQueue) {
        _luckyGiftQueue.clear();
      } else if (keepSheetOpen && _luckyGiftQueue.isNotEmpty) {
        final next = _luckyGiftQueue.removeAt(0);
        unawaited(sendGift(next, keepSheetOpen: true));
      }
    }
  }

  bool _isNoSeatedUsersGiftError(Map<String, dynamic>? response) {
    final message = (response?['message'] ?? '').toString().toLowerCase();
    return message.contains('no seated user');
  }

  bool isGiftRoomContextError(Map<String, dynamic>? response) {
    final message = (response?['message'] ?? '').toString().toLowerCase();
    if (message.isEmpty) return false;
    final giftMissing =
        message.contains('gift') &&
        (message.contains('not found') ||
            message.contains('missing') ||
            message.contains('invalid') ||
            message.contains('required'));
    final roomMissing =
        message.contains('room') &&
        (message.contains('not found') ||
            message.contains('missing') ||
            message.contains('invalid') ||
            message.contains('required'));
    return giftMissing || roomMissing;
  }

  Future<void> _handleGiftSendSuccess({
    required Map<String, String> gift,
    required int price,
    required String scope,
    required String myId,
    required String currentReceiverId,
    required Map<String, dynamic>? response,
    List<String> creditedFallbackIds = const [],
    bool playCelebration = true,
    bool playCoinFly = true,
    int comboIndex = 1,
    int comboTotal = 1,
  }) async {
    final beforeEarnings = sessionEarnings.displayCoins;
    // Direct gifts only — room gifts credit peers via the chat broadcast.
    _applySessionEarningsFromGiftResponse(
      response: response,
      fallbackGiftPrice: price,
      scope: scope,
      receiverId: currentReceiverId.isEmpty ? null : currentReceiverId,
    );

    // When host is in PK, economy gift responses may include pkBattle scores.
    _applyPkBattleFromEconomyGiftResponse(response);

    var creditedIds = _parseCreditedUserIdsFromGiftResponse(response);
    if (creditedIds.isEmpty &&
        scope == 'room' &&
        creditedFallbackIds.isNotEmpty) {
      creditedIds = creditedFallbackIds;
    }
    final amountEachFromApi = _parseAmountEachFromGiftResponse(response);
    final creditAmount = GiftShareEconomics.creditAmount(
      coinsSpent: price,
      isRoomShare: scope == 'room',
      recipientCount: creditedIds.isNotEmpty
          ? creditedIds.length
          : (scope == 'room' ? creditedFallbackIds.length : 1),
      apiAmountEach: amountEachFromApi,
    );
    final amountEach = creditAmount;

    // Room → seated users only; user → targeted seat.
    _bumpSeatDiamonds(
      scope: scope,
      receiverId: currentReceiverId.isEmpty ? null : currentReceiverId,
      amount: creditAmount,
      excludeUserId: myId,
      creditedUserIds: creditedIds,
    );
    final earnedDelta = (sessionEarnings.displayCoins - beforeEarnings).clamp(
      0,
      1 << 30,
    );
    if (isAudioVideoRoom) {
      unawaited(loadAudioRoomSeats());
    }

    final animationUrl = GiftMediaUtils.animationUrlFromResponse(
      response,
      gift,
    );
    final soundUrl = GiftMediaUtils.soundUrlFromResponse(response, gift);

    if (playCelebration) {
      // Same timing as audio rooms for video / live / group: close the sheet
      // first so it never covers the SVGA celebration on either side.
      unawaited(
        GiftMediaUtils.dismissSheetThenCelebrate(
          giftName: gift['name'],
          animationUrl: animationUrl,
          soundUrl: soundUrl,
        ),
      );
    }

    // Host AppBar fly stays the same. Audience credits land on their seats.
    // Lucky sends skip this and fly the gift image instead.
    if (playCoinFly) {
      unawaited(
        _playGiftCoinFliesAfterCelebration(
          hostEarnedCoins: playCelebration ? earnedDelta : 0,
          audienceUserIds: _creditedAudienceSeatUserIds(
            scope: scope,
            receiverId: currentReceiverId.isEmpty ? null : currentReceiverId,
            excludeUserId: myId,
            creditedUserIds: creditedIds,
          ),
          amountEach: amountEach,
        ),
      );
    }

    unawaited(loadWalletBalance());

    // Broadcast gift markers so every peer in the Zego room can celebrate.
    final giftLabel = GiftMediaUtils.buildChatLabel(
      giftName: gift['name'],
      giftIcon: gift['icon'],
      animationUrl: animationUrl,
      soundUrl: soundUrl,
      scope: scope,
      senderId: myId,
      receiverId: scope == 'room' ? null : currentReceiverId,
      giftId: gift['id'],
      giftPrice: price,
      creditedUserIds: creditedIds,
      amountEach: amountEach,
      comboIndex: comboIndex,
      comboTotal: comboTotal,
    );
    // Await so peers receive each combo hit (Zego drops unawaited bursts).
    // Live streaming uses Express IM — UIKit in-room messages never reach peers.
    try {
      final sentOk = isLiveStreamingSession
          ? await _sendExpressLiveMessage(giftLabel)
          : await ZegoUIKit().sendInRoomMessage(giftLabel);
      if (!sentOk) {
        chatMessages.add({
          'sender': 'You',
          'message': stripGiftAnimMarker(giftLabel),
          'translation': '',
          'isTranslated': false,
          'isSystem': true,
        });
      }
    } catch (_) {
      chatMessages.add({
        'sender': 'You',
        'message': stripGiftAnimMarker(giftLabel),
        'translation': '',
        'isTranslated': false,
        'isSystem': true,
      });
    }
  }

  /// Bottom-bar gift entry for standalone live streams.
  ///
  /// Uses the same [GiftsBottomSheet] as audio/video rooms. Audience gifts the
  /// host (`scope=user`); host shares to viewers (`scope=room`) when possible.
  void openLiveStreamGiftSheet() {
    if (!isLiveStreamingSession) {
      openGiftsSheet();
      return;
    }
    // During host-vs-host PK, audience supports a side (not plain host gift).
    if (isInRoomPkActive) {
      openGiftsSheet(roomGift: true);
      return;
    }
    if (isHost.value) {
      _showRoomToast(
        'Gift disabled',
        'Hosts cannot send gifts during their own live stream.',
        isWarning: true,
      );
      return;
    }
    final roomKey = economyGiftRoomId;
    if (roomKey.isEmpty) {
      _showRoomToast(
        'Gift not available',
        'Live stream id is missing. Leave and rejoin, then try again.',
        isError: true,
      );
      return;
    }
    final hostId = receiverId.value.trim();
    if (hostId.isEmpty) {
      _showRoomToast(
        'Gift not available',
        'Host id is missing from this live stream.',
        isError: true,
      );
      return;
    }
    openGiftsSheet(
      receiverId: hostId,
      receiverName: hostName.value,
      roomGift: false,
    );
  }

  void openViewersSheet() {
    Get.bottomSheet(
      const LiveViewersSheet(),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
    );
  }

  void openHostProfileSheet() {
    final targetId = receiverId.value.trim();
    Get.bottomSheet(
      LiveHostProfileSheet(
        viewer: {
          'id': targetId,
          'targetId': targetId,
          'name': hostName.value,
          'avatarUrl': hostAvatarUrl.value,
          'avatarFrameUrl': hostAvatarFrameUrl.value,
          'isHost': true,
          'isCurrentUser': isHost.value || _isViewerCurrentUser(targetId),
        },
      ),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.58),
    );
  }

  void openViewerProfile(Map<String, dynamic> viewer) {
    Get.dialog(
      LiveViewerProfileDialog(viewer: viewer),
      barrierColor: Colors.black.withValues(alpha: 0.68),
    );
  }

  /// Points the open gift sheet at one team's host.
  void selectPkGiftSide(PkBattleSide side) {
    final battle = Get.find<PkV1Controller>().session.value;
    final host = side == PkBattleSide.b ? battle?.sideB : battle?.sideA;
    pkGiftSide.value = side;
    isRoomGiftMode.value = false;
    selectedGiftReceiverId.value = host?.hostId ?? '';
    selectedGiftReceiverName.value = host?.displayName ?? '';
  }

  /// Sends a catalog gift to the chosen team. True once the server took it.
  Future<bool> sendPkGift(Map<String, String> gift, {int comboCount = 1}) async {
    final side = pkGiftSide.value;
    if (side == null || !Get.isRegistered<PkV1Controller>()) return false;
    return Get.find<PkV1Controller>().sendGiftToSide(
      gift: PkGiftCatalogItem.fromJson(gift),
      side: side,
      quantity: comboCount,
    );
  }

  void openGiftsSheet({
    String? receiverId,
    String? receiverName,
    bool roomGift = true,
    bool skipFollowerPkTargetPicker = false,
    PkBattleSide? pkGiftSide,
  }) {
    final side = pkGiftSide;
    // Hosts cannot gift during an active host-vs-host PK.
    if (isInRoomPkActive && isHost.value) {
      _showRoomToast(
        'PK Battle',
        'Hosts can’t send gifts during PK. Viewers support a side with gifts.',
        isWarning: true,
      );
      return;
    }

    // Last 5s / reveal: freeze gifts without leaving the live room.
    if (isInRoomPkActive && Get.isRegistered<PkV1Controller>()) {
      final pk = Get.find<PkV1Controller>();
      if (pk.interactionsLocked.value ||
          pk.stage.value == PkArenaStage.finished) {
        _showRoomToast(
          'PK Battle',
          'Gifting is paused while the winner is revealed.',
          isWarning: true,
        );
        return;
      }
    }

    // Host-vs-host PK: the same sheet and gifts, sent to one of the teams.
    if (roomGift && isInRoomPkActive && Get.isRegistered<PkV1Controller>()) {
      if (GiftsBottomSheet.isOpenForPk) return;
      // Another sheet used to make this button do nothing at all.
      if (Get.isBottomSheetOpen == true) Get.back<void>();
      selectPkGiftSide(
        side ?? Get.find<PkV1Controller>().defaultGiftSide,
      );
      Get.bottomSheet(
        const GiftsBottomSheet(),
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        barrierColor: Colors.black.withValues(alpha: 0.6),
      );
      return;
    }
    this.pkGiftSide.value = null;

    final pkPlayers = audioRoomSeats
        .where(
          (seat) =>
              seat.occupied &&
              seat.pkBattle?.active == true &&
              seat.pkBattle?.mode == 'audio_follower_pk' &&
              seat.pkBattle?.status == 'active',
        )
        .toList();
    if (roomGift &&
        !skipFollowerPkTargetPicker &&
        !isVideoRoom &&
        pkPlayers.isNotEmpty) {
      Get.bottomSheet(
        FollowerPkGiftTargetSheet(
          players: pkPlayers.take(2).toList(),
          onSelected: (player) {
            Get.back();
            Future.delayed(const Duration(milliseconds: 120), () {
              openGiftsSheet(
                receiverId: player.userId,
                receiverName: player.name,
                roomGift: false,
                skipFollowerPkTargetPicker: true,
              );
            });
          },
        ),
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        barrierColor: Colors.black.withValues(alpha: 0.6),
      );
      return;
    }

    isRoomGiftMode.value = roomGift;
    // Room gifts have no single receiver (backend: receiver null + credited_user_ids).
    selectedGiftReceiverId.value = roomGift ? null : receiverId;
    selectedGiftReceiverName.value = roomGift
        ? 'Everyone in this room'
        : receiverName;

    if (Get.isDialogOpen == true) Get.back();
    if (Get.isBottomSheetOpen == true) Get.back();

    Future.delayed(const Duration(milliseconds: 140), () {
      Get.bottomSheet(
        const GiftsBottomSheet(),
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
      );
    });
  }

  void openLiveFiltersSheet() {
    if (isLiveStreamingSession) {
      if (!isHost.value) return;
    } else if (!isVideoRoom) {
      return;
    }
    Get.bottomSheet(
      const LiveFiltersSheet(),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.transparent,
    );
  }

  void openRoomBackgroundSheet() {
    if (!canManageAudioRoomMembers || !isAudioVideoRoom) {
      _showRoomToast(
        'Background',
        'Only the host or room admins can change the room background.',
        isWarning: true,
      );
      return;
    }
    if (Get.isBottomSheetOpen == true) Get.back();
    Future.delayed(const Duration(milliseconds: 120), () {
      Get.bottomSheet(
        const RoomBackgroundSheet(),
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
      );
    });
  }

  Future<void> loadRoomBackgroundCatalog() async {
    if (isLoadingRoomBackgrounds.value) return;
    isLoadingRoomBackgrounds.value = true;
    try {
      final response = await _roomRepo.getRoomBackgrounds(isShowLoader: false);
      if (_isApiSuccess(response)) {
        roomBackgroundCatalog.assignAll(
          RoomBackgroundTheme.listFromResponse(response?['data'] ?? response),
        );
      }
    } finally {
      isLoadingRoomBackgrounds.value = false;
    }
  }

  Future<void> applyRoomBackground(RoomBackgroundTheme theme) async {
    if (!canManageAudioRoomMembers || isChangingRoomBackground.value) return;
    final apiRoomId = audioRoomApiId;
    if (apiRoomId.isEmpty || theme.id.isEmpty) {
      _showRoomToast(
        'Background',
        'Room id is missing for this background change.',
        isError: true,
      );
      return;
    }

    isChangingRoomBackground.value = true;
    try {
      final response = await _roomRepo.changeRoomBackground(
        roomId: apiRoomId,
        backgroundId: theme.id,
        isShowLoader: false,
      );
      if (_isApiSuccess(response)) {
        final data = response?['data'];
        if (data is Map) {
          _applyRoomBackgroundFromMap(Map<String, dynamic>.from(data));
        } else {
          roomBackgroundUrl.value = theme.imageUrl;
          roomBackgroundId.value = theme.id;
        }
        if (Get.isBottomSheetOpen == true) Get.back();
        _showRoomToast('Background', 'Room background updated');
      } else {
        _showRoomApiError(
          'Background',
          response,
          'Unable to update room background.',
        );
      }
    } finally {
      isChangingRoomBackground.value = false;
    }
  }

  void _bindRoomBackgroundSocket() {
    final apiRoomId = audioRoomApiId;
    if (apiRoomId.isEmpty) return;

    _unbindRoomBackgroundSocket();
    _roomBackgroundSocketListener = (data) {
      final eventRoomId =
          (data['roomId'] ?? data['room_id'])?.toString().trim() ?? '';
      final localZegoId = roomId.value.trim();
      if (eventRoomId.isNotEmpty &&
          eventRoomId != apiRoomId &&
          eventRoomId != localZegoId) {
        return;
      }
      _applyRoomBackgroundFromMap(data);
    };

    _vipUserJoinedSocketListener = _buildVipUserJoinedListener(apiRoomId);
    _luckyRewardSocketListener = (event, data) {
      final name = (data['event'] ?? data['type'] ?? event)
          .toString()
          .toLowerCase();
      if (!name.contains('lucky_gift_reward')) return;
      _showLuckyRewardFromSocket(data);
    };

    unawaited(() async {
      await UserRealtimeSocketService.ensureConnected();
      if (!Get.isRegistered<UserRealtimeSocketService>()) return;
      final socket = Get.find<UserRealtimeSocketService>();
      final bgListener = _roomBackgroundSocketListener;
      final vipListener = _vipUserJoinedSocketListener;
      if (bgListener != null) {
        socket.addRoomBackgroundListener(bgListener);
      }
      if (vipListener != null) {
        socket.addVipUserJoinedListener(vipListener);
      }
      final luckyListener = _luckyRewardSocketListener;
      if (luckyListener != null) {
        socket.addLiveStreamEventListener(luckyListener);
      }
      await socket.joinRoomChannel(apiRoomId);
    }());
  }

  /// Live streams have no seat poll — VIP entrance comes from the socket only.
  void _bindVipEntranceSocketOnly() {
    final apiRoomId =
        _extractBackendRoomId(_roomData)?.trim() ?? audioRoomApiId;
    final liveStreamId = liveStreamingApiId.trim();
    final channelId = liveStreamId.isNotEmpty ? liveStreamId : apiRoomId;
    if (channelId.isEmpty) return;

    _unbindRoomBackgroundSocket();
    _vipUserJoinedSocketListener = _buildVipUserJoinedListener(channelId);
    _liveStreamingSocketListener = _handleLiveStreamingSocketEvent;

    unawaited(() async {
      await UserRealtimeSocketService.ensureConnected();
      if (!Get.isRegistered<UserRealtimeSocketService>()) return;
      final socket = Get.find<UserRealtimeSocketService>();
      final vipListener = _vipUserJoinedSocketListener;
      if (vipListener != null) {
        socket.addVipUserJoinedListener(vipListener);
      }
      final liveListener = _liveStreamingSocketListener;
      if (liveListener != null) {
        socket.addLiveStreamEventListener(liveListener);
      }
      await socket.joinLiveStreamChannel(channelId);
    }());
  }

  void Function(Map<String, dynamic>) _buildVipUserJoinedListener(
    String apiRoomId,
  ) {
    return (data) => _playEntryEffectFromPayload(data, apiRoomId);
  }

  void _playEntryEffectFromPayload(
    Map<String, dynamic> data,
    String apiRoomId,
  ) {
    final nested = data['data'] is Map
        ? Map<String, dynamic>.from(data['data'] as Map)
        : data;
    final viewer = nested['viewer'] is Map
        ? Map<String, dynamic>.from(nested['viewer'] as Map)
        : nested['user'] is Map
        ? Map<String, dynamic>.from(nested['user'] as Map)
        : nested;
    final eventRoomId =
        (data['roomId'] ??
                data['room_id'] ??
                nested['roomId'] ??
                nested['room_id'] ??
                viewer['roomId'] ??
                viewer['room_id'])
            ?.toString()
            .trim() ??
        '';
    if (eventRoomId.isNotEmpty &&
        !_eventMatchesThisRoom(eventRoomId, apiRoomId)) {
      return;
    }
    final userId =
        (viewer['user_id'] ??
                viewer['userId'] ??
                viewer['id'] ??
                data['user_id'] ??
                data['userId'] ??
                data['id'])
            ?.toString()
            .trim() ??
        '';
    final userName =
        (viewer['user_name'] ??
                viewer['userName'] ??
                viewer['name'] ??
                data['user_name'] ??
                data['userName'] ??
                data['name'])
            ?.toString()
            .trim() ??
        'VIP Member';
    final avatar =
        (viewer['avatar'] ??
                viewer['displayPicture'] ??
                viewer['display_picture'] ??
                data['avatar'] ??
                data['displayPicture'] ??
                data['display_picture'])
            ?.toString();
    final frameUrl =
        readEntryFrameUrl(viewer) ??
        readEntryFrameUrl(nested) ??
        readEntryFrameUrl(data);
    final soundUrl =
        readEntrySoundUrl(viewer) ??
        readEntrySoundUrl(nested) ??
        readEntrySoundUrl(data);
    final pattiStyle =
        (viewer['patti_style'] ??
                viewer['pattiStyle'] ??
                data['patti_style'] ??
                data['pattiStyle'])
            ?.toString()
            .trim() ??
        '';
    _playVipEntranceOnce(
      userId: userId.isNotEmpty
          ? userId
          : '$userName|${frameUrl ?? ''}|$pattiStyle',
      userName: userName,
      avatarUrl: avatar,
      vipFrameUrl: frameUrl,
      pattiStyle: pattiStyle,
      soundUrl: soundUrl,
    );
  }

  bool _seatHasEntranceEffect(AudioRoomSeatModel seat) {
    final frameUrl = seat.vipFrameUrl?.trim() ?? '';
    return frameUrl.isNotEmpty || seat.hasCustomPattiStyle;
  }

  /// First seats snapshot only seeds dedupe — skip people already in the room.
  /// The local user is left out so their equipped entry still plays on join.
  void _seedVipEntranceBaselineFromSeats(List<AudioRoomSeatModel> seats) {
    final myId = _currentUserId();
    for (final seat in seats) {
      final userId = seat.userId.trim();
      if (userId.isEmpty) continue;
      if (myId.isNotEmpty && _userIdsMatch(userId, myId)) continue;
      if (!_seatHasEntranceEffect(seat)) continue;
      _vipEntrancePlayedUserIds.add(userId);
    }
    _vipSeatEntranceBaselineReady = true;
  }

  bool _eventMatchesThisRoom(String eventRoomId, String apiRoomId) {
    final eventId = eventRoomId.trim();
    if (eventId.isEmpty) return true;
    final localIds = <String>{
      apiRoomId,
      roomId.value,
      audioRoomApiId,
      liveStreamingApiId,
      liveZegoRoomId,
      _extractBackendRoomId(_roomData) ?? '',
    };
    for (final id in localIds) {
      final local = id.trim();
      if (local.isEmpty) continue;
      if (local == eventId) return true;
      final sanitizedEvent = ZegoLiveIdUtils.sanitize(eventId);
      final sanitizedLocal = ZegoLiveIdUtils.sanitize(local);
      if (sanitizedEvent.isNotEmpty && sanitizedEvent == sanitizedLocal) {
        return true;
      }
    }
    return false;
  }

  bool _myEntryScheduled = false;
  bool _lookedUpMyEntry = false;
  String _cachedMyEntryUrl = '';
  String _cachedMyEntrySoundUrl = '';

  /// Called from the room view once it is on screen. onInit is too early:
  /// the dialog has no route yet, and marking the entrance played hides it.
  void scheduleMyEntryPlayback() {
    if (_myEntryScheduled || isClosed || _exitReported) return;
    _myEntryScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (isLiveStreamingSession && isHost.value) {
        Future<void>.delayed(const Duration(seconds: 3), () {
          unawaited(playHostEntryWhenLive());
        });
        return;
      }
      unawaited(_playMyEquippedEntryOnce());
    });
  }

  bool _hostLiveEntryPlayed = false;

  /// Host Go Live: the camera platform view covers a dialog shown at first
  /// frame. Play once publishing has started so the entrance sits on the live.
  Future<void> playHostEntryWhenLive() async {
    if (_hostLiveEntryPlayed || _exitReported || isClosed) return;
    if (!isLiveStreamingSession || !isHost.value) return;
    if (!Get.isRegistered<UserSessionController>()) return;
    final session = Get.find<UserSessionController>();
    final url = await _resolveMyEntryUrl(session);
    final myId = session.userId.trim();
    if (_exitReported || isClosed || url.isEmpty || myId.isEmpty) return;
    _vipEntrancePlayedUserIds.remove(myId);
    final patti = session.pattiStyle.trim().toLowerCase();
    final shown = _playVipEntranceOnce(
      userId: myId,
      userName: session.displayName,
      avatarUrl: session.displayPictureUrl,
      vipFrameUrl: url,
      pattiStyle: patti.isEmpty || patti == 'classic' ? null : patti,
      soundUrl: _cachedMyEntrySoundUrl,
    );
    if (shown) _hostLiveEntryPlayed = true;
  }

  /// Play this account's equipped entry when they enter. The join socket often
  /// fires before this screen is listening, so the buyer would otherwise see nothing.
  Future<void> _playMyEquippedEntryOnce() async {
    // Live hosts play after the camera is publishing, not on the first frame.
    if (isLiveStreamingSession && isHost.value) return;
    if (!Get.isRegistered<UserSessionController>()) return;
    final session = Get.find<UserSessionController>();
    for (var attempt = 0; attempt < 6; attempt++) {
      if (_exitReported || isClosed) return;
      await Future<void>.delayed(
        Duration(milliseconds: attempt == 0 ? 700 : 500),
      );
      if (_exitReported || isClosed) return;
      final url = await _resolveMyEntryUrl(session);
      final myId = session.userId.trim();
      if (url.isEmpty || myId.isEmpty) continue;
      if (_vipEntrancePlayedUserIds.contains(myId)) return;
      final patti = session.pattiStyle.trim().toLowerCase();
      final shown = _playVipEntranceOnce(
        userId: myId,
        userName: session.displayName,
        avatarUrl: session.displayPictureUrl,
        vipFrameUrl: url,
        pattiStyle: patti.isEmpty || patti == 'classic' ? null : patti,
        soundUrl: _cachedMyEntrySoundUrl,
      );
      if (shown) return;
    }
  }

  Future<String> _resolveMyEntryUrl(UserSessionController session) async {
    if (_cachedMyEntryUrl.isNotEmpty) return _cachedMyEntryUrl;
    var url = session.entryFrameUrl.trim();
    var sound = session.entrySoundUrl.trim();
    // A cached animation URL must not skip the sound. Profile can have the
    // SVGA while the mp3 only arrives on refresh or the entry backpack.
    if ((url.isEmpty || sound.isEmpty) && !_lookedUpMyEntry) {
      _lookedUpMyEntry = true;
      await session.refreshProfileFromApi();
      if (_exitReported || isClosed) return '';
      if (url.isEmpty) url = session.entryFrameUrl.trim();
      if (sound.isEmpty) sound = session.entrySoundUrl.trim();
      if (url.isEmpty || sound.isEmpty) {
        final fromBackpack = await _entryFromBackpack();
        if (url.isEmpty) url = fromBackpack.$1;
        if (sound.isEmpty) sound = fromBackpack.$2;
      }
    }
    if (url.isNotEmpty) {
      _cachedMyEntryUrl = url;
      _cachedMyEntrySoundUrl = sound;
    }
    return url;
  }

  Future<(String, String)> _entryFromBackpack() async {
    final response = await FrameRepo().getMyBackpack(
      type: FrameCatalogType.entry,
      isShowLoader: false,
    );
    final data = response?['data'];
    final rows = data is List
        ? data
        : (data is Map && data['items'] is List)
        ? data['items'] as List
        : const [];
    var fallbackUrl = '';
    var fallbackSound = '';
    for (final raw in rows.whereType<Map>()) {
      final map = Map<String, dynamic>.from(raw);
      final details = map['frameDetails'] ?? map['frame_details'];
      final detailMap = details is Map
          ? Map<String, dynamic>.from(details)
          : null;
      if (!frameCatalogIsEntry(map, details: detailMap)) continue;
      final url = readEntryFrameUrl(map) ?? readEntryFrameUrl(detailMap);
      if (url == null || url.isEmpty) continue;
      final sound =
          readEntrySoundUrl(map) ?? readEntrySoundUrl(detailMap) ?? '';
      if (map['isEquipped'] == true) return (url, sound);
      fallbackUrl = url;
      fallbackSound = sound;
    }
    return (fallbackUrl, fallbackSound);
  }

  /// After baseline, play entrance for VIPs / patti users who newly appear.
  void _maybePlayVipEntrancesFromSeats(List<AudioRoomSeatModel> seats) {
    if (!_vipSeatEntranceBaselineReady) {
      _seedVipEntranceBaselineFromSeats(seats);
      return;
    }

    final presentIds = seats
        .map((s) => s.userId.trim())
        .where((id) => id.isNotEmpty)
        .toSet();
    // Allow a re-join to animate again after the VIP leaves the seat grid.
    _vipEntrancePlayedUserIds.removeWhere((id) => !presentIds.contains(id));

    for (final seat in seats) {
      final userId = seat.userId.trim();
      if (userId.isEmpty || !_seatHasEntranceEffect(seat)) continue;
      _playVipEntranceOnce(
        userId: userId,
        userName: seat.name,
        avatarUrl: seat.avatarUrl,
        vipFrameUrl: seat.vipFrameUrl,
        pattiStyle: seat.pattiStyle,
        soundUrl: seat.entrySoundUrl,
      );
    }
  }

  bool _playVipEntranceOnce({
    required String userId,
    required String userName,
    String? avatarUrl,
    String? vipFrameUrl,
    String? pattiStyle,
    String? soundUrl,
  }) {
    final id = userId.trim();
    final frame =
        ApiImageUtils.normalize(vipFrameUrl?.trim())?.trim() ??
        vipFrameUrl?.trim() ??
        '';
    final patti = pattiStyle?.trim() ?? '';
    if (id.isEmpty) return false;
    // Socket / seats may send VIP frame only, patti only, or both.
    if (frame.isEmpty && patti.isEmpty) return false;
    if (_vipEntrancePlayedUserIds.contains(id)) return false;

    final shown = VipEntranceOverlay.show(
      userName: userName,
      avatarUrl: avatarUrl,
      vipFrameUrl: frame.isEmpty ? null : frame,
      pattiStyle: patti.isEmpty ? null : patti,
      soundUrl: frame.isEmpty ? null : soundUrl,
    );
    if (shown) _vipEntrancePlayedUserIds.add(id);
    return shown;
  }

  void _unbindRoomBackgroundSocket() {
    final bgListener = _roomBackgroundSocketListener;
    final vipListener = _vipUserJoinedSocketListener;
    final liveListener = _liveStreamingSocketListener;
    final luckyListener = _luckyRewardSocketListener;
    _roomBackgroundSocketListener = null;
    _vipUserJoinedSocketListener = null;
    _liveStreamingSocketListener = null;
    _luckyRewardSocketListener = null;
    if (!Get.isRegistered<UserRealtimeSocketService>()) return;
    final socket = Get.find<UserRealtimeSocketService>();
    if (bgListener != null) {
      socket.removeRoomBackgroundListener(bgListener);
    }
    if (vipListener != null) {
      socket.removeVipUserJoinedListener(vipListener);
    }
    if (luckyListener != null) {
      socket.removeLiveStreamEventListener(luckyListener);
    }
    if (liveListener != null) {
      socket.removeLiveStreamEventListener(liveListener);
      unawaited(socket.leaveLiveStreamChannel());
    } else {
      unawaited(socket.leaveRoomChannel());
    }
  }

  void _handleLiveStreamingSocketEvent(
    String event,
    Map<String, dynamic> data,
  ) {
    if (!_matchesCurrentLiveStreamEvent(data)) return;

    final normalizedEvent = (data['event'] ?? data['type'] ?? event)
        .toString()
        .toLowerCase();
    if (normalizedEvent.contains('viewer_joined')) {
      _upsertLiveViewerFromSocket(data);
      _updateLiveViewerCountFromSocket(data);
      final channel = liveStreamingApiId.trim().isNotEmpty
          ? liveStreamingApiId.trim()
          : audioRoomApiId;
      _playEntryEffectFromPayload(data, channel);
      return;
    }
    if (normalizedEvent.contains('viewer_left')) {
      _removeLiveViewerFromSocket(data);
      _updateLiveViewerCountFromSocket(data);
      return;
    }
    if (normalizedEvent.contains('ended')) {
      if (!isHost.value) {
        unawaited(_closeLiveStreamLocally());
      }
      return;
    }
    if (normalizedEvent.contains('lucky_gift_reward')) {
      _showLuckyRewardFromSocket(data);
      return;
    }
    if (normalizedEvent.contains('gift_sent')) {
      // Lucky clips already play from the room chat line. A gift_sent for
      // the same send would play the animation a second time.
      if (luckySocketPayloadIsLuckyGift(data)) return;
      _celebrateLiveGiftFromSocket(data);
    }
  }

  /// Winner banner for everyone else in this live or audio/video room.
  ///
  /// The sender already saw the celebration from the send response, so their
  /// own socket event is ignored.
  void _showLuckyRewardFromSocket(Map<String, dynamic> data) {
    if (isClosed || !_matchesCurrentLiveStreamEvent(data)) return;
    final notice = LuckyGiftRewardNotice.tryParse(data);
    if (notice == null) return;
    if (notice.roomId.isNotEmpty && !_eventMatchesThisRoom(notice.roomId, '')) {
      return;
    }
    final key = notice.id.isNotEmpty
        ? notice.id
        : '${notice.winnerId}|${notice.giftName}|${notice.total}|${notice.combo}';
    if (!_seenLuckyRewardIds.add(key)) return;
    if (_isMyFreshLuckyWin(notice)) return;

    chatMessages.add({
      'sender': notice.winnerName.isEmpty ? 'Lucky' : notice.winnerName,
      'message': notice.chatLine,
      'translation': '',
      'isTranslated': false,
      'isSystem': true,
    });
    final context = Get.overlayContext ?? Get.context;
    if (context == null || !context.mounted) return;
    LuckyDemoCelebration.show(
      context,
      reward: true,
      total: notice.total,
      bonus: notice.bonus,
      combo: notice.combo,
      winnerName: notice.winnerName.isEmpty ? 'Someone' : notice.winnerName,
    );
  }

  bool _isMyFreshLuckyWin(LuckyGiftRewardNotice notice) {
    if (notice.winnerId.isNotEmpty &&
        _userIdsMatch(notice.winnerId, _currentUserId())) {
      return true;
    }
    final at = _lastLocalLuckyWinAt;
    if (at == null ||
        DateTime.now().difference(at) > const Duration(seconds: 4)) {
      return false;
    }
    if (_lastLocalLuckyWinKey != '${notice.giftName}|${notice.total}') {
      return false;
    }
    if (notice.winnerId.isEmpty && notice.winnerName.trim().isEmpty) {
      return true;
    }
    final myName = Get.isRegistered<UserSessionController>()
        ? Get.find<UserSessionController>().displayName.trim().toLowerCase()
        : '';
    return myName.isNotEmpty &&
        notice.winnerName.trim().toLowerCase() == myName;
  }

  void _handleEmojiSocketEvent(String event, Map<String, dynamic> data) {
    Map<String, dynamic>? asMap(dynamic value) {
      if (value is Map) return Map<String, dynamic>.from(value);
      return null;
    }

    final payload = asMap(data['data']) ?? data;
    final eventRoom =
        readRoomField(payload, const [
          'roomId',
          'room_id',
          'liveStreamingId',
          'live_streaming_id',
        ]) ??
        readRoomField(data, const ['roomId', 'room_id']);
    final currentRoom = audioRoomApiId.isNotEmpty
        ? audioRoomApiId
        : roomId.value.trim();
    if (eventRoom != null &&
        eventRoom.trim().isNotEmpty &&
        currentRoom.isNotEmpty &&
        eventRoom.trim() != currentRoom &&
        ZegoLiveIdUtils.sanitize(eventRoom) !=
            ZegoLiveIdUtils.sanitize(currentRoom)) {
      return;
    }

    final myId = _currentUserId();
    final sender =
        readRoomField(payload, const ['senderId', 'sender_id']) ??
        readRoomField(asMap(payload['sender']) ?? const {}, const [
          'id',
          '_id',
          'userId',
          'user_id',
        ]);
    if (sender == null || sender.trim().isEmpty) return;
    if (_userIdsMatch(sender, myId)) return;

    final eventKey =
        readRoomField(payload, const ['clientReqId', 'client_req_id', 'id']) ??
        '$event:${payload.hashCode}';
    if (!_playedEmojiEventKeys.add(eventKey)) return;

    final payloadEmoji = _emojiFromResponse({'data': payload});
    final catalogEmoji = _emojiById(
      readRoomField(payload, const ['emojiId', 'emoji_id']) ??
          payloadEmoji?['id'] ??
          '',
    );
    final emoji = catalogEmoji != null
        ? _mergeEmojiForPlayback(catalogEmoji, payloadEmoji)
        : payloadEmoji;
    if (emoji == null) return;
    _showSeatEmojiReaction(senderId: sender, emoji: emoji);
  }

  bool _matchesCurrentLiveStreamEvent(Map<String, dynamic> data) {
    final eventId =
        readRoomField(data, const [
          'liveStreamingId',
          'live_streaming_id',
          'liveId',
          'live_id',
          'roomId',
          'room_id',
          'channel_id',
          'channelId',
          'zegoLiveId',
          'zego_live_id',
        ]) ??
        readRoomField(
          (data['data'] is Map)
              ? Map<String, dynamic>.from(data['data'] as Map)
              : const <String, dynamic>{},
          const [
            'liveStreamingId',
            'live_streaming_id',
            'liveId',
            'live_id',
            'roomId',
            'room_id',
            'channel_id',
            'channelId',
            'zegoLiveId',
            'zego_live_id',
          ],
        );
    // During a PK this phone also hears the other host's room, so a message that
    // names no room may be theirs: their "ended" must not close this one.
    if (eventId == null || eventId.isEmpty) {
      return !PkLiveRoomBridge.isActive.value;
    }
    return _eventMatchesThisRoom(eventId, '');
  }

  void _updateLiveViewerCountFromSocket(Map<String, dynamic> data) {
    final raw =
        data['viewerCount'] ??
        data['viewer_count'] ??
        data['count'] ??
        data['onlineCount'] ??
        data['online_count'];
    final count = raw is num
        ? raw.toInt()
        : int.tryParse(raw?.toString() ?? '');
    if (count != null && count >= 0) {
      viewerCount.value = count;
    }
  }

  void _upsertLiveViewerFromSocket(Map<String, dynamic> data) {
    final viewer = _liveViewerFromSocket(data);
    if (viewer == null) return;
    final id = viewer['id']?.toString().trim() ?? '';
    if (id.isEmpty) return;
    final next = liveViewers.toList();
    final index = next.indexWhere(
      (item) => _userIdsMatch(item['id']?.toString() ?? '', id),
    );
    if (index >= 0) {
      final known = next[index];
      // Join events often leave the photo or name out; keep what we have.
      next[index] = {
        ...known,
        for (final MapEntry(:key, :value) in viewer.entries)
          if (value != null && !(key == 'name' && value == 'Viewer'))
            key: value,
        'id': known['id'],
        'isHost': known['isHost'] == true,
      };
    } else {
      next.add(viewer);
    }
    liveViewers.assignAll(next);
    viewerCount.value = next.length;
  }

  void _removeLiveViewerFromSocket(Map<String, dynamic> data) {
    final viewer = _liveViewerFromSocket(data);
    final id =
        viewer?['id']?.toString().trim() ??
        readRoomField(data, const [
          'userId',
          'user_id',
          'viewerId',
          'viewer_id',
        ]);
    if (id == null || id.isEmpty) return;
    liveViewers.removeWhere(
      (item) => _userIdsMatch(item['id']?.toString() ?? '', id),
    );
    viewerCount.value = liveViewers.length;
  }

  Map<String, dynamic>? _liveViewerFromSocket(Map<String, dynamic> data) {
    Map<String, dynamic>? asMap(dynamic value) {
      if (value is Map) return Map<String, dynamic>.from(value);
      return null;
    }

    final viewer =
        asMap(data['viewer']) ??
        asMap(data['user']) ??
        asMap(data['data']) ??
        data;
    final id = readRoomField(viewer, const [
      'id',
      'userId',
      'user_id',
      'viewerId',
      'viewer_id',
    ]);
    if (id == null || id.isEmpty) return null;
    final frame = readAvatarFrameUrl(viewer);
    return <String, dynamic>{
      'id': id,
      'targetId': id,
      'name':
          readRoomField(viewer, const ['name', 'userName', 'user_name']) ??
          'Viewer',
      'avatarUrl': ApiImageUtils.normalize(
        readRoomField(viewer, const [
          'avatar',
          'avatarUrl',
          'avatar_url',
          'displayPicture',
          'display_picture',
        ]),
      ),
      if (frame != null && frame.isNotEmpty) 'avatarFrameUrl': frame,
      'role': readUserRole(viewer),
      'isHost': false,
      'isCurrentUser': _userIdsMatch(id, _currentUserId()),
    };
  }

  Map<String, Map<String, dynamic>> _viewersById() {
    return {
      for (final item in liveViewers)
        if ((item['id']?.toString() ?? '').isNotEmpty)
          ZegoLiveIdUtils.sanitizeUserId(item['id'].toString()): item,
    };
  }

  Worker? _viewerPhotoWorker;

  /// Zego's viewer list has no photos, so they come from the public profile.
  Future<void> _fillViewerPhotos() async {
    bool needsPhoto(Map<String, dynamic> row) =>
        row['isHost'] != true &&
        (row['avatarUrl']?.toString().trim() ?? '').isEmpty;
    String idOf(Map<String, dynamic> row) =>
        (row['targetId'] ?? row['id'] ?? '').toString();

    final photos = UserPhotoLookup.instance;
    final missing = [
      for (final row in liveViewers)
        if (needsPhoto(row) && photos.cached(idOf(row)) == null) idOf(row),
    ];
    if (missing.isEmpty) return;
    final found = await photos.load(missing.take(40));
    if (!found || isClosed) return;
    var changed = false;
    final rows = liveViewers.map((row) {
      final photo = needsPhoto(row) ? photos.cached(idOf(row)) : null;
      if (photo == null) return row;
      final unnamed = row['name'] == 'Viewer' && photo.name.isNotEmpty;
      if (photo.avatarUrl.isEmpty && !unnamed) return row;
      changed = true;
      return {
        ...row,
        if (photo.avatarUrl.isNotEmpty) 'avatarUrl': photo.avatarUrl,
        if (photo.frameUrl.isNotEmpty && row['avatarFrameUrl'] == null)
          'avatarFrameUrl': photo.frameUrl,
        if (unnamed) 'name': photo.name,
      };
    }).toList();
    if (changed) liveViewers.assignAll(rows);
  }

  /// Keeps a viewer's photo and avatar frame when Zego replaces the row.
  Map<String, dynamic> _viewerRow({
    required String id,
    required String targetId,
    required String name,
    required bool isHostUser,
    required bool isCurrentUser,
    String? avatarUrl,
    Map<String, dynamic>? previous,
  }) {
    final session = Get.isRegistered<UserSessionController>()
        ? Get.find<UserSessionController>()
        : null;
    final sessionPhoto = session?.displayPictureUrl?.trim() ?? '';
    final photo = (avatarUrl?.trim().isNotEmpty == true)
        ? avatarUrl!.trim()
        : (isCurrentUser && sessionPhoto.isNotEmpty)
        ? sessionPhoto
        : (previous?['avatarUrl']?.toString() ??
              UserPhotoLookup.instance.cached(targetId)?.avatarUrl);
    final hostFrame = hostAvatarFrameUrl.value?.trim() ?? '';
    final mine = session?.profileFrameUrl.trim() ?? '';
    final frame = isHostUser && hostFrame.isNotEmpty
        ? hostFrame
        : isCurrentUser && mine.isNotEmpty
        ? mine
        : previous?['avatarFrameUrl']?.toString();
    final role = isCurrentUser && session != null
        ? session.effectiveRole
        : () {
            final previousRole = readUserRole(previous);
            if (previousRole != 'user') return previousRole;
            return isHostUser ? 'host' : 'user';
          }();
    return <String, dynamic>{
      'id': id,
      'targetId': targetId,
      'name': name == 'Viewer'
          ? (previous?['name']?.toString() ?? name)
          : name,
      if (photo != null && photo.trim().isNotEmpty) 'avatarUrl': photo.trim(),
      if (frame != null && frame.trim().isNotEmpty)
        'avatarFrameUrl': frame.trim(),
      'isHost': isHostUser,
      'isCurrentUser': isCurrentUser,
      'role': role,
    };
  }

  void _celebrateLiveGiftFromSocket(Map<String, dynamic> data) {
    // During host-vs-host PK, PK_GIFT_RECEIVED owns the animation so we don't
    // double-play when live_stream.gift_sent also arrives for the same gift.
    if (isInRoomPkActive) return;

    Map<String, dynamic>? asMap(dynamic value) {
      if (value is Map) return Map<String, dynamic>.from(value);
      return null;
    }

    final senderId =
        readRoomField(data, const ['senderId', 'sender_id', 'fromUserId']) ??
        readRoomField(asMap(data['sender']) ?? const {}, const [
          'id',
          'userId',
        ]);
    if (senderId != null && _userIdsMatch(senderId, _currentUserId())) {
      return;
    }

    final gift = asMap(data['gift']) ?? asMap(data['data']?['gift']);
    final giftName =
        readRoomField(gift ?? const {}, const ['name', 'title']) ??
        readRoomField(data, const ['giftName', 'gift_name']) ??
        'Gift';
    final giftId =
        readRoomField(gift ?? const {}, const ['id', 'giftId', 'gift_id']) ??
        readRoomField(data, const ['giftId', 'gift_id']);
    final catalogMedia = GiftMediaUtils.catalogMediaById(
      giftId,
      giftCatalog.toList(),
    );
    final socketAnimationUrl =
        ApiImageUtils.normalize(
          readRoomField(gift ?? const {}, const [
                'animationUrl',
                'animation_url',
                'svgaUrl',
              ]) ??
              readRoomField(data, const [
                'animationUrl',
                'animation_url',
                'svgaUrl',
              ]),
        ) ??
        '';
    final socketSoundUrl =
        ApiImageUtils.normalize(
          readRoomField(gift ?? const {}, const [
                'soundUrl',
                'sound_url',
                'audioUrl',
                'audio_url',
              ]) ??
              readRoomField(data, const [
                'soundUrl',
                'sound_url',
                'audioUrl',
                'audio_url',
              ]),
        ) ??
        '';
    final animationUrl = catalogMedia.$1.isNotEmpty
        ? catalogMedia.$1
        : socketAnimationUrl;
    final soundUrl = catalogMedia.$2.isNotEmpty
        ? catalogMedia.$2
        : socketSoundUrl;
    GiftMediaUtils.showCelebration(
      giftName: giftName,
      animationUrl: animationUrl,
      soundUrl: soundUrl,
      enqueueIfBusy: true,
    );
  }

  void _applyRoomBackgroundFromMap(Map<String, dynamic> data) {
    final url = ApiImageUtils.normalize(
      readRoomField(data, [
        'backgroundImage',
        'background_image',
        'backgroundUrl',
        'background_url',
        'image',
      ]),
    );
    final id = readRoomField(data, ['backgroundId', 'background_id']);
    if (url != null && url.isNotEmpty) {
      roomBackgroundUrl.value = url;
    }
    if (id != null && id.isNotEmpty) {
      roomBackgroundId.value = id;
    }
  }

  void _hydrateBackgroundFromSeatsPayload(dynamic data) {
    if (data is! Map) return;
    final map = Map<String, dynamic>.from(data);
    final nested = map['room'];
    if (nested is Map) {
      _applyRoomBackgroundFromMap(Map<String, dynamic>.from(nested));
    }
    _applyRoomBackgroundFromMap(map);
  }

  Future<void> setLiveBeautyEnabled(bool value) async {
    liveBeautyEnabled.value = value;
    await _applyLiveBeauty();
  }

  Future<void> updateLiveFilter({
    int? smooth,
    int? skinTone,
    int? blush,
    int? sharpen,
  }) async {
    if (smooth != null) liveSmooth.value = smooth;
    if (skinTone != null) liveSkinTone.value = skinTone;
    if (blush != null) liveBlush.value = blush;
    if (sharpen != null) liveSharpen.value = sharpen;
    if (!liveBeautyEnabled.value) {
      liveBeautyEnabled.value = true;
    }
    await _applyLiveBeauty();
  }

  Future<void> resetLiveFilters() async {
    liveBeautyEnabled.value = false;
    liveSmooth.value = 50;
    liveSkinTone.value = 40;
    liveBlush.value = 22;
    liveSharpen.value = 20;
    if (isLiveStreamingSession) {
      try {
        await ZegoExpressEngine.instance.enableEffectsBeauty(false);
      } catch (_) {}
      return;
    }
    try {
      await ZegoUIKit().resetBeautyEffect();
      await ZegoUIKit().enableBeauty(false);
    } catch (_) {}
  }

  /// Call from the Go Live host path before [startPreview].
  /// Starts the free effects env, then turns on smooth, skin tone, blush, and sharpen.
  Future<void> applyExpressBeautyAfterEngineReady() async {
    if (!isLiveStreamingSession || !isHost.value) return;
    try {
      await ZegoExpressEngine.instance.startEffectsEnv();
    } catch (_) {
      _showRoomToast(
        'Filters',
        'Beauty environment did not start on this device.',
        isWarning: true,
      );
      return;
    }
    if (!_liveBeautyPrimed) {
      _liveBeautyPrimed = true;
      liveBeautyEnabled.value = true;
    }
    await _applyLiveBeauty();
  }

  /// Re-apply after the camera is publishing. Does not restart the effects env.
  Future<void> reapplyLiveBeauty() async {
    if (!isLiveStreamingSession || !isHost.value) return;
    if (!liveBeautyEnabled.value) return;
    await _applyLiveBeauty();
  }

  Future<void> _applyLiveBeauty() async {
    if (isLiveStreamingSession) {
      try {
        await ZegoExpressEngine.instance.enableEffectsBeauty(
          liveBeautyEnabled.value,
        );
        if (!liveBeautyEnabled.value) return;
        await ZegoExpressEngine.instance.setEffectsBeautyParam(
          ZegoEffectsBeautyParam(
            liveSkinTone.value.clamp(0, 100),
            liveBlush.value.clamp(0, 100),
            liveSmooth.value.clamp(0, 100),
            liveSharpen.value.clamp(0, 100),
          ),
        );
      } catch (_) {
        _showRoomToast(
          'Filters',
          'Unable to apply filters on this device right now.',
          isWarning: true,
        );
      }
      return;
    }
    await _applyUikitBeauty();
  }

  /// Video party rooms: start the free effects env, then open the camera.
  /// Preview-first makes smooth / skin / blush / sharpen do nothing.
  Future<void> _openVideoRoomCameraWithBeauty() async {
    if (!isVideoRoom || isLiveStreamingSession || isClosed || _exitReported) {
      return;
    }
    if (!_liveBeautyPrimed) {
      _liveBeautyPrimed = true;
      liveBeautyEnabled.value = true;
    }
    await _applyUikitBeauty();
    if (isClosed || _exitReported) return;
    if (_videoRoomCameraOpened) {
      if (isCameraOff.value) return;
      try {
        ZegoUIKit().turnCameraOn(true);
      } catch (_) {}
      return;
    }
    _videoRoomCameraOpened = true;
    try {
      ZegoUIKit().turnCameraOn(true);
      isCameraOff.value = false;
    } catch (_) {}
    if (_videoRoomEffectsReady) await _applyUikitBeauty();
  }

  /// Local camera for a video party room. Beauty is armed before the first on.
  Future<void> setPartyCamera(bool on) async {
    if (!isVideoRoom || isLiveStreamingSession) return;
    if (on) {
      try {
        await _applyUikitBeauty();
      } catch (_) {}
    }
    try {
      ZegoUIKit().turnCameraOn(on);
      isCameraOff.value = !on;
      if (on) _videoRoomCameraOpened = true;
    } catch (_) {}
    if (on && _videoRoomEffectsReady) {
      try {
        await _applyUikitBeauty();
      } catch (_) {}
    }
  }

  Future<void> _applyUikitBeauty() async {
    try {
      if (!_videoRoomEffectsReady) {
        await ZegoUIKit().startEffectsEnv();
        _videoRoomEffectsReady = true;
      }
      await ZegoUIKit().enableBeauty(liveBeautyEnabled.value);
      if (!liveBeautyEnabled.value) return;
      ZegoUIKit().setBeautifyValue(
        liveSkinTone.value.clamp(0, 100),
        BeautyEffectType.whiten,
      );
      ZegoUIKit().setBeautifyValue(
        liveBlush.value.clamp(0, 100),
        BeautyEffectType.rosy,
      );
      ZegoUIKit().setBeautifyValue(
        liveSmooth.value.clamp(0, 100),
        BeautyEffectType.smooth,
      );
      ZegoUIKit().setBeautifyValue(
        liveSharpen.value.clamp(0, 100),
        BeautyEffectType.sharpen,
      );
    } catch (_) {
      _showRoomToast(
        'Filters',
        'Unable to apply filters on this device right now.',
        isWarning: true,
      );
    }
  }

  /// Opens 1:1 chat with an audio-room seat member from the member sheet.
  Future<void> openChatWithSeatMember(
    BuildContext context, {
    required AudioRoomSeatModel seat,
  }) async {
    await openChatWithViewer(context, {
      'targetId': seat.userId,
      'name': seat.name,
      'avatarUrl': seat.avatarUrl,
    });
  }

  /// Opens 1:1 chat with a viewer/host from the live room list.
  Future<void> openChatWithViewer(
    BuildContext context,
    Map<String, dynamic> viewer,
  ) async {
    if (viewer['isCurrentUser'] == true) return;

    final targetId =
        viewer['targetId']?.toString().trim() ??
        viewer['id']?.toString().trim() ??
        '';
    if (targetId.isEmpty) {
      _showToast(context, 'User profile is not available', isError: true);
      return;
    }

    if (_isViewerCurrentUser(targetId)) return;

    if (Get.isBottomSheetOpen == true) {
      Get.back();
    }

    final launchContext = Get.context ?? context;
    await ChatNavigationHelper.openDirectChat(
      launchContext,
      targetId: targetId,
      name: viewer['name']?.toString() ?? 'User',
      imageUrl: viewer['avatarUrl']?.toString(),
    );
  }

  void _showToast(
    BuildContext context,
    String message, {
    bool isError = false,
  }) {
    if (!context.mounted) return;
    if (isError) {
      AppToast.showError(context, message);
    } else {
      AppToast.showSuccess(context, message);
    }
  }

  void _showRoomToast(
    String title,
    String message, {
    bool isError = false,
    bool isWarning = false,
  }) {
    final context = Get.context ?? Get.key.currentContext;
    if (context != null && context.mounted) {
      if (isError) {
        AppToast.showError(context, message, title: title);
      } else if (isWarning) {
        AppToast.showWarning(context, message, title: title);
      } else {
        AppToast.showSuccess(context, message, title: title);
      }
      return;
    }

    // Fallback for rare controller-only paths where no BuildContext is mounted.
    Get.rawSnackbar(
      titleText: Text(
        title,
        style: TextStyles.kSemiBoldPoppins(
          fontSize: TextStyles.k14FontSize,
          colors: kColorWhite,
        ),
      ),
      messageText: Text(
        message,
        style: TextStyles.kRegularPoppins(
          fontSize: TextStyles.k12FontSize,
          colors: kColorWhite.withValues(alpha: 0.82),
        ),
      ),
      snackPosition: SnackPosition.TOP,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      borderRadius: 20,
      backgroundColor: const Color(0xFF15101F).withValues(alpha: 0.94),
      duration: const Duration(seconds: 4),
    );
  }

  bool _isViewerCurrentUser(String targetId) {
    if (!Get.isRegistered<UserSessionController>()) return false;
    final myId = Get.find<UserSessionController>().userId.trim();
    if (myId.isEmpty) return false;
    return myId == targetId ||
        ZegoLiveIdUtils.sanitizeUserId(myId) ==
            ZegoLiveIdUtils.sanitizeUserId(targetId);
  }

  String get audioRoomApiId {
    final fromPayload = _extractBackendRoomId(_roomData)?.trim() ?? '';
    if (fromPayload.isNotEmpty) return fromPayload;
    // Prefer dashed UUID over sanitized Zego channel id when both exist.
    final raw = readRoomField(_roomData, const [
      'backendRoomId',
      'backend_room_id',
      'roomUuid',
      'room_uuid',
    ])?.trim();
    if (raw != null && raw.isNotEmpty && !_isZegoLiveChannelId(raw)) {
      return raw;
    }
    // Live Express uses `ls_…` as roomId.value — never send that to REST gifts.
    if (isLiveStreamingSession) return '';
    return roomId.value.trim();
  }

  /// Id for `POST /api/economy/send-gift`.
  ///
  /// Live streams: backend UUID when present, else `liveStreamingId` (may be
  /// `ls_…` — economy docs allow `roomId = liveStreamingId`).
  /// Audio/video rooms: backend UUID via [audioRoomApiId].
  String get economyGiftRoomId {
    if (!isLiveStreamingSession) {
      final apiId = audioRoomApiId.trim();
      if (apiId.isNotEmpty) return apiId;
      return _extractBackendRoomId(_roomData)?.trim() ?? '';
    }

    final resolved = ZegoLiveIdUtils.resolveEconomyGiftRoomId(
      _roomData,
      isLiveStreaming: true,
      liveStreamingId: liveStreamingApiId,
    ).trim();
    if (resolved.isEmpty) return '';

    if (!ZegoLiveIdUtils.isZegoLiveChannelId(resolved)) {
      _roomData['backendRoomId'] = resolved;
      _roomData['room_id'] = _roomData['room_id'] ?? resolved;
      _roomData['roomId'] = _roomData['roomId'] ?? resolved;
    }
    return resolved;
  }

  /// Alternate live gift room id when the first send fails (UUID ↔ ls_…).
  String get economyGiftRoomIdAlternate {
    if (!isLiveStreamingSession) return '';
    final primary = economyGiftRoomId;
    final uuid = _extractBackendRoomId(_roomData)?.trim() ?? '';
    final liveId = liveStreamingApiId.trim();
    if (primary == uuid && liveId.isNotEmpty && liveId != primary) {
      return liveId;
    }
    if (primary == liveId && uuid.isNotEmpty && uuid != primary) {
      return uuid;
    }
    if (uuid.isNotEmpty && primary != uuid) return uuid;
    if (liveId.isNotEmpty && primary != liveId) return liveId;
    return '';
  }

  void _startSeatRefreshPolling() {
    _seatRefreshTimer?.cancel();
    unawaited(loadAudioRoomSeats());
    _seatRefreshTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (_exitReported || !isAudioVideoRoom) {
        _stopSeatRefreshPolling();
        return;
      }
      unawaited(loadAudioRoomSeats());
    });
  }

  void _stopSeatRefreshPolling() {
    _seatRefreshTimer?.cancel();
    _seatRefreshTimer = null;
  }

  Future<void> loadAudioRoomSeats({bool showErrors = false}) async {
    if (!isAudioVideoRoom || _exitReported) return;
    if (isLoadingAudioSeats.value) return;
    final apiRoomId = audioRoomApiId;
    if (apiRoomId.isEmpty) {
      _setAudioRoomSeats(_buildFallbackAudioSeats());
      return;
    }

    isLoadingAudioSeats.value = true;
    try {
      final response = await _roomRepo.getRoomSeats(
        roomId: apiRoomId,
        isShowLoader: false,
      );
      if (_isApiSuccess(response)) {
        if (_roomEndedOnServer(response?['data'])) {
          await forceClosedByPortal(reason: 'This room has ended.');
          return;
        }
        final seats = _parseAudioSeats(response?['data']);
        _setAudioRoomSeats(
          seats.isNotEmpty ? seats : _buildFallbackAudioSeats(),
        );
        _applySeatsMeta(response?['data']);
        _hydrateBackgroundFromSeatsPayload(response?['data']);
        _maybePlayVipEntrancesFromSeats(
          seats.isNotEmpty ? seats : audioRoomSeats.toList(),
        );
        await _syncRoomMembershipFromSeatsResponse(
          response?['data'],
          seats.isNotEmpty ? seats : audioRoomSeats.toList(),
        );
        _tryAutoSeatForInvitedUser();
        return;
      }

      if (_shouldTreatSeatsResponseAsRemoved(response)) {
        await _forceLeaveRoomBecauseRemoved(
          message: response?['message']?.toString(),
        );
        return;
      }

      if (audioRoomSeats.isEmpty) {
        _setAudioRoomSeats(_buildFallbackAudioSeats());
      }
      if (showErrors) {
        _showRoomApiError('Seats', response, 'Unable to fetch room seats.');
      }
    } finally {
      isLoadingAudioSeats.value = false;
    }
  }

  /// Covers a missed `room_closed` event.
  bool _roomEndedOnServer(dynamic data) {
    if (!staysWhenAlone || isHost.value || data is! Map) return false;
    final room = data['room'];
    final status = data['roomStatus'] ?? (room is Map ? room['status'] : null);
    return const [
      'ended',
      'closed',
    ].contains(status?.toString().trim().toLowerCase());
  }

  /// Polls seat API to detect when the current viewer was kicked/removed.
  Future<void> _syncRoomMembershipFromSeatsResponse(
    dynamic data,
    List<AudioRoomSeatModel> seats,
  ) async {
    if (isHost.value || _exitReported) return;

    final myId = _currentUserId();
    final onMicSeat =
        myId.isNotEmpty &&
        seats.any((seat) => seat.occupied && _userIdsMatch(seat.userId, myId));

    if (onMicSeat) {
      _currentUserOccupiedMicSeat = true;
      _roomMembershipConfirmed = true;
      return;
    }

    final inRoom = _parseCurrentUserInRoomFromSeatsData(data, seats);
    if (inRoom == true) {
      // Floor audience still counts as in-room (not kicked).
      _currentUserOccupiedMicSeat = false;
      _roomMembershipConfirmed = true;
      return;
    }

    if (!_roomMembershipConfirmed) return;

    // Explicit not-in-room (floor list / placement / kick flags).
    if (inRoom == false) {
      await _forceLeaveRoomBecauseRemoved();
      return;
    }

    // Mic speaker kicked off the stage — no longer appears on any seat.
    if (_currentUserOccupiedMicSeat) {
      await _forceLeaveRoomBecauseRemoved();
      return;
    }

    // Floor guest: seats payload included floor_audience and we are gone from it.
    // Older parse path returned null here, so kicked floor users never exited.
    if (data is Map &&
        (data.containsKey('floor_audience') ||
            data.containsKey('floorAudience'))) {
      final stillOnFloor = floorAudience.any(
        (user) => _userIdsMatch(user.userId, myId),
      );
      if (!stillOnFloor) {
        await _forceLeaveRoomBecauseRemoved();
      }
    }
  }

  bool? _parseCurrentUserInRoomFromSeatsData(
    dynamic data,
    List<AudioRoomSeatModel> seats,
  ) {
    final myId = _currentUserId();
    if (myId.isEmpty) return null;

    for (final seat in seats) {
      if (seat.occupied && _userIdsMatch(seat.userId, myId)) {
        return true;
      }
    }

    if (data is Map) {
      final map = Map<String, dynamic>.from(data);

      for (final key in const [
        'isInRoom',
        'inRoom',
        'currentUserInRoom',
        'isParticipant',
      ]) {
        if (map.containsKey(key)) {
          return _coerceNullableBool(map[key]);
        }
      }

      for (final key in const [
        'kickedId',
        'kicked_id',
        'removedUserId',
        'removed_user_id',
        'targetUserId',
        'target_user_id',
      ]) {
        final removedId = map[key]?.toString().trim() ?? '';
        if (removedId.isNotEmpty && _userIdsMatch(removedId, myId)) {
          return false;
        }
      }

      final placement =
          (map['my_placement'] ?? map['myPlacement'])
              ?.toString()
              .trim()
              .toLowerCase() ??
          '';
      if (placement == 'removed' ||
          placement == 'kicked' ||
          placement == 'left' ||
          placement == 'none' ||
          placement == 'out' ||
          placement == 'not_in_room') {
        return false;
      }

      // When backend sends floor_audience, absence from that list means not in room
      // (unless already seated above). Do not trust a stale my_placement=floor alone.
      final hasFloorKey =
          map.containsKey('floor_audience') || map.containsKey('floorAudience');
      if (hasFloorKey) {
        final floorRaw = map['floor_audience'] ?? map['floorAudience'];
        if (floorRaw is List) {
          for (final item in floorRaw.whereType<Map>()) {
            final id =
                item['userId']?.toString() ??
                item['user_id']?.toString() ??
                item['id']?.toString() ??
                '';
            if (id.isNotEmpty && _userIdsMatch(id, myId)) {
              return true;
            }
          }
          return false;
        }
      }

      if (placement == 'floor' || placement == 'seat') {
        return true;
      }

      final room = map['room'];
      if (room is Map) {
        final status = room['status']?.toString().toLowerCase();
        if (status == 'ended' || status == 'closed') return false;
      }

      final currentUser =
          map['currentUser'] ?? map['participant'] ?? map['membership'];
      if (currentUser is Map) {
        final userMap = Map<String, dynamic>.from(currentUser);
        if (userMap['kicked'] == true || userMap['removed'] == true) {
          return false;
        }
        for (final key in const [
          'isInRoom',
          'inRoom',
          'isActive',
          'isParticipant',
        ]) {
          if (userMap.containsKey(key)) {
            return _coerceNullableBool(userMap[key]);
          }
        }
      }

      for (final key in const [
        'participants',
        'members',
        'usersInRoom',
        'onlineUsers',
        'listeners',
        'viewers',
      ]) {
        final list = map[key];
        if (list is! List || list.isEmpty) continue;

        final ids = <String>{};
        for (final item in list) {
          if (item is Map) {
            final id = _readParticipantId(Map<String, dynamic>.from(item));
            if (id != null) ids.add(id);
          } else {
            final id = item?.toString().trim();
            if (id != null && id.isNotEmpty) ids.add(id);
          }
        }
        if (ids.isNotEmpty) {
          return ids.any((id) => _userIdsMatch(id, myId));
        }
      }
    }

    return null;
  }

  bool _shouldTreatSeatsResponseAsRemoved(Map<String, dynamic>? response) {
    if (isHost.value || !_roomMembershipConfirmed || _exitReported) {
      return false;
    }

    final message = response?['message']?.toString().toLowerCase() ?? '';
    const keywords = [
      'kick',
      'removed',
      'not in room',
      'not a member',
      'no longer',
      'forbidden',
      'access denied',
    ];
    return keywords.any(message.contains);
  }

  Future<void> _forceLeaveRoomBecauseRemoved({String? message}) async {
    if (_exitReported || isHost.value) return;
    _exitReported = true;
    _stopSeatRefreshPolling();
    _stopSeatRequestPolling();
    _unbindSeatRequestSocket();

    if (Get.isBottomSheetOpen == true) Get.back();
    if (Get.isDialogOpen == true) Get.back();

    if (Get.isRegistered<UserRealtimeSocketService>()) {
      unawaited(
        Get.find<UserRealtimeSocketService>().leaveRoomChannel(audioRoomApiId),
      );
    }

    await ZegoEngineUtils.resetForRoomProject();

    await Future<void>.delayed(const Duration(milliseconds: 80));
    final poppedLiveRoute = _popLiveBroadcastRoute();
    if (!poppedLiveRoute) {
      Get.offAllNamed(Routes.BOTTOM_NAV);
    }

    // Show after leaving the room so the dialog appears on the destination screen.
    await Future<void>.delayed(const Duration(milliseconds: 120));
    _showRemovedFromRoomDialog(message);
  }

  void _showRemovedFromRoomDialog(String? message) {
    _showCommonFeedbackDialog(
      title: 'Removed from room',
      message: message?.trim().isNotEmpty == true
          ? message!.trim()
          : 'You were removed from this room.',
      barrierDismissible: false,
      tone: AudioRoomFeedbackTone.removed,
    );
  }

  void _showCommonFeedbackDialog({
    required String title,
    required String message,
    bool barrierDismissible = true,
    AudioRoomFeedbackTone tone = AudioRoomFeedbackTone.moderation,
  }) {
    final context = Get.overlayContext ?? Get.context;
    if (context == null) return;

    AudioRoomFeedbackDialog.show(
      context,
      title: title,
      message: message,
      tone: tone,
      barrierDismissible: barrierDismissible,
    );
  }

  String _currentUserId() {
    if (!Get.isRegistered<UserSessionController>()) return '';
    return Get.find<UserSessionController>().userId.trim();
  }

  String? _readParticipantId(Map<String, dynamic> raw) {
    for (final key in const [
      'userId',
      'user_id',
      'id',
      '_id',
      'targetUserId',
      'target_user_id',
    ]) {
      final value = raw[key]?.toString().trim();
      if (value != null && value.isNotEmpty && value != 'null') return value;
    }
    return null;
  }

  bool _userIdsMatch(String left, String right) {
    final a = left.trim();
    final b = right.trim();
    if (a.isEmpty || b.isEmpty) return false;
    return a == b ||
        ZegoLiveIdUtils.sanitizeUserId(a) == ZegoLiveIdUtils.sanitizeUserId(b);
  }

  bool? _coerceNullableBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    final text = value?.toString().trim().toLowerCase();
    if (text == 'true' || text == '1') return true;
    if (text == 'false' || text == '0') return false;
    return null;
  }

  Future<void> loadAudioInviteCandidates({
    String search = '',
    bool showErrors = true,
  }) async {
    final apiRoomId = audioRoomApiId;
    if (apiRoomId.isEmpty) {
      audioInviteCandidates.clear();
      if (showErrors) {
        _showRoomToast(
          'Invite users',
          'Room id is missing, so followers cannot be loaded.',
          isError: true,
        );
      }
      return;
    }

    isLoadingInviteCandidates.value = true;
    try {
      final response = await _roomRepo.getInviteCandidates(
        roomId: apiRoomId,
        search: search,
        isShowLoader: false,
      );
      if (_isApiSuccess(response)) {
        audioInviteCandidates.assignAll(
          _parseInviteCandidates(response?['data']),
        );
        return;
      }

      audioInviteCandidates.clear();
      if (showErrors) {
        _showRoomApiError(
          'Invite users',
          response,
          'Unable to fetch followers for invite.',
        );
      }
    } finally {
      isLoadingInviteCandidates.value = false;
    }
  }

  Future<void> inviteUserToAudioSeat({
    required int seatNo,
    required AudioRoomInviteCandidate user,
  }) async {
    final apiRoomId = audioRoomApiId;
    if (apiRoomId.isEmpty || user.id.trim().isEmpty) return;
    if (_isSeatLocked(seatNo)) {
      showSeatLockedToast();
      return;
    }

    final response = await _roomRepo.inviteUserToSeat(
      roomId: apiRoomId,
      targetUserId: user.id,
      seatId: seatNo,
      message: '${hostName.value} invited you to join the mic',
      isShowLoader: true,
    );

    if (_isApiSuccess(response)) {
      if (Get.isBottomSheetOpen == true) Get.back();
      _showRoomToast(
        'Invite sent',
        '${user.name} has been invited to seat $seatNo.',
      );
      return;
    }

    _showRoomApiError('Invite failed', response, 'Unable to send invite.');
  }

  Future<void> updateAudioSeatMic({
    required AudioRoomSeatModel seat,
    required bool mute,
  }) async {
    // Unmute stays available so a muted SVIP is not stuck without a mic.
    if (mute && await _blockSvipModeration(seat, 'Mute')) return;
    await _runSeatAction(
      label: mute ? 'Mute' : 'Unmute',
      action: () => _roomRepo.micAction(
        roomId: audioRoomApiId,
        seatId: seat.seatNo,
        targetUserId: seat.userId,
        action: mute ? 'mute' : 'unmute',
        isShowLoader: true,
      ),
    );
  }

  /// Host/admin: move seated user back to floor (still in room). Not a full kick.
  Future<void> removeUserFromAudioSeat(AudioRoomSeatModel seat) async {
    if (!canManageAudioRoomMembers) return;
    final seatNo = seat.seatNo;
    final targetId = seat.userId.trim();
    if (await _blockSvipModeration(seat, 'Remove from seat')) return;
    if (seatNo <= 1 || targetId.isEmpty) {
      _showRoomToast(
        'Remove from seat',
        seatNo <= 1
            ? 'The host seat cannot be cleared this way.'
            : 'This seat has no user to remove.',
        isWarning: true,
      );
      return;
    }

    final memberName = seat.name.trim();
    // Canonical action confirmed by backend (aliases also supported server-side).
    final response = await _roomRepo.micAction(
      roomId: audioRoomApiId,
      seatId: seatNo,
      targetUserId: targetId,
      action: 'remove_from_seat',
      isShowLoader: true,
    );

    if (_isApiSuccess(response)) {
      await _applyMicActionSeatsResponse(response);
      _showRoomToast(
        'Removed from seat',
        memberName.isNotEmpty
            ? '$memberName was moved back to the floor.'
            : 'User was moved back to the floor.',
      );
      return;
    }

    _showRoomApiError(
      'Remove from seat',
      response,
      'Unable to remove this user from the seat.',
    );
  }

  /// Host/admin: place a floor-audience user directly onto an empty mic seat.
  Future<void> placeFloorUserOnSeat({
    required FloorAudienceUser user,
    required int seatNo,
    bool automatic = false,
  }) async {
    if (!canManageAudioRoomMembers) return;
    final targetId = user.userId.trim();
    if (targetId.isEmpty || seatNo <= 1) {
      _showRoomToast(
        'Seat',
        seatNo <= 1
            ? 'Pick a guest seat (2+), not the host seat.'
            : 'User id is missing.',
        isWarning: true,
      );
      return;
    }

    if (_isSeatLocked(seatNo)) {
      if (!automatic) showSeatLockedToast();
      return;
    }

    final occupied = audioRoomSeats.any(
      (s) => s.seatNo == seatNo && s.occupied,
    );
    if (occupied) {
      _showRoomToast('Seat', 'Seat $seatNo is already taken.', isWarning: true);
      return;
    }

    final displayName = user.name.trim().isEmpty ? 'User' : user.name.trim();
    // Canonical action confirmed by backend (aliases also supported server-side).
    final response = await _roomRepo.micAction(
      roomId: audioRoomApiId,
      seatId: seatNo,
      targetUserId: targetId,
      action: 'approve_speaker',
      isShowLoader: !automatic,
    );

    if (_isApiSuccess(response)) {
      await _applyMicActionSeatsResponse(response);
      _showRoomToast(
        'Seated',
        automatic
            ? '$displayName joined seat $seatNo (SVIP).'
            : '$displayName joined seat $seatNo.',
      );
      return;
    }

    if (automatic) return;
    _showRoomApiError(
      'Put on seat',
      response,
      'Unable to place this user on seat $seatNo.',
    );
  }

  /// Prefer hydrated `data` from mic-action; fall back to seats GET.
  Future<void> _applyMicActionSeatsResponse(
    Map<String, dynamic>? response,
  ) async {
    if (Get.isBottomSheetOpen == true) Get.back();

    final data = response?['data'];
    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      final hasHydratedSeats =
          map['seats'] is List ||
          map.containsKey('floor_audience') ||
          map.containsKey('floorAudience') ||
          map.containsKey('my_placement') ||
          map.containsKey('myPlacement');

      if (hasHydratedSeats) {
        final seats = _parseAudioSeats(map);
        if (seats.isNotEmpty) {
          _setAudioRoomSeats(seats);
        }
        _applySeatsMeta(map);
        await _syncRoomMembershipFromSeatsResponse(
          map,
          seats.isNotEmpty ? seats : audioRoomSeats.toList(),
        );
        return;
      }
    }

    await loadAudioRoomSeats();
  }

  Future<void> kickAudioRoomUser(AudioRoomSeatModel seat) async {
    if (await _blockSvipModeration(seat, 'Kick off')) return;
    final memberName = seat.name.trim();
    await _runSeatAction(
      label: 'Kick off',
      action: () => _roomRepo.kickParticipant(
        roomId: audioRoomApiId,
        targetUserId: seat.userId,
        isShowLoader: true,
      ),
      successMessage: memberName.isNotEmpty
          ? '$memberName was removed from the room.'
          : 'Member was removed from the room.',
      showSuccessDialog: true,
    );
  }

  Future<void> setAudioRoomAdmin({
    required AudioRoomSeatModel seat,
    required bool makeAdmin,
  }) async {
    await _runSeatAction(
      label: makeAdmin ? 'Make admin' : 'Remove admin',
      action: () => _roomRepo.adminAction(
        roomId: audioRoomApiId,
        targetUserId: seat.userId,
        action: makeAdmin ? 'make_admin' : 'remove_admin',
        isShowLoader: true,
      ),
    );
  }

  Future<void> requestAudioSeat() async {
    AudioRoomSeatModel? targetSeat;
    for (final seat in audioRoomSeats) {
      if (!seat.occupied && !seat.isLocked) {
        targetSeat = seat;
        break;
      }
    }
    if (targetSeat == null) {
      _showRoomToast(
        'Request',
        'No open mic seats are available right now.',
        isWarning: true,
      );
      return;
    }
    await requestSeatForSeatNo(targetSeat.seatNo);
  }

  /// Auto-seats users who joined via push notification or in-app invite.
  /// Users from the room listing go to the floor instead and must manually
  /// tap a seat (follower → instant, non-follower → host approval).
  void _tryAutoSeatForInvitedUser() {
    if (_autoSeatAttempted || !_joinedViaInvite || isHost.value) return;
    _autoSeatAttempted = true;

    final myId = _currentUserId();
    if (myId.isEmpty) return;

    // Already seated (e.g. backend placed them on accept).
    final alreadySeated = audioRoomSeats.any(
      (s) => s.occupied && _userIdsMatch(s.userId, myId),
    );
    if (alreadySeated) return;

    // Defer slightly so the UI has rendered before seat action runs.
    Future.delayed(const Duration(milliseconds: 500), () {
      if (_exitReported) return;
      requestAudioSeat();
    });
  }

  /// Follower take-seat / non-follower seat-request for a specific empty seat.
  /// VIP and SVIP use this same path. [automatic] only skips the waiting toast.
  Future<bool> requestSeatForSeatNo(
    int seatNo, {
    bool automatic = false,
  }) async {
    if (seatNo <= 0) return false;
    if (_isSeatLocked(seatNo)) {
      if (!automatic) showSeatLockedToast();
      return false;
    }
    final apiRoomId = audioRoomApiId.trim();
    if (apiRoomId.isEmpty) return false;

    // Already seated — nothing to do.
    final myId = _currentUserId();
    if (myId.isNotEmpty &&
        audioRoomSeats.any(
          (s) => s.occupied && _userIdsMatch(s.userId, myId),
        )) {
      if (!automatic) {
        _showRoomToast('Seat', 'You are already on a seat.', isWarning: true);
      }
      return true;
    }

    // Followers and the host take the empty seat. Everyone else waits.
    if (viewerSitsWithoutApproval) {
      final response = await _roomRepo.micAction(
        roomId: apiRoomId,
        seatId: seatNo,
        action: 'take_seat',
        isShowLoader: !automatic,
      );
      if (_isApiSuccess(response)) {
        await _applyMicActionSeatsResponse(response);
        _showRoomToast(
          'Take seat',
          automatic
              ? 'SVIP seat $seatNo is yours.'
              : 'You joined seat $seatNo.',
        );
        return true;
      }
      final code = (response?['code'] ?? response?['errorCode'] ?? '')
          .toString()
          .toUpperCase();
      // Non-followers are blocked by the follow gate.
      final message = response?['message']?.toString().toLowerCase() ?? '';
      if (automatic &&
          (code == 'FOLLOW_REQUIRED_FOR_SEAT' || message.contains('follow'))) {
        return false;
      }
      _showRoomApiError(
        'Take seat',
        response,
        'Unable to complete this action.',
      );
      return false;
    }

    // A silent attempt must not turn into a host request.
    if (automatic) return false;

    // Non-follower → seat request for host Allow/Reject.
    final response = await _roomRepo.createSeatRequest(
      roomId: apiRoomId,
      seatId: seatNo,
      isShowLoader: true,
    );
    if (_isApiSuccess(response) ||
        response?['success'] == true ||
        (response?['request'] is Map)) {
      _showRoomToast(
        'Request sent',
        'Waiting for the host to allow seat $seatNo.',
      );
      await loadAudioRoomSeats();
      return true;
    }

    final code =
        response?['code']?.toString() ??
        response?['errorCode']?.toString() ??
        '';
    if (code.toUpperCase() == 'FOLLOW_REQUIRED_FOR_SEAT') {
      _showRoomToast(
        'Follow required',
        response?['message']?.toString() ??
            'Follow the host to take a seat, or request one.',
        isError: true,
      );
      return false;
    }
    _showRoomApiError('Seat request', response, 'Unable to request this seat.');
    return false;
  }

  Future<void> respondToPendingSeatRequest(
    PendingSeatRequest request, {
    required String action,
  }) async {
    final apiRoomId = audioRoomApiId.trim();
    if (apiRoomId.isEmpty || request.requestId.isEmpty) return;
    final response = await _roomRepo.respondToSeatRequest(
      roomId: apiRoomId,
      requestId: request.requestId,
      action: action,
      isShowLoader: true,
    );
    if (!_isApiSuccess(response) && response?['success'] != true) {
      _showRoomApiError(
        action == 'approve' ? 'Allow' : 'Reject',
        response,
        'Unable to update seat request.',
      );
      return;
    }
    pendingSeatRequests.removeWhere((e) => e.requestId == request.requestId);
    _promptedSeatRequestIds.remove(request.requestId);
    await loadAudioRoomSeats();
    _showRoomToast(
      action == 'approve' ? 'Allowed' : 'Rejected',
      action == 'approve'
          ? '${request.name} can join seat ${request.seatNo}.'
          : 'Seat request rejected.',
    );
  }

  Future<void> showSeatRequestHostDialog(PendingSeatRequest request) async {
    if (!isHost.value && !canManageAudioRoomMembers) return;
    if (Get.isDialogOpen == true) return;

    await Get.dialog<void>(
      Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF2B1654), Color(0xFF171339)],
            ),
            border: Border.all(color: kColorWhite.withValues(alpha: 0.16)),
          ),
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SemiBoldText(
                text: 'Seat request',
                fontSize: TextStyles.k18FontSize,
                color: kColorWhite,
              ),
              Spacing.v12,
              Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: Colors.white12,
                    backgroundImage: (request.avatarUrl ?? '').trim().isNotEmpty
                        ? NetworkImage(request.avatarUrl!.trim())
                        : null,
                    child: (request.avatarUrl ?? '').trim().isEmpty
                        ? const Icon(Icons.person, color: kColorWhite)
                        : null,
                  ),
                  Spacing.h12,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SemiBoldText(
                          text: request.name,
                          fontSize: TextStyles.k16FontSize,
                          color: kColorWhite,
                        ),
                        Spacing.v4,
                        AppText(
                          text: 'Wants to sit on seat ${request.seatNo}',
                          fontSize: TextStyles.k12FontSize,
                          color: kColorWhite.withValues(alpha: 0.75),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Spacing.v16,
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Get.back<void>();
                        unawaited(
                          respondToPendingSeatRequest(
                            request,
                            action: 'reject',
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: kColorWhite,
                        side: BorderSide(
                          color: kColorWhite.withValues(alpha: 0.35),
                        ),
                        minimumSize: const Size.fromHeight(46),
                      ),
                      child: const Text('Reject'),
                    ),
                  ),
                  Spacing.h10,
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Get.back<void>();
                        unawaited(
                          respondToPendingSeatRequest(
                            request,
                            action: 'approve',
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF3EA5),
                        foregroundColor: kColorWhite,
                        minimumSize: const Size.fromHeight(46),
                      ),
                      child: const Text('Allow'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      barrierDismissible: true,
    );
  }

  List<String> _parseCreditedUserIdsFromGiftResponse(
    Map<String, dynamic>? response,
  ) {
    if (response == null) return const [];
    final data = response['data'];
    final map = data is Map
        ? Map<String, dynamic>.from(data)
        : Map<String, dynamic>.from(response);
    final raw =
        map['credited_user_ids'] ??
        map['creditedUserIds'] ??
        response['credited_user_ids'];
    if (raw is! List) return const [];
    return raw
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  int? _parseAmountEachFromGiftResponse(Map<String, dynamic>? response) {
    if (response == null) return null;
    final data = response['data'];
    final map = data is Map
        ? Map<String, dynamic>.from(data)
        : Map<String, dynamic>.from(response);
    final raw =
        map['amount_each'] ??
        map['amountEach'] ??
        response['amount_each'] ??
        response['amountEach'];
    if (raw is num) return raw.toInt();
    return int.tryParse(raw?.toString().trim() ?? '');
  }

  void _bindSeatRequestSocket() {
    _unbindSeatRequestSocket();
    final apiRoomId = audioRoomApiId.trim();
    if (apiRoomId.isEmpty) return;

    _seatRequestSocketListener = (data) {
      final eventRoom =
          (data['room_id'] ?? data['roomId'])?.toString().trim() ?? '';
      if (eventRoom.isNotEmpty &&
          eventRoom != apiRoomId &&
          eventRoom != roomId.value.trim()) {
        return;
      }
      final event =
          (data['event'] ?? data['type'] ?? data['name'])
              ?.toString()
              .trim()
              .toLowerCase() ??
          '';

      if (event == 'seat_request' || data['request_id'] != null) {
        final req = PendingSeatRequest.fromMap(data);
        if (req.requestId.isEmpty) return;
        final exists = pendingSeatRequests.any(
          (e) => e.requestId == req.requestId,
        );
        if (!exists) {
          pendingSeatRequests.insert(0, req);
        }
        if (_answersSeatRequests &&
            !_promptedSeatRequestIds.contains(req.requestId)) {
          _promptedSeatRequestIds.add(req.requestId);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            unawaited(showSeatRequestHostDialog(req));
          });
        }
        return;
      }

      if (event == 'seat_request_approved') {
        unawaited(loadAudioRoomSeats());
        _showRoomToast('Seat approved', 'Host allowed you on a seat.');
        return;
      }

      if (event == 'seat_request_rejected') {
        _showRoomToast(
          'Seat request rejected',
          'Host declined your seat request.',
          isWarning: true,
        );
        return;
      }

      if (event == 'seat_request_cancelled' ||
          event == 'floor_audience_updated') {
        unawaited(loadAudioRoomSeats());
      }
    };

    _floorAudienceSocketListener = (data) {
      unawaited(loadAudioRoomSeats());
    };

    _emojiSocketListener = (event, data) {
      _handleEmojiSocketEvent(event, data);
    };

    if (isAudioRoom) {
      _seatLockSocketListener = (event, data) {
        if (_exitReported || !isAudioRoom) return;
        final nested = data['data'];
        final payload = nested is Map
            ? <String, dynamic>{
                ...data,
                ...nested.map((key, value) => MapEntry(key.toString(), value)),
              }
            : data;
        final eventRoom =
            (payload['room_id'] ?? payload['roomId'])?.toString().trim() ?? '';
        if (eventRoom.isNotEmpty && !matchesPortalRoom(eventRoom, null)) {
          return;
        }
        if (event == 'seat_updated') {
          final seat = payload['seat'];
          if (seat is Map) {
            applySeatUpdated(Map<String, dynamic>.from(seat));
          }
          return;
        }
        if (event == 'room_seat_lock_updated') {
          final rawSeats = payload['lockedSeats'] ?? payload['locked_seats'];
          final lockedSeats = <int>[];
          if (rawSeats is List) {
            for (final item in rawSeats) {
              final seatNo = item is int
                  ? item
                  : int.tryParse(item.toString());
              if (seatNo != null && seatNo > 0) lockedSeats.add(seatNo);
            }
          }
          final lockAllRaw = payload['lockAll'] ?? payload['lock_all'];
          applyPortalSeatLocks(
            lockAll: lockAllRaw == true ||
                lockAllRaw?.toString().toLowerCase() == 'true',
            lockedSeats: lockedSeats,
          );
        }
      };
    }

    _userKickedSocketListener = (data) {
      if (isHost.value || _exitReported) return;
      final apiRoomId = audioRoomApiId.trim();
      final eventRoom =
          (data['room_id'] ?? data['roomId'])?.toString().trim() ?? '';
      if (eventRoom.isNotEmpty &&
          eventRoom != apiRoomId &&
          eventRoom != roomId.value.trim()) {
        return;
      }

      final myId = _currentUserId();
      if (myId.isEmpty) return;

      final targetId =
          (data['targetUserId'] ??
                  data['target_user_id'] ??
                  data['kickedId'] ??
                  data['kicked_id'] ??
                  data['userId'] ??
                  data['user_id'] ??
                  data['removedUserId'])
              ?.toString()
              .trim() ??
          '';
      // If payload names a target, only that user should leave.
      if (targetId.isNotEmpty && !_userIdsMatch(targetId, myId)) {
        unawaited(loadAudioRoomSeats());
        return;
      }

      unawaited(
        _forceLeaveRoomBecauseRemoved(
          message:
              data['message']?.toString() ?? 'You were removed from this room.',
        ),
      );
    };

    unawaited(() async {
      await UserRealtimeSocketService.ensureConnected();
      if (!Get.isRegistered<UserRealtimeSocketService>()) return;
      final socket = Get.find<UserRealtimeSocketService>();
      final seatListener = _seatRequestSocketListener;
      final floorListener = _floorAudienceSocketListener;
      final kickListener = _userKickedSocketListener;
      final emojiListener = _emojiSocketListener;
      if (seatListener != null) {
        socket.addSeatRequestListener(seatListener);
      }
      if (floorListener != null) {
        socket.addFloorAudienceListener(floorListener);
      }
      if (kickListener != null) {
        socket.addUserKickedListener(kickListener);
      }
      if (emojiListener != null) {
        socket.addEmojiEventListener(emojiListener);
      }
      final lockListener = _seatLockSocketListener;
      if (lockListener != null) {
        socket.addSeatLockListener(lockListener);
      }
      await socket.joinRoomChannel(apiRoomId);
    }());
  }

  void _unbindSeatRequestSocket() {
    if (!Get.isRegistered<UserRealtimeSocketService>()) {
      _seatRequestSocketListener = null;
      _floorAudienceSocketListener = null;
      _userKickedSocketListener = null;
      _emojiSocketListener = null;
      _seatLockSocketListener = null;
      return;
    }
    final socket = Get.find<UserRealtimeSocketService>();
    final seatListener = _seatRequestSocketListener;
    final floorListener = _floorAudienceSocketListener;
    final kickListener = _userKickedSocketListener;
    final emojiListener = _emojiSocketListener;
    final lockListener = _seatLockSocketListener;
    if (seatListener != null) {
      socket.removeSeatRequestListener(seatListener);
    }
    if (floorListener != null) {
      socket.removeFloorAudienceListener(floorListener);
    }
    if (kickListener != null) {
      socket.removeUserKickedListener(kickListener);
    }
    if (emojiListener != null) {
      socket.removeEmojiEventListener(emojiListener);
    }
    if (lockListener != null) {
      socket.removeSeatLockListener(lockListener);
    }
    _seatRequestSocketListener = null;
    _floorAudienceSocketListener = null;
    _userKickedSocketListener = null;
    _emojiSocketListener = null;
    _seatLockSocketListener = null;
  }

  Future<void> _runSeatAction({
    required String label,
    required Future<Map<String, dynamic>?> Function() action,
    String? successMessage,
    bool showSuccessDialog = false,
  }) async {
    final response = await action();
    if (_isApiSuccess(response)) {
      await _applyMicActionSeatsResponse(response);
      final message = successMessage ?? '$label updated successfully.';
      if (showSuccessDialog) {
        _showCommonFeedbackDialog(title: label, message: message);
      } else {
        _showRoomToast(label, message);
      }
      return;
    }

    _showRoomApiError(label, response, 'Unable to complete this action.');
  }

  List<AudioRoomSeatModel> _parseAudioSeats(dynamic data) {
    final seatConfig = _readSeatConfig(data);
    final rawSeats = data is Map ? data['seats'] : data;
    final parsed = rawSeats is List
        ? rawSeats
              .whereType<Map>()
              .map(
                (raw) =>
                    AudioRoomSeatModel.fromMap(Map<String, dynamic>.from(raw)),
              )
              .where((seat) => seat.seatNo > 0)
              .toList()
        : <AudioRoomSeatModel>[];

    final seatsByNo = <int, AudioRoomSeatModel>{
      for (final seat in _withCurrentUserFrame(parsed)) seat.seatNo: seat,
    };
    final maxSeat = seatConfig > 0
        ? seatConfig
        : seatsByNo.keys.fold<int>(
            16,
            (max, value) => value > max ? value : max,
          );

    final hostSeat = _pinHostToFirstSeat(seatsByNo.values.toList());
    final hostUserId = hostSeat.userId.trim().isNotEmpty
        ? hostSeat.userId.trim()
        : receiverId.value.trim();

    // Whoever was wrongly sitting in API seat 1 (not the host) gets moved
    // to the first free seat so the host always owns seat 1 in the UI.
    AudioRoomSeatModel? displacedSeat1;
    final apiSeat1 = seatsByNo[1];
    if (apiSeat1 != null &&
        apiSeat1.occupied &&
        !_isSameRoomUser(apiSeat1.userId, hostUserId)) {
      displacedSeat1 = apiSeat1;
    }

    final seats = <AudioRoomSeatModel>[hostSeat];
    for (var seatNo = 2; seatNo <= maxSeat; seatNo++) {
      final seat = seatsByNo[seatNo] ?? AudioRoomSeatModel.empty(seatNo);
      if (_isSameRoomUser(seat.userId, hostUserId)) {
        seats.add(AudioRoomSeatModel.empty(seatNo));
        continue;
      }
      seats.add(seat);
    }

    if (displacedSeat1 != null) {
      final emptyIndex = seats.indexWhere(
        (seat) => seat.seatNo > 1 && !seat.occupied,
      );
      if (emptyIndex >= 0) {
        final emptySeatNo = seats[emptyIndex].seatNo;
        seats[emptyIndex] = displacedSeat1.copyWith(
          seatNo: emptySeatNo,
          role: displacedSeat1.role.toLowerCase() == 'host'
              ? 'speaker'
              : displacedSeat1.role,
        );
      }
    }

    if (hostSeat.occupied) {
      if (hostSeat.name.trim().isNotEmpty) hostName.value = hostSeat.name;
      if (hostSeat.avatarUrl?.trim().isNotEmpty == true) {
        hostAvatarUrl.value = hostSeat.avatarUrl;
      }
      if (hostSeat.avatarFrameUrl?.trim().isNotEmpty == true) {
        hostAvatarFrameUrl.value = hostSeat.avatarFrameUrl;
      }
      if (receiverId.value.trim().isEmpty &&
          hostSeat.userId.trim().isNotEmpty) {
        receiverId.value = hostSeat.userId;
      }
    }

    return seats;
  }

  /// Always place the room host in seat 1 for host and audience UIs.
  AudioRoomSeatModel _pinHostToFirstSeat(List<AudioRoomSeatModel> occupied) {
    final knownHostId = receiverId.value.trim();
    final myId = _currentUserId();

    AudioRoomSeatModel? hostFromSeats;
    for (final seat in occupied) {
      if (!seat.occupied) continue;
      // When I am the room host, my mic seat is always seat 1.
      if (isHost.value && myId.isNotEmpty && _userIdsMatch(seat.userId, myId)) {
        hostFromSeats = seat;
        break;
      }
    }
    if (hostFromSeats == null) {
      for (final seat in occupied) {
        if (!seat.occupied) continue;
        if (seat.role.toLowerCase() == 'host') {
          hostFromSeats = seat;
          break;
        }
      }
    }
    if (hostFromSeats == null && knownHostId.isNotEmpty) {
      for (final seat in occupied) {
        if (!seat.occupied) continue;
        if (_userIdsMatch(seat.userId, knownHostId)) {
          hostFromSeats = seat;
          break;
        }
      }
    }

    if (hostFromSeats != null) {
      return hostFromSeats.copyWith(seatNo: 1, role: 'host');
    }

    if (isHost.value && myId.isNotEmpty) {
      final session = Get.isRegistered<UserSessionController>()
          ? Get.find<UserSessionController>()
          : null;
      return AudioRoomSeatModel(
        seatNo: 1,
        userId: myId,
        name: (session?.displayName.trim().isNotEmpty == true)
            ? session!.displayName
            : (hostName.value.trim().isNotEmpty ? hostName.value : 'Host'),
        avatarUrl: session?.displayPictureUrl ?? hostAvatarUrl.value,
        avatarFrameUrl: session?.profileFrameUrl.trim().isNotEmpty == true
            ? session!.profileFrameUrl
            : hostAvatarFrameUrl.value,
        vipFrameUrl: session?.entryFrameUrl.trim().isNotEmpty == true
            ? session!.entryFrameUrl
            : null,
        role: 'host',
        isAdmin: true,
        isSvip: session?.isSvipMember ?? false,
        accountRole: session?.effectiveRole ?? 'user',
      );
    }

    return _resolveHostSeat(null);
  }

  bool _isSameRoomUser(String left, String right) {
    final a = left.trim();
    final b = right.trim();
    if (a.isEmpty || b.isEmpty) return false;
    return _userIdsMatch(a, b);
  }

  AudioRoomSeatModel _resolveHostSeat(AudioRoomSeatModel? apiHostSeat) {
    if (apiHostSeat != null && apiHostSeat.occupied) {
      return apiHostSeat.copyWith(seatNo: 1, role: 'host');
    }

    final hostId = receiverId.value.trim();
    final name = hostName.value.trim();
    if (hostId.isNotEmpty || name.isNotEmpty) {
      return AudioRoomSeatModel(
        seatNo: 1,
        userId: hostId,
        name: name.isNotEmpty ? name : 'Host',
        avatarUrl: hostAvatarUrl.value,
        avatarFrameUrl: hostAvatarFrameUrl.value,
        role: 'host',
        accountRole:
            Get.isRegistered<UserSessionController>() &&
                _userIdsMatch(hostId, _currentUserId())
            ? Get.find<UserSessionController>().effectiveRole
            : 'user',
      );
    }

    return AudioRoomSeatModel.empty(1);
  }

  List<AudioRoomSeatModel> _withCurrentUserFrame(
    List<AudioRoomSeatModel> seats,
  ) {
    final session = Get.isRegistered<UserSessionController>()
        ? Get.find<UserSessionController>()
        : null;
    final currentUserId = session?.userId.trim() ?? '';
    final currentFrameUrl = session?.profileFrameUrl.trim() ?? '';
    final entryFrameUrl = session?.entryFrameUrl.trim() ?? '';
    if (currentUserId.isEmpty ||
        (currentFrameUrl.isEmpty && entryFrameUrl.isEmpty)) {
      return seats;
    }

    return seats.map((seat) {
      if (seat.userId != currentUserId) return seat;
      final avatar =
          (seat.avatarFrameUrl?.trim().isEmpty ?? true) &&
              currentFrameUrl.isNotEmpty
          ? currentFrameUrl
          : seat.avatarFrameUrl;
      final entry =
          (seat.vipFrameUrl?.trim().isEmpty ?? true) && entryFrameUrl.isNotEmpty
          ? entryFrameUrl
          : seat.vipFrameUrl;
      return seat.copyWith(avatarFrameUrl: avatar, vipFrameUrl: entry);
    }).toList();
  }

  int _readSeatConfig(dynamic data) {
    final value = data is Map
        ? data['seatConfig'] ?? data['maxSeats'] ?? data['seat_count']
        : null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    final parsed = int.tryParse(value?.toString() ?? '');
    if (parsed != null) return parsed;
    final roomConfig =
        _roomData['seatConfig'] ?? _roomData['maxSeats'] ?? _roomData['seats'];
    if (roomConfig is int) return roomConfig;
    if (roomConfig is num) return roomConfig.toInt();
    return int.tryParse(roomConfig?.toString() ?? '') ?? 16;
  }

  List<AudioRoomInviteCandidate> _parseInviteCandidates(dynamic data) {
    final users = data is Map ? data['users'] ?? data['data'] : data;
    if (users is! List) return const [];
    return users
        .whereType<Map>()
        .map(
          (raw) =>
              AudioRoomInviteCandidate.fromMap(Map<String, dynamic>.from(raw)),
        )
        .where((user) => user.id.trim().isNotEmpty && !user.isInRoom)
        .toList();
  }

  List<AudioRoomSeatModel> _buildFallbackAudioSeats() {
    final maxSeats = _readSeatConfig(_roomData);
    final seats = <AudioRoomSeatModel>[_pinHostToFirstSeat(const [])];
    var seatNo = 2;
    final hostUserId = receiverId.value.trim();

    for (final viewer in liveViewers) {
      if (seatNo > maxSeats) break;
      if (viewer['isHost'] == true) continue;
      final viewerId =
          viewer['targetId']?.toString() ?? viewer['id']?.toString() ?? '';
      if (_isSameRoomUser(viewerId, hostUserId)) continue;
      seats.add(
        AudioRoomSeatModel(
          seatNo: seatNo,
          userId: viewerId,
          name: viewer['name']?.toString() ?? 'Member',
          avatarUrl: viewer['avatarUrl']?.toString(),
          diamonds: 0,
          accountRole: normalizeUserRole(viewer['role']?.toString()),
        ),
      );
      seatNo++;
    }

    while (seatNo <= maxSeats) {
      seats.add(AudioRoomSeatModel.empty(seatNo));
      seatNo++;
    }
    return seats;
  }

  bool _isApiSuccess(Map<String, dynamic>? response) {
    return response?['statusCode'] == 1 || response?['success'] == true;
  }

  void _showRoomApiError(
    String title,
    Map<String, dynamic>? response,
    String fallback,
  ) {
    _showRoomToast(
      title,
      _seatManageErrorMessage(response, fallback),
      isError: true,
    );
  }

  String _seatManageErrorMessage(
    Map<String, dynamic>? response,
    String fallback,
  ) {
    final data = response?['data'];
    final code =
        (response?['code'] ??
                response?['errorCode'] ??
                response?['error_code'] ??
                (data is Map
                    ? (data['code'] ?? data['errorCode'] ?? data['error_code'])
                    : null))
            ?.toString()
            .trim()
            .toUpperCase();

    switch (code) {
      case 'CANNOT_REMOVE_HOST_SEAT':
        return 'The host seat cannot be cleared this way.';
      case 'SEAT_OCCUPIED':
        return 'That seat is already taken.';
      case 'SEAT_LOCKED':
        return 'This seat is locked by the host/admin';
      case 'USER_NOT_ON_SEAT':
        return 'This user is not on that seat.';
      case 'USER_ALREADY_SEATED':
        return 'This user is already on a seat.';
      case 'NOT_IN_ROOM':
        return 'This user is not in the room.';
      case 'NOT_HOST':
      case 'FORBIDDEN':
        return 'Only the host or room admin can do this.';
      case 'INVALID_ACTION':
        return 'This seat action is not supported yet.';
    }

    final message = response?['message']?.toString().trim();
    if (message != null && message.toUpperCase().contains('SEAT_LOCKED')) {
      return 'This seat is locked by the host/admin';
    }
    if (message != null && message.toLowerCase().contains('immunity')) {
      final lower = message.toLowerCase();
      if (lower.contains('mute')) {
        return 'SVIP members cannot be muted by the host.';
      }
      return 'SVIP members cannot be kicked by moderators.';
    }
    if (message != null && message.isNotEmpty) return message;
    return fallback;
  }

  Future<void> toggleFollowHost() async {
    if (isHost.value) return;
    final targetId = receiverId.value.trim();
    if (targetId.isEmpty) {
      _showRoomToast(
        'Follow',
        'Host profile is not available for this room.',
        isError: true,
      );
      return;
    }

    final action = isFollowingHost.value ? 'unfollow' : 'follow';
    final response = await _authRepo.followUnfollow(
      targetId: targetId,
      action: action,
      isShowLoader: true,
    );

    if (response != null && response['statusCode'] == 1) {
      final data = response['data'];
      final following = data is Map
          ? data['isFollowing'] == true
          : action == 'follow';
      isFollowingHost.value = following;
      _showRoomToast(
        following ? 'Following' : 'Unfollowed',
        following
            ? 'You are now following ${hostName.value}.'
            : 'You unfollowed ${hostName.value}.',
      );
      return;
    }

    _showRoomToast(
      'Follow',
      response?['message']?.toString() ?? 'Unable to update follow status.',
      isError: true,
    );
  }

  /// Opens PK Battle host selection — pick a live audio/video host, then invite.
  ///
  /// Never auto-starts a battle. Seat-badge follower joins still use
  /// [joinFollowerPkFromSeat].
  void openPkBattle() => openPkV1Arena();

  /// Opens the host-vs-host PK arena on the eligible-hosts selection screen.
  /// Once a battle starts, the arena pops and this live room converts to PK UI.
  void openPkV1Arena() {
    if (isInRoomPkActive) {
      _showRoomToast(
        'PK Battle',
        'A PK battle is already in progress in this room.',
        isWarning: true,
      );
      return;
    }
    final roomApiId = audioRoomApiId.trim().isNotEmpty
        ? audioRoomApiId.trim()
        : roomId.value.trim();
    if (roomApiId.isEmpty) {
      _showRoomToast(
        'PK Battle',
        'Room id is missing. Rejoin the room and try again.',
        isError: true,
      );
      return;
    }

    // Keep a shared controller so the in-room overlay can reuse the same session.
    final pk = PkV1Coordinator.ensureController();
    pk.bindLiveRoomContext(
      roomId: roomApiId,
      name: hostName.value,
      avatar: hostAvatarUrl.value,
    );
    // Always reopen on the host-selection list (never auto-start).
    pk.prepareHostSelection();

    Get.toNamed(
      Routes.PK_V1_ARENA,
      arguments: {
        'roomId': roomApiId,
        'room_id': roomApiId,
        'selfName': hostName.value,
        'selfAvatar': hostAvatarUrl.value ?? '',
        'selectionOnly': true,
      },
    );
  }

  /// If `/gifts/send` returns a nested `pkBattle` score block during PK, apply it.
  void _applyPkBattleFromEconomyGiftResponse(Map<String, dynamic>? response) {
    if (response == null || !Get.isRegistered<PkV1Controller>()) return;
    if (!isInRoomPkActive) return;
    Map<String, dynamic>? data;
    final rawData = response['data'];
    if (rawData is Map) {
      data = Map<String, dynamic>.from(rawData);
    } else if (response.containsKey('pkBattle') ||
        response.containsKey('pk_battle')) {
      data = response;
    }
    if (data == null) return;
    try {
      Get.find<PkV1Controller>().applyEconomyGiftPkBattle(data);
    } catch (_) {}
  }

  /// True when host-vs-host PK should replace the seat grid in this room.
  bool get isInRoomPkActive {
    // Bridge flag is always readable by Obx (stable rebuild trigger).
    if (PkLiveRoomBridge.isActive.value || isPkBattleActive.value) {
      if (!Get.isRegistered<PkV1Controller>()) return true;
      final pk = Get.find<PkV1Controller>();
      return pk.stage.value == PkArenaStage.battling ||
          pk.stage.value == PkArenaStage.starting ||
          pk.stage.value == PkArenaStage.finished;
    }
    if (!Get.isRegistered<PkV1Controller>()) return false;
    final pk = Get.find<PkV1Controller>();
    if (!pk.embeddedInLiveRoom.value) return false;
    return pk.stage.value == PkArenaStage.battling ||
        pk.stage.value == PkArenaStage.starting ||
        pk.stage.value == PkArenaStage.finished;
  }

  void setPkBattleActive(bool active) {
    isPkBattleActive.value = active;
    PkLiveRoomBridge.setActive(active);
    if (active) {
      _syncPkLocalAudience();
    }
  }

  /// Audience side of a host PK.
  ///
  /// Only the two hosts get the invite, accept and RTC bridge events, so a
  /// viewer's room never switched to the PK split and kept showing just its
  /// own host. Viewers now look up the room's running PK every few seconds
  /// and open it, which mounts both host panes and plays both cameras. This
  /// runs in live streams, video rooms and audio rooms.
  void _startViewerPkWatch() {
    _viewerPkPollTimer?.cancel();
    _viewerPkPollTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => unawaited(_pollViewerPk()),
    );
    Future.delayed(const Duration(seconds: 1), () {
      if (!isClosed) unawaited(_pollViewerPk());
    });
  }

  /// Backend room ids a host uses for PK, most likely first.
  List<String> get _viewerPkRoomIds {
    final ids = <String>[];
    for (final raw in [audioRoomApiId, roomId.value, liveStreamingApiId]) {
      final id = raw.trim();
      if (id.isNotEmpty && !ids.contains(id)) ids.add(id);
    }
    return ids;
  }

  /// Points the shared PK controller at this room.
  void bindPkRoom(PkV1Controller pk, {String? room}) {
    final ids = _viewerPkRoomIds;
    if (ids.isEmpty) return;
    pk.bindLiveRoomContext(
      roomId: room ?? ids.first,
      name: hostName.value,
      avatar: hostAvatarUrl.value,
      hostId: _resolvedHostId(),
    );
  }

  /// Opens the battle this room is in now, if there is one.
  Future<void> openRunningPk() => _pollViewerPk();

  /// A host needs this only after coming back to a room whose PK still runs.
  /// While inviting or accepting, the invite flow opens the battle itself.
  bool get _mayLookUpPk {
    if (isClosed || isInRoomPkActive) return false;
    if (!isHost.value) return true;
    final pk = PkV1Coordinator.ensureController();
    return pk.session.value == null && pk.stage.value == PkArenaStage.selecting;
  }

  Future<void> _pollViewerPk() async {
    if (_viewerPkPollInFlight || !_mayLookUpPk) return;
    _viewerPkPollInFlight = true;
    try {
      // Created up front so PK events reach this viewer without the lookup.
      final pk = PkV1Coordinator.ensureController();
      if (pk.session.value == null) bindPkRoom(pk);
      for (final room in _viewerPkRoomIds) {
        final body = await _viewerPkRepo
            .getActivePk(roomId: room)
            .timeout(const Duration(seconds: 8), onTimeout: () => null);
        if (!_mayLookUpPk) return;
        final battleId = activeBattleIdFromRoomPk(body);
        if (battleId.isEmpty) continue;
        bindPkRoom(pk, room: room);
        // Not started yet or a failed request: the next tick tries again.
        await pk.watchRoomBattle(battleId, activeBody: body);
        return;
      }
    } catch (e) {
      debugPrint('Viewer PK lookup failed — $e');
    } finally {
      _viewerPkPollInFlight = false;
    }
  }

  /// Leaving mid-PK must not carry that battle into the next room.
  void _closeViewerPk() {
    _viewerPkPollTimer?.cancel();
    _viewerPkPollTimer = null;
    if (!Get.isRegistered<PkV1Controller>()) return;
    try {
      final pk = Get.find<PkV1Controller>();
      if (pk.session.value != null || pk.embeddedInLiveRoom.value) {
        pk.clearEmbeddedBattle();
      }
    } catch (_) {}
  }

  void joinFollowerPkFromSeat(AudioRoomSeatModel seat) {
    final battle = seat.pkBattle;
    final roomApiId = audioRoomApiId.trim();
    if (battle == null || battle.battleId.isEmpty || roomApiId.isEmpty) return;
    Get.toNamed(
      Routes.PK_BATTLE,
      arguments: {
        'mode': 'audio_follower_pk',
        'room_id': roomApiId,
        'battle_id': battle.battleId,
        'join_from_room': true,
        'title': streamTitle.value,
        'name': hostName.value,
      },
    );
  }

  Future<void> shareRoom() async {
    final shareId = isLiveStreamingSession
        ? (liveStreamingApiId.trim().isNotEmpty
              ? liveStreamingApiId.trim()
              : roomId.value.trim())
        : (audioRoomApiId.isNotEmpty ? audioRoomApiId : roomId.value.trim());
    if (shareId.isEmpty) {
      _showRoomToast(
        'Share unavailable',
        'Room id is missing. Please try again after reconnecting.',
        isError: true,
      );
      return;
    }

    var roomUrl = 'https://qobo.live/room/$shareId';
    final response = await _roomRepo.getShareLink(
      roomId: shareId,
      isShowLoader: false,
    );
    if (_isApiSuccess(response)) {
      final data = response?['data'];
      if (data is Map) {
        final backendLink =
            data['link']?.toString() ??
            data['url']?.toString() ??
            data['shareUrl']?.toString();
        if (backendLink != null && backendLink.trim().isNotEmpty) {
          roomUrl = backendLink.trim();
        }
      }
    }

    final title = streamTitle.value.trim().isNotEmpty
        ? streamTitle.value.trim()
        : hostName.value.trim().isNotEmpty
        ? "${hostName.value.trim()}'s room"
        : 'Qobo live room';
    final text = 'Join $title on Qobo1Live\n$roomUrl';
    await Clipboard.setData(ClipboardData(text: roomUrl));
    await SharePlus.instance.share(ShareParams(text: text, subject: title));
    _showRoomToast('Share', 'Room link is ready to share.');
  }

  void toggleMic() {
    if (isLiveStreamingSession) {
      final nextMuted = !isMicMuted.value;
      isMicMuted.value = nextMuted;
      try {
        unawaited(ZegoExpressEngine.instance.muteMicrophone(nextMuted));
      } catch (_) {}
      return;
    }
    try {
      final mic =
          ZegoUIKitPrebuiltLiveStreamingController().audioVideo.microphone;
      mic.switchState();
      isMicMuted.value = !mic.localState;
    } catch (_) {
      isMicMuted.value = !isMicMuted.value;
    }
  }

  void toggleCamera() {
    if (!isVideoRoom) return;
    if (isHost.value && isInRoomPkActive && !isCameraOff.value) {
      _showRoomToast(
        'PK Battle',
        'Camera stays on during a PK battle.',
        isWarning: true,
      );
      return;
    }
    if (isLiveStreamingSession) {
      isCameraOff.toggle();
      return;
    }
    try {
      // Party video rooms use the group-call Zego engine (not live-streaming).
      if (isAudioVideoRoom) {
        final userId = ZegoUIKit().getLocalUser().id;
        final isOn = ZegoUIKit().getCameraStateNotifier(userId).value;
        unawaited(setPartyCamera(!isOn));
        return;
      }
      final camera =
          ZegoUIKitPrebuiltLiveStreamingController().audioVideo.camera;
      camera.switchState();
      isCameraOff.value = !camera.localState;
    } catch (_) {
      isCameraOff.value = !isCameraOff.value;
    }
  }

  /// Reads the live mic and speaker so the More sheet can show the real state.
  void syncDockAudioState() {
    if (isLiveStreamingSession) return;
    final userId = ZegoUIKit().getLocalUser().id;
    if (userId.isEmpty || !isZegoConnected.value) return;
    isMicMuted.value = !ZegoUIKit().getMicrophoneStateNotifier(userId).value;
    dockSpeakerMode.value = _dockSpeakerModeFor(
      ZegoUIKit().getAudioOutputDeviceNotifier(userId).value,
    );
  }

  String _dockSpeakerModeFor(ZegoUIKitAudioRoute route) {
    if (route == ZegoUIKitAudioRoute.headphone ||
        route == ZegoUIKitAudioRoute.bluetooth ||
        route == ZegoUIKitAudioRoute.airPlay ||
        route == ZegoUIKitAudioRoute.externalUSB) {
      return 'headset';
    }
    if (route == ZegoUIKitAudioRoute.speaker) return 'speaker';
    return 'off';
  }

  /// Same mic toggle the room dock used, for the More sheet.
  void toggleDockMic() {
    if (isLiveStreamingSession) {
      toggleMic();
      return;
    }
    final userId = ZegoUIKit().getLocalUser().id;
    if (userId.isEmpty || !isZegoConnected.value) return;
    final isOn = ZegoUIKit().getMicrophoneStateNotifier(userId).value;
    ZegoUIKit().turnMicrophoneOn(!isOn, muteMode: true);
    isMicMuted.value = isOn;
  }

  /// Same speaker toggle the audio/video dock used.
  void toggleDockSpeaker() {
    if (isLiveStreamingSession) {
      final nextOn = dockSpeakerMode.value != 'speaker';
      dockSpeakerMode.value = nextOn ? 'speaker' : 'off';
      unawaited(ZegoExpressEngine.instance.setAudioRouteToSpeaker(nextOn));
      return;
    }
    final userId = ZegoUIKit().getLocalUser().id;
    if (userId.isEmpty || !isZegoConnected.value) return;
    final route = ZegoUIKit().getAudioOutputDeviceNotifier(userId).value;
    if (route == ZegoUIKitAudioRoute.headphone ||
        route == ZegoUIKitAudioRoute.bluetooth ||
        route == ZegoUIKitAudioRoute.airPlay ||
        route == ZegoUIKitAudioRoute.externalUSB) {
      dockSpeakerMode.value = 'headset';
      return;
    }
    final isSpeaker = route == ZegoUIKitAudioRoute.speaker;
    ZegoUIKit().setAudioOutputToSpeaker(!isSpeaker);
    dockSpeakerMode.value = isSpeaker ? 'off' : 'speaker';
  }

  /// Same camera toggle the room dock used.
  void toggleDockCamera() {
    if (!isVideoRoom) return;
    if (isHost.value && isInRoomPkActive && !isCameraOff.value) {
      _showRoomToast(
        'PK Battle',
        'Camera stays on during a PK battle.',
        isWarning: true,
      );
      return;
    }
    if (isLiveStreamingSession) {
      toggleCamera();
      return;
    }
    final userId = ZegoUIKit().getLocalUser().id;
    if (userId.isEmpty || !isZegoConnected.value) return;
    final isOn = ZegoUIKit().getCameraStateNotifier(userId).value;
    unawaited(setPartyCamera(!isOn));
  }

  /// Flip the camera for whichever room engine is open.
  void flipDockCamera() {
    if (isLiveStreamingSession) {
      flipLiveCamera();
      return;
    }
    flipGroupCallCamera();
  }

  /// Flip front/back camera for video party rooms.
  void flipGroupCallCamera() {
    if (!isVideoRoom || !isAudioVideoRoom) return;
    try {
      final userId = ZegoUIKit().getLocalUser().id;
      final isFront = ZegoUIKit()
          .getUseFrontFacingCameraStateNotifier(userId)
          .value;
      unawaited(ZegoUIKit().useFrontFacingCamera(!isFront));
    } catch (_) {}
  }

  /// Flip front/back camera for Express Go Live host.
  void flipLiveCamera() {
    if (!isLiveStreamingSession || !isHost.value) return;
    final next = !isFrontCamera.value;
    isFrontCamera.value = next;
    try {
      unawaited(ZegoExpressEngine.instance.useFrontCamera(next));
    } catch (_) {
      isFrontCamera.value = !next;
    }
  }

  void leaveRoom() {
    _luckyTapSound.close();
    if (isHost.value) {
      if (isAudioVideoRoom) {
        confirmEndRoom();
      } else {
        confirmEndLiveStream();
      }
      return;
    }
    if (isActingHost) {
      unawaited(_confirmActingHostExit());
      return;
    }
    _leaveAsGuest();
  }

  void _leaveAsGuest() {
    if (_exitReported) return;
    _stopSeatRefreshPolling();
    unawaited(_reportAudioVideoRoomExit());
    Get.back();
  }

  /// The admin runs the room now, so the last one to go closes it.
  Future<void> _confirmActingHostExit() async {
    final canLeave = hasOtherRoomAdmin;
    final choice = await CommonAppDialog.showGet<String>(
      title: canLeave ? 'Leave audio room?' : 'End audio room?',
      message: canLeave
          ? 'The host is away. Another admin can keep the room open, or you '
                'can end it for everyone.'
          : 'The host is away and you are the only admin. Leaving will end '
                'the room for everyone.',
      icon: Icons.meeting_room_rounded,
      iconAccent: AdminAgencyUi.rose,
      actions: [
        if (canLeave)
          const CommonAppDialogAction(
            label: 'Leave Room',
            isPrimary: true,
            result: 'leave',
          )
        else
          const CommonAppDialogAction(label: 'Cancel'),
        const CommonAppDialogAction(
          label: 'End Room',
          isDestructive: true,
          result: 'end',
        ),
        if (canLeave) const CommonAppDialogAction(label: 'Cancel'),
      ],
    );
    if (choice == 'leave') _leaveAsGuest();
    if (choice == 'end') await endRoomForEveryone();
  }

  Future<void> _confirmLeaveRoomToAdmin() async {
    final choice = await CommonAppDialog.showGet<String>(
      title: 'Leave audio room?',
      message:
          'Your admin can keep the room open while you are away, or you can '
          'end it for everyone.',
      icon: Icons.meeting_room_rounded,
      iconAccent: AdminAgencyUi.rose,
      actions: const [
        CommonAppDialogAction(
          label: 'Leave Room',
          isPrimary: true,
          result: 'leave',
        ),
        CommonAppDialogAction(
          label: 'End Room',
          isDestructive: true,
          result: 'end',
        ),
        CommonAppDialogAction(label: 'Cancel'),
      ],
    );
    if (choice == 'leave') await leaveRoomToAdmin();
    if (choice == 'end') await endRoomForEveryone();
  }

  /// The host goes, the room stays open with its admin.
  Future<void> leaveRoomToAdmin() async {
    if (_exitReported || _leavingToAdmin) return;
    // A seat refresh meanwhile says the host is away; that must not rejoin.
    _leavingToAdmin = true;
    final response = await _roomRepo.leaveRoomToAdmin(roomId: audioRoomApiId);
    if (_exitReported || isClosed) return;
    if (!_isApiSuccess(response)) {
      _leavingToAdmin = false;
      // The admin may have just left. Nothing is closed without asking.
      _showRoomApiError('Leave room', response, 'Unable to leave this room.');
      unawaited(loadAudioRoomSeats());
      return;
    }
    _hostEndConfirmed = true;
    _exitReported = true;
    _stopSeatRefreshPolling();
    Get.back();
  }

  void confirmEndRoom() {
    if (canLeaveRoomToAdmin) {
      unawaited(_confirmLeaveRoomToAdmin());
      return;
    }
    final isVideo = isVideoRoom;
    final title = isVideo ? 'End video room?' : 'End audio room?';
    final body = isVideo
        ? 'This will end the video room for everyone and close the session.'
        : 'This will end the audio room for everyone and close the session.';
    CommonAppDialog.showGet(
      title: title,
      message: body,
      icon: Icons.meeting_room_rounded,
      iconAccent: AdminAgencyUi.rose,
      actions: [
        const CommonAppDialogAction(label: 'Cancel'),
        CommonAppDialogAction(
          label: 'End Room',
          isPrimary: true,
          isDestructive: true,
          onPressed: endRoomForEveryone,
        ),
      ],
    );
  }

  void confirmEndLiveStream() {
    CommonAppDialog.showGet(
      title: 'End live stream?',
      message:
          'This will end your live stream for all viewers and close the session.',
      icon: Icons.videocam_off_rounded,
      iconAccent: AdminAgencyUi.rose,
      actions: [
        const CommonAppDialogAction(label: 'Cancel'),
        CommonAppDialogAction(
          label: 'End Live',
          isPrimary: true,
          isDestructive: true,
          onPressed: endLiveStreamForEveryone,
        ),
      ],
    );
  }

  Future<void> endLiveStreamForEveryone() async {
    _luckyTapSound.close();
    if (_exitReported) return;
    final liveStreamingId = liveStreamingApiId;
    Map<String, dynamic>? response;

    final endedAt = DateTime.now().toUtc();
    final startedAt = _resolveLiveStartedAtUtc();
    final durationSeconds = endedAt
        .difference(startedAt)
        .inSeconds
        .clamp(0, 1 << 31);

    // Ensure host is present in joins analytics.
    final hostId = _currentUserId();
    if (hostId.isNotEmpty && !_liveJoinRecords.containsKey(hostId)) {
      _liveJoinRecords[hostId] = {
        'userId': hostId,
        'userName': hostName.value,
        'role': 'host',
        'joinedAt': startedAt.toIso8601String(),
        'leftAt': endedAt.toIso8601String(),
        'watchDurationSeconds': durationSeconds,
      };
    } else if (hostId.isNotEmpty) {
      final existing = _liveJoinRecords[hostId]!;
      _liveJoinRecords[hostId] = {
        ...existing,
        'role': 'host',
        'leftAt': endedAt.toIso8601String(),
        'watchDurationSeconds': durationSeconds,
      };
    }

    final joins = _liveJoinRecords.values
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
    final uniqueViewers = joins
        .where((j) => j['role']?.toString() != 'host')
        .map((j) => j['userId']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet()
        .length;
    final peak = _peakAudienceCount > 0 ? _peakAudienceCount : uniqueViewers;
    final diamonds = sessionEarnings.displayCoins;

    // Live streaming and audio/video rooms use different backend resources.
    // Keep this path isolated so closing a Go Live stream never calls room APIs.
    if (liveStreamingId.isNotEmpty) {
      try {
        response = await _roomRepo.endLiveStreaming(
          liveStreamingId: liveStreamingId,
          startedAt: startedAt.toIso8601String(),
          endedAt: endedAt.toIso8601String(),
          durationSeconds: durationSeconds,
          peakViewerCount: peak,
          uniqueViewerCount: uniqueViewers,
          joins: joins,
          isShowLoader: true,
        );
      } catch (_) {
        response = null;
      }
    }

    final apiConfirmed = liveStreamingId.isNotEmpty && _isApiSuccess(response);
    final data = response?['data'];
    final summaryDuration = data is Map
        ? (int.tryParse(data['durationSeconds']?.toString() ?? '') ??
              durationSeconds)
        : durationSeconds;
    final summaryUnique = data is Map
        ? (int.tryParse(data['uniqueViewerCount']?.toString() ?? '') ??
              uniqueViewers)
        : uniqueViewers;

    await LiveStreamEndSummaryDialog.show(
      durationSeconds: summaryDuration,
      uniqueViewers: summaryUnique,
      peakViewers: peak,
      diamondsEarned: diamonds,
    );

    await _closeLiveStreamLocally();

    if (apiConfirmed) return;

    final fallback = liveStreamingId.isEmpty
        ? 'Live stream id was missing, but the stream was closed on this device.'
        : 'Backend could not confirm the end request, but the stream was closed on this device.';
    _showRoomToast(
      'Live stream closed',
      response?['message']?.toString() ?? fallback,
      isWarning: true,
    );
  }

  DateTime _resolveLiveStartedAtUtc() {
    if (_apiLiveStartedAtUtc != null) return _apiLiveStartedAtUtc!;

    Map<String, dynamic>? asMap(dynamic value) {
      if (value is Map) return Map<String, dynamic>.from(value);
      return null;
    }

    final nested =
        asMap(_roomData['room']) ??
        asMap(_roomData['liveStreaming']) ??
        asMap(_roomData['live_streaming']);
    final raw =
        readRoomField(_roomData, const [
          'startedAt',
          'started_at',
          'createdAt',
          'created_at',
        ]) ??
        (nested == null
            ? null
            : readRoomField(nested, const [
                'startedAt',
                'started_at',
                'createdAt',
                'created_at',
              ]));
    final parsed = DateTime.tryParse(raw ?? '');
    return parsed?.toUtc() ?? _liveScreenOpenedAtUtc;
  }

  Future<void> _closeLiveStreamLocally() async {
    _exitReported = true;
    _stopSeatRefreshPolling();
    if (Get.isDialogOpen == true) {
      Get.back();
    }
    if (Get.isBottomSheetOpen == true) {
      Get.back();
    }
    await Future<void>.delayed(const Duration(milliseconds: 80));
    final poppedLiveRoute = _popLiveBroadcastRoute();
    if (!poppedLiveRoute) {
      Get.offAllNamed(Routes.BOTTOM_NAV);
    }
  }

  bool _popLiveBroadcastRoute() {
    final navigator = Get.key.currentState;
    if (navigator == null) return false;

    if (Get.currentRoute == Routes.LIVE_BROADCAST) {
      if (!navigator.canPop()) return false;
      navigator.pop();
      return true;
    }

    var removedLiveBroadcast = false;
    if (navigator.canPop()) {
      navigator.popUntil((route) {
        if (route.settings.name == Routes.LIVE_BROADCAST) {
          removedLiveBroadcast = true;
          return false;
        }
        return removedLiveBroadcast || route.isFirst;
      });
    }

    // If GetX/Zego placed the page on an unnamed route, still leave the
    // current live screen after the backend confirms the stream has ended.
    if (!removedLiveBroadcast && navigator.canPop()) {
      navigator.pop();
      return true;
    }

    return removedLiveBroadcast;
  }

  Future<void> endRoomForEveryone() async {
    _luckyTapSound.close();
    if (_exitReported) return;
    final backendRoomId = audioRoomApiId;
    if (backendRoomId.isEmpty) {
      Get.back();
      _showRoomToast(
        'End room',
        'Room id is missing, so this room cannot be ended.',
        isError: true,
      );
      return;
    }

    final response = await _roomRepo.endRoom(
      roomId: backendRoomId,
      isShowLoader: true,
    );

    // `room_closed` can arrive before this reply and has closed the page.
    if (_exitReported) return;

    if (_isApiSuccess(response)) {
      _hostEndConfirmed = true;
      _exitReported = true;
      _stopSeatRefreshPolling();
      if (Get.isDialogOpen == true) Get.back();
      Get.back();
      return;
    }

    if (Get.isDialogOpen == true) Get.back();
    _showRoomApiError('End room', response, 'Unable to end this room.');
  }

  /// Ends a host room only after Zego's hang-up confirmation was accepted.
  ///
  /// This deliberately does not navigate; returning `true` lets the prebuilt
  /// call widget perform its normal, single route exit.
  Future<bool> endRoomAfterConfirmedHangUp() async {
    _luckyTapSound.close();
    if (!isHost.value || !_isAudioVideoRoomPayload()) return true;
    if (_exitReported) return true;

    final backendRoomId = audioRoomApiId;
    if (backendRoomId.isEmpty) {
      _showRoomToast(
        'End room',
        'Room id is missing, so this room cannot be ended.',
        isError: true,
      );
      return false;
    }

    final response = await _roomRepo.endRoom(
      roomId: backendRoomId,
      isShowLoader: true,
    );
    if (!_isApiSuccess(response)) {
      _showRoomApiError('End room', response, 'Unable to end this room.');
      return false;
    }

    _exitReported = true;
    _hostEndConfirmed = true;
    _stopSeatRefreshPolling();
    return true;
  }

  void reportRoomExit() {
    // Host room termination must only happen through an explicit confirmed
    // action, never from Zego lifecycle/rebuild callbacks.
    if (isHost.value) return;
    unawaited(_reportAudioVideoRoomExit());
  }

  String get liveStreamingApiId {
    // The Zego channel now runs on the backend room id, so the
    // `/api/live-streaming/end` resource id must be read from the dedicated
    // liveStreamingId keys before any Zego channel keys.
    final apiId = _firstNonEmpty(_roomData, const [
      'liveStreamingId',
      'livestreamingId',
      'live_streaming_id',
      'liveStreamId',
      'live_id',
      'liveId',
    ]);
    return (apiId ?? _extractStreamingId(_roomData) ?? roomId.value).trim();
  }

  /// Reports audience leave for group-call rooms and live streams so backend
  /// viewer/heat counts stay in sync with joins.
  Future<void> _reportAudioVideoRoomExit() async {
    if (isHost.value || _exitReported) return;
    _exitReported = true;
    _stopSeatRefreshPolling();

    if (isLiveStreamingSession) {
      final liveId = liveStreamingApiId.trim();
      final backendRoomId = _extractBackendRoomId(_roomData);
      await _roomRepo.leaveLiveStreaming(
        roomId: backendRoomId,
        liveStreamingId: liveId.isNotEmpty ? liveId : null,
        isShowLoader: false,
      );
      return;
    }

    final backendRoomId = _extractBackendRoomId(_roomData);
    if (backendRoomId == null || backendRoomId.trim().isEmpty) return;

    await _roomRepo.leaveRoom(roomId: backendRoomId, isShowLoader: false);
  }

  bool _isLiveStreamPayloadType(String? type) {
    return type == 'live_stream' ||
        type == 'livestream' ||
        type == 'live-stream';
  }

  /// Party rooms (AUDIO/VIDEO) use group-call UI. Live streams use the separate
  /// live-streaming UI. Navigation `roomType` AUDIO/VIDEO wins when the create
  /// API omits `type` / `roomId` keys; explicit `live_stream` payload still
  /// forces live UI for list/push joins that pass a generic VIDEO nav type.
  bool _isAudioVideoRoomPayload() {
    final type = readRoomField(_roomData, ['type', 'roomType'])?.toLowerCase();
    if (_isLiveStreamPayloadType(type)) return false;

    final nav = _normalizedNavRoomType;
    if (nav == 'LIVE_STREAM' || nav == 'LIVESTREAM') return false;
    if (nav == 'AUDIO' || nav == 'VIDEO') return true;

    return type == 'audio' || type == 'video';
  }

  @override
  void onClose() {
    _luckyTapSound.close();
    _luckySession?.dispose();
    _pkActiveWorker?.dispose();
    _pkActiveWorker = null;
    _pkAudienceWorker?.dispose();
    _viewerPhotoWorker?.dispose();
    _closeViewerPk();
    LuckyDemoCelebration.dismiss();
    LuckyGiftTrail.dismiss();
    CoinFlyOverlay.dismiss();
    AvatarFlyOverlay.dismiss();
    _stopSeatRefreshPolling();
    _stopSessionEarningsPolling();
    _stopJoinRequestPolling();
    _stopSeatRequestPolling();
    _stopContinuousHeartReactions();
    _stopLiveDurationTimer();
    _promptedJoinRequestIds.clear();
    _promptedSeatRequestIds.clear();
    _knownFloorAudienceIds.clear();
    _floorAudienceHydrated = false;
    _unbindSeatRequestSocket();
    _portalLockAll = false;
    _portalLockedSeatNos.clear();
    _unbindRoomBackgroundSocket();
    _vipEntrancePlayedUserIds.clear();
    _vipSeatEntranceBaselineReady = false;
    VipEntranceOverlay.dismiss();
    _messageSub?.cancel();
    _peerChatSub?.cancel();
    _pkEarningsWorker?.dispose();
    _pkChatRelay.stop();
    _stopAudioPkPeer();
    _userSub?.cancel();
    _mediaSub?.cancel();
    _giftCelebrationTracker.reset();
    GiftCelebrationOverlay.dismiss();
    EmojiCelebrationOverlay.dismiss();
    for (final timer in _seatEmojiTimers.values) {
      timer.cancel();
    }
    _seatEmojiTimers.clear();
    activeSeatEmojis.clear();
    if (_viewerCountListener != null) {
      try {
        ZegoUIKitPrebuiltLiveStreamingController().user.countNotifier
            .removeListener(_viewerCountListener!);
      } catch (_) {}
    }
    chatTextController.dispose();
    super.onClose();
  }
}
