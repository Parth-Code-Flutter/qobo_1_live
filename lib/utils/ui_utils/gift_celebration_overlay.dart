import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/constants/icon_constants.dart';
import 'package:qobo_one_live/constants/color_constants.dart';
import 'package:qobo_one_live/constants/image_constants.dart';
import 'package:qobo_one_live/utils/svga_network_loader.dart';
import 'package:qobo_one_live/utils/ui_utils/gift_sound_player.dart';
import 'package:flutter_svga/flutter_svga.dart';

/// Full-screen celebration shown after a successful gift send (or peer receive).
///
/// Prefer [svgaUrl] from the gift-list API `animationUrl` field.
/// Optional [svgaAsset] / [gifAsset] remain for tests or rare offline demos.
///
/// Uses a transparent dialog route so the animation sits above Zego
/// PlatformViews (video room, live stream, 1:1 video) as well as Flutter UI.
class GiftCelebrationOverlay {
  GiftCelebrationOverlay._();

  static const String loveGiftAsset = kGifLoveGift;

  static OverlayEntry? _activeEntry;
  static BuildContext? _dialogContext;
  static Completer<void>? _activeCompleter;
  static final List<_QueuedGiftCelebration> _queue = [];
  static String? _activeSvgaUrl;

  /// True while this exact network clip is on screen.
  static bool isPlaying(String svgaUrl) =>
      isShowing && _activeSvgaUrl == svgaUrl.trim();

  /// True while a gift SVGA/badge celebration dialog is on screen.
  static bool get isShowing =>
      _activeCompleter != null && !_activeCompleter!.isCompleted;

  /// Resolves when the current gift celebration finishes (or after [timeout]).
  ///
  /// Used to sequence follow-up UI (e.g. host coin-fly) after the gift SVGA.
  static Future<void> waitUntilIdle({
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final completer = _activeCompleter;
    if (completer == null || completer.isCompleted) return;
    try {
      await completer.future.timeout(timeout);
    } on TimeoutException {
      // Do not block coin-fly forever if celebration never dismisses.
    }
  }

  static void _beginCycle() {
    if (_activeCompleter != null && !_activeCompleter!.isCompleted) {
      _activeCompleter!.complete();
    }
    _activeCompleter = Completer<void>();
  }

  static void _endCycle() {
    final completer = _activeCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
    _activeCompleter = null;
    _activeSvgaUrl = null;
  }

  /// Shows a non-blocking full-screen gift celebration over the current route.
  ///
  /// Priority: [svgaUrl] (network) → [svgaAsset] (local) → [gifAsset] → badge.
  /// Set [enqueueIfBusy] so combo sends play back-to-back instead of replacing.
  static void show({
    String? giftName,
    String? svgaUrl,
    String? imageUrl,
    String? soundUrl,
    String? svgaAsset,
    String? gifAsset,
    bool enqueueIfBusy = false,
  }) {
    if (enqueueIfBusy && isShowing) {
      _queue.add(
        _QueuedGiftCelebration(
          giftName: giftName,
          svgaUrl: svgaUrl,
          imageUrl: imageUrl,
          soundUrl: soundUrl,
          svgaAsset: svgaAsset,
          gifAsset: gifAsset,
        ),
      );
      return;
    }
    // Replace any in-flight celebration so rapid gift sends stay stable.
    if (!enqueueIfBusy) _queue.clear();
    dismiss();
    _beginCycle();
    _activeSvgaUrl = svgaUrl?.trim();

    final name = giftName?.trim().isNotEmpty == true
        ? giftName!.trim()
        : 'Gift';

    Widget buildView({required VoidCallback onCompleted}) {
      return _GiftCelebrationView(
        giftName: name,
        svgaUrl: svgaUrl?.trim(),
        imageUrl: imageUrl?.trim(),
        soundUrl: soundUrl?.trim(),
        // Local SVGA asset path kept for optional fallback; prefer svgaUrl.
        svgaAsset: svgaAsset?.trim(),
        gifAsset: gifAsset,
        onCompleted: onCompleted,
      );
    }

    void finishAndDismissDialog(BuildContext dialogContext) {
      if (dialogContext.mounted && Navigator.of(dialogContext).canPop()) {
        Navigator.of(dialogContext).pop();
      }
      if (_dialogContext == dialogContext) {
        _dialogContext = null;
      }
      _endCycle();
      _playNextQueued();
    }

    // Transparent dialog route draws above native video surfaces (PlatformView).
    // OverlayEntry alone can sit under Zego video on Android.
    BuildContext? navigatorContext;
    try {
      navigatorContext = Get.context ?? Get.key.currentContext;
    } catch (_) {
      // Binding may be unavailable in pure unit tests — skip UI safely.
      navigatorContext = null;
    }
    if (navigatorContext != null) {
      Get.dialog<void>(
        barrierColor: Colors.transparent,
        barrierDismissible: false,
        useSafeArea: false,
        Builder(
          builder: (dialogContext) {
            _dialogContext = dialogContext;
            return buildView(
              onCompleted: () => finishAndDismissDialog(dialogContext),
            );
          },
        ),
      );
      return;
    }

    // Fallback when Get/Navigator is not ready (rare; e.g. early tests).
    BuildContext? context;
    try {
      context = Get.key.currentContext;
    } catch (_) {
      _endCycle();
      return;
    }
    if (context == null) {
      _endCycle();
      return;
    }
    final overlay =
        Overlay.maybeOf(context, rootOverlay: true) ??
        Navigator.maybeOf(context, rootNavigator: true)?.overlay;
    if (overlay == null) {
      _endCycle();
      return;
    }

    _activeEntry = OverlayEntry(
      builder: (_) => buildView(
        onCompleted: () {
          _activeEntry?.remove();
          _activeEntry = null;
          _endCycle();
          _playNextQueued();
        },
      ),
    );
    overlay.insert(_activeEntry!);
  }

  /// Removes any active celebration (dialog or overlay entry).
  static void dismiss({bool clearQueue = true}) {
    if (clearQueue) _queue.clear();
    final dialogContext = _dialogContext;
    _dialogContext = null;
    try {
      if (dialogContext != null &&
          dialogContext.mounted &&
          Navigator.of(dialogContext).canPop()) {
        Navigator.of(dialogContext).pop();
      }
    } catch (_) {
      // Ignore when binding/navigator is gone (tests / route teardown).
    }

    _activeEntry?.remove();
    _activeEntry = null;
    _endCycle();
  }

  static void _playNextQueued() {
    if (_queue.isEmpty || isShowing) return;
    final next = _queue.removeAt(0);
    show(
      giftName: next.giftName,
      svgaUrl: next.svgaUrl,
      imageUrl: next.imageUrl,
      soundUrl: next.soundUrl,
      svgaAsset: next.svgaAsset,
      gifAsset: next.gifAsset,
      enqueueIfBusy: true,
    );
  }
}

class _QueuedGiftCelebration {
  const _QueuedGiftCelebration({
    this.giftName,
    this.svgaUrl,
    this.imageUrl,
    this.soundUrl,
    this.svgaAsset,
    this.gifAsset,
  });

  final String? giftName;
  final String? svgaUrl;
  final String? imageUrl;
  final String? soundUrl;
  final String? svgaAsset;
  final String? gifAsset;
}

class _GiftCelebrationView extends StatefulWidget {
  const _GiftCelebrationView({
    required this.giftName,
    this.svgaUrl,
    this.imageUrl,
    this.soundUrl,
    this.svgaAsset,
    this.gifAsset,
    required this.onCompleted,
  });

  final String giftName;
  final String? svgaUrl;
  final String? imageUrl;
  final String? soundUrl;
  final String? svgaAsset;
  final String? gifAsset;
  final VoidCallback onCompleted;

  @override
  State<_GiftCelebrationView> createState() => _GiftCelebrationViewState();
}

class _GiftCelebrationViewState extends State<_GiftCelebrationView>
    with TickerProviderStateMixin {
  // Default on-screen time once media is ready (network SVGA may load slower).
  static const _overlayDuration = Duration(milliseconds: 5200);
  static const _fadeStart = 0.88;

  late final AnimationController _controller;
  SVGAAnimationController? _svgaController;
  GiftSoundPlayer? _soundPlayer;
  Timer? _removeTimer;
  bool _isSvgaReady = false;
  bool _svgaFailed = false;
  bool _isLoadingSvga = false;
  bool _soundStarted = false;

  bool get _hasGifAsset =>
      widget.gifAsset != null && widget.gifAsset!.trim().isNotEmpty;

  bool get _hasNetworkSvga {
    final url = widget.svgaUrl?.trim() ?? '';
    return url.startsWith('http://') || url.startsWith('https://');
  }

  bool get _hasNetworkImage {
    final url = widget.imageUrl?.trim() ?? '';
    return url.startsWith('http://') || url.startsWith('https://');
  }

  bool get _hasLocalSvga =>
      widget.svgaAsset != null && widget.svgaAsset!.trim().isNotEmpty;

  bool get _shouldLoadSvga =>
      !_hasGifAsset && (_hasNetworkSvga || _hasLocalSvga);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _overlayDuration)
      ..forward();

    if (_shouldLoadSvga) {
      _isLoadingSvga = true;
      _loadSvgaAnimation();
    } else if (_hasNetworkImage) {
      unawaited(_playGiftSound());
      _scheduleDismiss();
    } else if (_hasGifAsset) {
      unawaited(_playGiftSound());
      _scheduleDismiss();
    } else {
      // No media — still show a brief badge celebration.
      unawaited(_playGiftSound());
      _scheduleDismiss();
    }
  }

  @override
  void dispose() {
    _removeTimer?.cancel();
    final soundPlayer = _soundPlayer;
    _soundPlayer = null;
    if (soundPlayer != null) {
      unawaited(soundPlayer.dispose());
    }
    _svgaController?.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _scheduleDismiss() {
    _removeTimer?.cancel();
    _removeTimer = Timer(_overlayDuration, widget.onCompleted);
  }

  Future<void> _loadSvgaAnimation() async {
    final controller = SVGAAnimationController(vsync: this);
    _svgaController = controller;

    try {
      final videoItem = _hasNetworkSvga
          // Uses the file saved after login when preload has finished.
          ? await SvgaNetworkLoader.decode(widget.svgaUrl!)
          // Local asset fallback (optional; callers may pass svgaAsset).
          : await SVGAParser.shared.decodeFromAssets(widget.svgaAsset!);

      if (!mounted || _svgaController != controller) {
        videoItem.dispose();
        return;
      }

      controller.videoItem = videoItem;
      // Gift celebration may include embedded SVGA audio tracks.
      controller
        ..muted = false
        ..volume = 1.0;
      setState(() {
        _isSvgaReady = true;
        _isLoadingSvga = false;
        _svgaFailed = false;
      });
      controller
        ..reset()
        ..repeat();
      // Prefer embedded SVGA audio when present; otherwise play API soundUrl.
      if (videoItem.audios.isEmpty) {
        unawaited(_playGiftSound());
      } else {
        _soundStarted = true;
      }
      // Start dismiss clock only after the clip is ready to play.
      _scheduleDismiss();
    } catch (_) {
      // Keep the UI usable if network / local SVGA fails to decode.
      if (mounted && _svgaController == controller) {
        setState(() {
          _isSvgaReady = false;
          _isLoadingSvga = false;
          _svgaFailed = true;
        });
        // A failed animation must not prevent the API-provided sound effect.
        unawaited(_playGiftSound());
        _scheduleDismiss();
      }
    }
  }

  Future<void> _playGiftSound() async {
    if (_soundStarted || !mounted) return;
    if (GiftSoundPlayer.resolvePlayableUrl(widget.soundUrl) == null) return;
    _soundStarted = true;

    final player = GiftSoundPlayer();
    _soundPlayer = player;
    try {
      await player.play(widget.soundUrl);
    } catch (_) {
      // Sound is optional; an invalid URL must never break gift animation flow.
    }
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top + 18;
    final size = MediaQuery.sizeOf(context);
    // SizedBox.expand works inside both OverlayEntry stacks and dialog routes
    // (Positioned.fill alone breaks when shown via Get.dialog).
    return SizedBox.expand(
      child: IgnorePointer(
        // Touches pass through so hosts/viewers can keep using the room UI.
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final value = Curves.easeOutCubic.transform(_controller.value);
            final fade = _controller.value < _fadeStart
                ? 1.0
                : (1 - ((_controller.value - _fadeStart) / (1 - _fadeStart)))
                      .clamp(0.0, 1.0);
            return Opacity(
              opacity: fade,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(
                          alpha:
                              _hasGifAsset ||
                                  _hasNetworkSvga ||
                                  _hasNetworkImage
                              ? 0.45
                              : 0.22,
                        ),
                      ),
                    ),
                  ),
                  if (_hasGifAsset) _buildFullScreenGif(size: size),
                  if (!_hasGifAsset && _hasNetworkImage && !_isSvgaReady)
                    _buildFullScreenNetworkImage(
                      size: size,
                      url: widget.imageUrl!.trim(),
                    ),
                  if (!_hasGifAsset && _isSvgaReady && _svgaController != null)
                    Positioned.fill(
                      child: FittedBox(
                        fit: BoxFit.contain,
                        child: SizedBox(
                          width: size.width,
                          height: size.height,
                          child: SVGAImage(
                            _svgaController!,
                            fit: BoxFit.contain,
                            clearsAfterStop: false,
                          ),
                        ),
                      ),
                    ),
                  if (!_hasGifAsset &&
                      _hasNetworkSvga &&
                      _svgaFailed &&
                      !_isLoadingSvga)
                    _buildFullScreenNetworkImage(
                      size: size,
                      url: widget.imageUrl?.trim().isNotEmpty == true
                          ? widget.imageUrl!.trim()
                          : widget.svgaUrl!.trim(),
                    ),
                  if (_isLoadingSvga && !_isSvgaReady)
                    const Center(
                      child: SizedBox(
                        width: 36,
                        height: 36,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.6,
                          color: kColorWhite,
                        ),
                      ),
                    ),
                  if (!_hasGifAsset && !_hasNetworkSvga && !_hasLocalSvga)
                    CustomPaint(
                      painter: _GiftBurstPainter(progress: value),
                      size: Size.infinite,
                    ),
                  // Fallback badge when SVGA cannot be loaded.
                  if (!_hasGifAsset &&
                      (!_isSvgaReady || _svgaFailed) &&
                      !_isLoadingSvga &&
                      !(_hasNetworkSvga && _svgaFailed) &&
                      !_hasNetworkImage)
                    Positioned(
                      top: top - (10 * value),
                      left: 18,
                      right: 18,
                      child: Transform.scale(
                        scale: 0.86 + (0.14 * value),
                        child: const _GiftCelebrationCard(),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildFullScreenGif({required Size size}) {
    return Positioned.fill(
      child: Center(
        child: Image.asset(
          widget.gifAsset!,
          width: size.width,
          height: size.height,
          fit: BoxFit.contain,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => const _GiftCelebrationCard(),
        ),
      ),
    );
  }

  Widget _buildFullScreenNetworkImage({
    required Size size,
    required String url,
  }) {
    return Positioned.fill(
      child: Center(
        child: Image.network(
          url,
          width: size.width,
          height: size.height,
          fit: BoxFit.contain,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => const _GiftCelebrationCard(),
        ),
      ),
    );
  }
}

class _GiftCelebrationCard extends StatelessWidget {
  const _GiftCelebrationCard();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 86,
        height: 86,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFD84D), Color(0xFFFF3F7F), Color(0xFF7D5BFF)],
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFF3F7F).withValues(alpha: 0.34),
              blurRadius: 34,
              spreadRadius: 8,
            ),
          ],
        ),
        child: const Icon(kGiftIcon, color: kColorWhite, size: 42),
      ),
    );
  }
}

class _GiftBurstPainter extends CustomPainter {
  _GiftBurstPainter({required this.progress});

  final double progress;

  static const _colors = [
    Color(0xFFFFD84D),
    Color(0xFFFF3F7F),
    Color(0xFF7D5BFF),
    Color(0xFF24C08A),
    Color(0xFFFFFFFF),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final center = Offset(size.width / 2, size.height * 0.17);
    final paint = Paint()..style = PaintingStyle.fill;

    for (var i = 0; i < 28; i++) {
      final angle = (math.pi * 2 / 28) * i;
      final distance = (36 + (i % 5) * 12) * progress;
      final wave = math.sin((progress * math.pi) + i);
      final point =
          center +
          Offset(
            math.cos(angle) * distance,
            math.sin(angle) * distance + (wave * 8),
          );
      final radius = (3.0 + (i % 3)) * (1 - (progress * 0.35));
      paint.color = _colors[i % _colors.length].withValues(alpha: 0.9);
      canvas.drawCircle(point, radius.clamp(1.8, 5.2), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GiftBurstPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
