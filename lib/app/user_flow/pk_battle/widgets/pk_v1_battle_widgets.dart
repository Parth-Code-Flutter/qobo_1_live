import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zego_express_engine/zego_express_engine.dart' as express;
import 'package:get/get.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/controllers/live_broadcast_controller.dart';
import 'package:qobo_one_live/constants/color_constants.dart';
import 'package:qobo_one_live/utils/app_widgets/app_user_avatar.dart';
import 'package:qobo_one_live/utils/app_widgets/role_badge.dart';
import 'package:qobo_one_live/utils/app_widgets/safe_network_avatar.dart';
import 'package:qobo_one_live/utils/text_utils/app_text.dart';
import 'package:qobo_one_live/utils/text_utils/text_styles.dart';
import 'package:qobo_one_live/utils/zego_live_id_utils.dart';
import 'package:zego_uikit/zego_uikit.dart';

/// One host's slot in the PK split view.
///
/// When [hostUserId] is set, renders a live Zego camera feed (same session) with
/// avatar fallback; otherwise shows the accent avatar tile.
class PkHostVideoTile extends StatelessWidget {
  const PkHostVideoTile({
    super.key,
    required this.name,
    required this.avatarUrl,
    required this.accent,
    required this.alignEnd,
    this.hostUserId,
  });

  final String name;
  final String? avatarUrl;
  final Color accent;
  final bool alignEnd;
  final String? hostUserId;

  @override
  Widget build(BuildContext context) {
    final userId = hostUserId?.trim() ?? '';
    if (userId.isNotEmpty) {
      return Container(
        margin: const EdgeInsets.all(4),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: accent.withValues(alpha: 0.5)),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            PkHostLiveVideoFill(
              userId: userId,
              name: name,
              imageUrl: avatarUrl,
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    accent.withValues(alpha: 0.22),
                    Colors.black.withValues(alpha: 0.45),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 8,
              right: 8,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: Colors.black.withValues(alpha: 0.4),
                ),
                child: RoleBadgeLine(
                  alignEnd: alignEnd,
                  label: SemiBoldText(
                    text: name.isEmpty ? 'Host' : name,
                    fontSize: TextStyles.k12FontSize,
                    color: kColorWhite,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  badge: RoleBadge(
                    role: 'host',
                    userId: userId,
                    compact: true,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            accent.withValues(alpha: 0.28),
            Colors.black.withValues(alpha: 0.35),
          ],
        ),
        border: Border.all(color: accent.withValues(alpha: 0.5)),
      ),
      child: Stack(
        children: [
          Center(
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: accent, width: 2),
              ),
              child: AppUserAvatar(
                name: name.isEmpty ? 'Host' : name,
                imageUrl: avatarUrl,
                size: 84,
                showFrame: true,
              ),
            ),
          ),
          Positioned(
            left: 8,
            right: 8,
            bottom: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: Colors.black.withValues(alpha: 0.4),
              ),
              child: RoleBadgeLine(
                alignEnd: alignEnd,
                label: SemiBoldText(
                  text: name.isEmpty ? 'Host' : name,
                  fontSize: TextStyles.k12FontSize,
                  color: kColorWhite,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                badge: RoleBadge(
                  role: 'host',
                  userId: userId,
                  compact: true,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Server-authoritative countdown pill with a "PK" flash badge.
class PkTimerPill extends StatelessWidget {
  const PkTimerPill({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFFFFC857), Color(0xFFFF3B5C)],
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.flash_on_rounded, color: Colors.white, size: 15),
          const SizedBox(width: 6),
          BoldText(text: text, fontSize: TextStyles.k14FontSize, color: kColorWhite),
        ],
      ),
    );
  }
}

/// Split score bar: Side A (left) vs Side B (right).
class PkScoreBar extends StatelessWidget {
  const PkScoreBar({
    super.key,
    required this.scoreA,
    required this.scoreB,
    required this.progressA,
    required this.leftColor,
    required this.rightColor,
  });

  final int scoreA;
  final int scoreB;
  final double progressA;
  final Color leftColor;
  final Color rightColor;

  @override
  Widget build(BuildContext context) {
    final clamped = progressA.clamp(0.05, 0.95);
    return Column(
      children: [
        Row(
          children: [
            BoldText(text: '$scoreA', fontSize: TextStyles.k14FontSize, color: leftColor),
            const Spacer(),
            BoldText(text: '$scoreB', fontSize: TextStyles.k14FontSize, color: rightColor),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            height: 14,
            child: Stack(
              children: [
                Row(
                  children: [
                    Expanded(
                      flex: (clamped * 1000).round(),
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              leftColor,
                              leftColor.withValues(alpha: 0.75),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: ((1 - clamped) * 1000).round(),
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              rightColor.withValues(alpha: 0.75),
                              rightColor,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                // Center energy glow (reference PK bar flash).
                Align(
                  alignment: Alignment((clamped * 2) - 1, 0),
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.white.withValues(alpha: 0.85),
                          blurRadius: 10,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Full-bleed Zego camera for PK host panes (live room / co-located streams).
class PkHostLiveVideoFill extends StatefulWidget {
  const PkHostLiveVideoFill({
    super.key,
    required this.userId,
    required this.name,
    this.imageUrl,
    this.preferLocalUser = false,
  });

  final String userId;
  final String name;
  final String? imageUrl;

  /// When true, bind the local Zego user (reliable self camera during PK).
  final bool preferLocalUser;

  @override
  State<PkHostLiveVideoFill> createState() => _PkHostLiveVideoFillState();
}

class _PkHostLiveVideoFillState extends State<PkHostLiveVideoFill> {
  bool _screenUtilReady = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ensureScreenUtil();
  }

  void _ensureScreenUtil() {
    if (_screenUtilReady) return;
    if (MediaQuery.maybeOf(context) == null) return;
    try {
      final _ = ZegoScreenUtil().screenWidth;
      _screenUtilReady = true;
    } catch (_) {
      try {
        ZegoScreenUtil.init(context);
        _screenUtilReady = true;
      } catch (_) {
        _screenUtilReady = false;
      }
    }
    if (_screenUtilReady && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    _ensureScreenUtil();

    if (!Get.isRegistered<LiveBroadcastController>()) {
      return _fallbackAvatar();
    }

    final controller = Get.find<LiveBroadcastController>();
    return Obx(() {
      // Rebuild when camera, room members, or the PK bridge changes.
      final _ = controller.isCameraOff.value;
      final __ = controller.zegoMediaUsersTick.value;
      final connected = controller.isZegoConnected.value;
      final bindLocalCamera = controller.isHost.value &&
          (widget.preferLocalUser ||
              controller.pkPaneIsLocalPublisher(widget.userId));
      final streamId = controller.pkExpressStreamIdForHost(widget.userId);

      // Audio-room PK stays voice-only — never mount live camera tiles.
      if (controller.isAudioRoom) {
        return _fallbackAvatar();
      }

      // Live streaming publishes on Zego Express. The full-screen feed is
      // hidden during PK, so each host pane has to show that Express video.
      if (controller.isLiveStreamingSession) {
        if (!connected && streamId.isEmpty && !bindLocalCamera) {
          return _fallbackAvatar();
        }
        if (bindLocalCamera || streamId.isNotEmpty) {
          return PkExpressHostVideo(
            key: ValueKey(
              'pk-live-${widget.userId}-$bindLocalCamera-$streamId',
            ),
            localPublisher: bindLocalCamera,
            streamId: streamId,
            fallback: _fallbackAvatar(),
          );
        }
        return _fallbackAvatar();
      }

      // Video-room opponent is in another Zego room. Play their relay here.
      // The local host stays on the party-room camera view below.
      if (controller.isVideoRoom &&
          !bindLocalCamera &&
          streamId.isNotEmpty) {
        return PkExpressHostVideo(
          key: ValueKey('pk-room-${widget.userId}-$streamId'),
          localPublisher: false,
          streamId: streamId,
          fallback: _fallbackAvatar(),
        );
      }

      if (!connected || !_screenUtilReady) {
        if (streamId.isNotEmpty && !bindLocalCamera) {
          return PkExpressHostVideo(
            key: ValueKey('pk-play-${widget.userId}-$streamId'),
            localPublisher: false,
            streamId: streamId,
            fallback: _fallbackAvatar(),
          );
        }
        return _fallbackAvatar();
      }

      ZegoUIKitUser? zegoUser;
      try {
        // Only the publishing host binds the local camera. Viewers on "their"
        // side must still see that room's host, not their own switched-off camera.
        if (bindLocalCamera) {
          final local = ZegoUIKit().getLocalUser();
          if (local.id.trim().isNotEmpty) {
            zegoUser = local;
          }
        }
        if (zegoUser == null) {
          final zegoId =
              ZegoLiveIdUtils.sanitizeUserId(widget.userId.trim());
          if (zegoId.isEmpty) {
            return _fallbackAvatar();
          }
          for (final user in ZegoUIKit().getAllUsers()) {
            final uid = ZegoLiveIdUtils.sanitizeUserId(user.id);
            if (user.id == zegoId || uid == zegoId) {
              zegoUser = user;
              break;
            }
          }
        }
      } catch (_) {
        zegoUser = null;
      }

      if (zegoUser == null) {
        if (streamId.isNotEmpty) {
          return PkExpressHostVideo(
            key: ValueKey('pk-play-${widget.userId}-$streamId'),
            localPublisher: false,
            streamId: streamId,
            fallback: _fallbackAvatar(),
          );
        }
        return _fallbackAvatar();
      }

      return ZegoAudioVideoView(
        user: zegoUser,
        borderRadius: 0,
        borderColor: Colors.transparent,
        backgroundBuilder: (context, size, user, extraInfo) {
          return _fallbackAvatar();
        },
        avatarConfig: ZegoAvatarConfig(
          // Same as the video-room seats: camera on top, avatar only when off.
          showInAudioMode: true,
          showSoundWavesInAudioMode: false,
          builder: (context, size, user, extraInfo) {
            return AppUserAvatar(
              name: widget.name,
              imageUrl: widget.imageUrl,
              frameSeed: widget.userId,
              size: (size.shortestSide * 0.42).clamp(24.0, 96.0),
              showFrame: true,
            );
          },
        ),
      );
    });
  }

  Widget _fallbackAvatar() {
    // Full-bleed pane fill (reference: video edge-to-edge — never a framed
    // crown avatar sitting in the middle of an empty box).
    final resolved = resolveUserAvatarUrl(widget.imageUrl);
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth.isFinite ? constraints.maxWidth : 200.0;
        final h = constraints.maxHeight.isFinite ? constraints.maxHeight : 320.0;
        return Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Color(0xFF120B1C)),
            if (resolved != null)
              Positioned.fill(
                child: SafeNetworkAvatar(
                  url: resolved,
                  size: w > h ? w : h,
                  fit: BoxFit.cover,
                  fallback: const ColoredBox(color: Color(0xFF1A1228)),
                ),
              )
            else
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      const Color(0xFF2A1840),
                      const Color(0xFF120B1C),
                      Colors.black.withValues(alpha: 0.95),
                    ],
                  ),
                ),
              ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.12),
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.62),
                  ],
                  stops: const [0, 0.4, 1],
                ),
              ),
            ),
            if (resolved == null)
              Center(
                child: AppUserAvatar(
                  name: widget.name,
                  imageUrl: widget.imageUrl,
                  frameSeed: widget.userId,
                  size: (w * 0.42).clamp(64.0, 110.0),
                  showFrame: true,
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Live-stream PK video. The battle hides the full-screen Express feed, so each
/// host pane renders its own canvas: the publisher's camera, or a played stream.
class PkExpressHostVideo extends StatefulWidget {
  const PkExpressHostVideo({
    super.key,
    required this.localPublisher,
    required this.streamId,
    required this.fallback,
  });

  final bool localPublisher;
  final String streamId;
  final Widget fallback;

  @override
  State<PkExpressHostVideo> createState() => _PkExpressHostVideoState();
}

class _PkExpressHostVideoState extends State<PkExpressHostVideo> {
  Widget? _view;
  int? _viewId;
  var _failed = false;
  var _playing = false;
  var _playError = 0;
  Worker? _streamWorker;
  Worker? _playWorker;
  Timer? _retryTimer;

  /// The room no longer reconnects for a camera that fails during PK.
  void _retrySoon() {
    if (_playError == 0 || (_retryTimer?.isActive ?? false)) return;
    _retryTimer = Timer(const Duration(seconds: 3), () {
      final viewId = _viewId;
      if (!mounted || _playing || viewId == null) return;
      unawaited(_attach(viewId));
    });
  }

  @override
  void initState() {
    super.initState();
    if (!widget.localPublisher && widget.streamId.trim().isEmpty) {
      _failed = true;
      return;
    }
    if (!widget.localPublisher &&
        Get.isRegistered<LiveBroadcastController>()) {
      final live = Get.find<LiveBroadcastController>();
      _streamWorker = ever(live.expressRoomStreamsTick, (_) {
        final viewId = _viewId;
        if (!mounted || _playing || viewId == null) return;
        unawaited(_attach(viewId));
      });
      _playWorker = ever(live.pkExpressPlayTick, (_) {
        if (!mounted) return;
        final playing = live.pkExpressStreamIsPlaying(widget.streamId);
        final playError = live.pkExpressPlayError(widget.streamId);
        if (playing != _playing || playError != _playError) {
          setState(() {
            _playing = playing;
            _playError = playError;
          });
        }
        if (!playing) _retrySoon();
      });
    }
    unawaited(_open());
  }

  @override
  void didUpdateWidget(PkExpressHostVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.streamId == widget.streamId &&
        oldWidget.localPublisher == widget.localPublisher) {
      return;
    }
    _playing = false;
    _playError = 0;
    final viewId = _viewId;
    if (viewId != null) unawaited(_attach(viewId));
  }

  Future<void> _open() async {
    try {
      final view = await express.ZegoExpressEngine.instance.createCanvasView((
        viewId,
      ) {
        _viewId = viewId;
        unawaited(_attach(viewId));
      });
      if (!mounted) return;
      setState(() => _view = view);
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  Future<void> _attach(int viewId) async {
    final canvas = express.ZegoCanvas.view(viewId)
      ..viewMode = express.ZegoViewMode.AspectFill;
    final engine = express.ZegoExpressEngine.instance;
    if (widget.localPublisher) {
      await engine.enableCamera(true);
      await engine.startPreview(canvas: canvas);
      if (Get.isRegistered<LiveBroadcastController>()) {
        Get.find<LiveBroadcastController>().isCameraOff.value = false;
      }
      if (mounted) setState(() => _playing = true);
      return;
    }
    final streamId = widget.streamId.trim();
    if (streamId.isEmpty) return;
    var roomId = '';
    if (Get.isRegistered<LiveBroadcastController>()) {
      final live = Get.find<LiveBroadcastController>();
      // Play the opponent by stream id from the room we are already in.
      // Do not loginRoom theirs — a second login drops this live and camera.
      roomId = live.pkExpressRoomIdForStream(streamId);
      if (roomId.isEmpty) roomId = live.liveZegoRoomId.trim();
    }
    debugPrint('PK play host stream=$streamId from room=$roomId');
    try {
      await engine.startPlayingStream(
        streamId,
        canvas: canvas,
        config: express.ZegoPlayerConfig(
          express.ZegoStreamResourceMode.OnlyRTC,
          roomID: roomId,
        ),
      );
    } catch (_) {}
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _streamWorker?.dispose();
    _playWorker?.dispose();
    final viewId = _viewId;
    final streamId = widget.streamId.trim();
    final localPublisher = widget.localPublisher;
    unawaited(_release(viewId, streamId, localPublisher));
    super.dispose();
  }

  Future<void> _release(
    int? viewId,
    String streamId,
    bool localPublisher,
  ) async {
    LiveBroadcastController? live;
    if (Get.isRegistered<LiveBroadcastController>()) {
      live = Get.find<LiveBroadcastController>();
    }
    final roomPlay = live?.livePlayStreamId.trim() ?? '';
    final roomPublish = live?.livePublishStreamId.trim() ?? '';
    final sharesRoomStream =
        streamId.isNotEmpty &&
        (streamId == roomPlay || streamId == roomPublish);
    try {
      final pkStillShowing = live?.isInRoomPkActive == true;
      if (!pkStillShowing) {
        if (localPublisher || sharesRoomStream) {
          await live?.restoreLiveExpressCanvas();
        } else if (streamId.isNotEmpty) {
          await express.ZegoExpressEngine.instance.stopPlayingStream(streamId);
        }
      }
    } catch (_) {}
    if (viewId == null) return;
    try {
      await express.ZegoExpressEngine.instance.destroyCanvasView(viewId);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (_failed || _view == null) return widget.fallback;
    // The canvas is the remote video. Covering it until a callback kept the
    // profile photo on screen after the opponent's camera had started.
    final video = ColoredBox(color: const Color(0xFF120B1C), child: _view!);
    // Zego could not play the other host's stream: show their photo, not a
    // black pane. It is replaced as soon as the stream plays.
    if (!widget.localPublisher && !_playing && _playError != 0) {
      return Stack(fit: StackFit.expand, children: [video, widget.fallback]);
    }
    return video;
  }
}
