import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/widgets/pk_arena_effects.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/models/v1/pk_v1_models.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/widgets/pk_victory_effects.dart';
import 'package:qobo_one_live/services/gifts/lucky_tap_sound.dart';
import 'package:qobo_one_live/utils/app_widgets/app_user_avatar.dart';

/// Full-screen PK winner show: the two colours clash, the winner's colour takes
/// the screen, wings open, the crown lands, then fireworks and confetti.
///
/// Stays for `hold`, the rest of the battle clock, or until the user closes it.
class PkWinnerCelebrationOverlay {
  PkWinnerCelebrationOverlay._();

  /// Shortest stay, for a battle that ended with no time left on its clock.
  static const minHold = Duration(seconds: 10);

  static Route<dynamic>? _route;
  static int _generation = 0;
  static Timer? _dismissTimer;
  static bool _showing = false;

  static bool get isShowing => _showing;

  static void show({
    required PkResult result,
    PkSession? session,
    List<PkAudienceMember> topSupporters = const [],
    Duration hold = minHold,
    required VoidCallback onFinished,
  }) {
    dismiss();
    if (hold < minHold) hold = minHold;
    final generation = _generation;
    _showing = true;

    final winnerSide = _effectiveWinnerSide(result);
    final title = winnerSide == PkBattleSide.tie
        ? "IT'S A TIE!"
        : winnerSide == PkBattleSide.none
        ? 'PK ENDED'
        : 'VICTORY';

    void finish() {
      if (generation != _generation) return;
      dismiss();
      onFinished();
    }

    _dismissTimer = Timer(hold, finish);

    BuildContext? navigatorContext;
    try {
      navigatorContext = Get.context ?? Get.key.currentContext;
    } catch (_) {
      navigatorContext = null;
    }
    if (navigatorContext == null) {
      _showing = false;
      onFinished();
      return;
    }

    Get.dialog<void>(
      barrierColor: Colors.transparent,
      barrierDismissible: false,
      useSafeArea: false,
      Builder(
        builder: (dialogContext) {
          final route = ModalRoute.of(dialogContext);
          if (generation == _generation) {
            _route = route;
          } else {
            // Dismissed before its first frame.
            WidgetsBinding.instance.addPostFrameCallback((_) => _close(route));
          }
          return _PkWinnerCelebrationView(
            title: title,
            hostA: _hostInfo(session?.sideA, 'Side A'),
            hostB: _hostInfo(session?.sideB, 'Side B'),
            scoreA: result.scoreA,
            scoreB: result.scoreB,
            winnerSide: winnerSide,
            topSupporters: topSupporters.take(3).toList(),
            hold: hold,
            onClose: finish,
          );
        },
      ),
    );
  }

  /// Prefer server winner; if missing, decide from final scores.
  static PkBattleSide _effectiveWinnerSide(PkResult result) {
    final side = result.winnerSide;
    if (side == PkBattleSide.a ||
        side == PkBattleSide.b ||
        side == PkBattleSide.tie) {
      return side;
    }
    if (result.scoreA > result.scoreB) return PkBattleSide.a;
    if (result.scoreB > result.scoreA) return PkBattleSide.b;
    if (result.scoreA == result.scoreB &&
        (result.scoreA > 0 || result.scoreB > 0)) {
      return PkBattleSide.tie;
    }
    return PkBattleSide.none;
  }

  static void dismiss() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    _generation++;
    final route = _route;
    _route = null;
    _showing = false;
    _close(route);
  }

  /// Removes the winner screen itself. A plain pop closes whatever is on top,
  /// which could be a sheet, or the live room when the winner was already gone.
  static void _close(Route<dynamic>? route) {
    if (route == null || !route.isActive) return;
    route.navigator?.removeRoute(route);
  }

  /// The side that takes the show; used to pick whose supporters to thank.
  static PkBattleSide winnerOf(PkResult result) => _effectiveWinnerSide(result);

  static _PkHost _hostInfo(PkSideInfo? side, String fallback) => (
    name: (side?.displayName ?? '').isEmpty ? fallback : side!.displayName,
    avatarUrl: side?.avatarUrl ?? '',
    frameUrl: side?.frameUrl ?? '',
  );
}

typedef _PkHost = ({String name, String avatarUrl, String frameUrl});

class _PkWinnerCelebrationView extends StatefulWidget {
  const _PkWinnerCelebrationView({
    required this.title,
    required this.hostA,
    required this.hostB,
    required this.scoreA,
    required this.scoreB,
    required this.winnerSide,
    required this.topSupporters,
    required this.hold,
    required this.onClose,
  });

  final String title;
  final _PkHost hostA;
  final _PkHost hostB;
  final int scoreA;
  final int scoreB;
  final PkBattleSide winnerSide;
  final List<PkAudienceMember> topSupporters;
  final Duration hold;
  final VoidCallback onClose;

  @override
  State<_PkWinnerCelebrationView> createState() =>
      _PkWinnerCelebrationViewState();
}

class _PkWinnerCelebrationViewState extends State<_PkWinnerCelebrationView>
    with SingleTickerProviderStateMixin {
  static const _shadow = [
    Shadow(color: Color(0xB3000000), blurRadius: 8, offset: Offset(0, 2)),
  ];

  late final AnimationController _show = AnimationController(
    vsync: this,
    duration: widget.hold,
  );

  /// Seconds since the reveal; every effect reads this one clock.
  late final Animation<double> _clock = _show.drive(
    Tween<double>(begin: 0, end: _holdSec),
  );

  double get _holdSec => widget.hold.inMilliseconds / 1000;

  late int _secondsLeft = widget.hold.inSeconds;
  Timer? _countdown;

  final _sound = LuckyTapSound();
  Timer? _soundTimer;
  bool _started = false;
  bool _clashFelt = false;
  bool _crownFelt = false;

  bool get _hasWinner =>
      widget.winnerSide == PkBattleSide.a ||
      widget.winnerSide == PkBattleSide.b;

  int get _winnerSign => switch (widget.winnerSide) {
    PkBattleSide.a => 1,
    PkBattleSide.b => -1,
    _ => 0,
  };

  Color get _tint => switch (widget.winnerSide) {
    PkBattleSide.a => PkArenaColors.sideA,
    PkBattleSide.b => PkArenaColors.sideB,
    _ => PkArenaColors.gold,
  };

  @override
  void initState() {
    super.initState();
    _countdown = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_secondsLeft > 0) setState(() => _secondsLeft--);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      // Reduced motion: show the finished scene, still.
      _show.value = 4.6 / _holdSec;
      return;
    }
    _show
      ..addListener(_onTick)
      ..forward();
  }

  void _onTick() {
    if (!_clashFelt && _clock.value >= PkVictoryBeats.clash) {
      _clashFelt = true;
      HapticFeedback.heavyImpact();
    }
    if (!_crownFelt && _clock.value >= PkVictoryBeats.crownLands) {
      _crownFelt = true;
      HapticFeedback.mediumImpact();
      if (_hasWinner) _playFanfare();
    }
  }

  /// Plays on this phone only; it is never sent into the room's audio.
  void _playFanfare() {
    _sound
      ..open()
      ..arm('treasure', 3);
    // The player loops, so stop just before the tune would start again.
    _soundTimer = Timer(const Duration(milliseconds: 3000), _sound.release);
  }

  @override
  void dispose() {
    _countdown?.cancel();
    _soundTimer?.cancel();
    _sound.close();
    _show.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      // The back button closes the winner and never the live room behind it.
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.onClose();
      },
      child: Material(
        color: Colors.transparent,
        child: DefaultTextStyle(
          style: const TextStyle(fontFamily: 'Poppins', color: Colors.white),
          child: AnimatedBuilder(
            animation: _clock,
            builder: (_, child) {
              final t = _clock.value;
              final jolt = t < PkVictoryBeats.clash
                  ? 0.0
                  : 1 - PkVictoryBeats.at(t, PkVictoryBeats.clash, 0.45);
              return Opacity(
                opacity: 1 - PkVictoryBeats.at(t, _holdSec - 0.4, 0.4),
                child: Transform.translate(
                  offset: Offset(
                    math.sin(t * 70) * 9 * jolt,
                    math.cos(t * 58) * 7 * jolt,
                  ),
                  child: child,
                ),
              );
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                _paint(
                  PkVictoryBackdropPainter(clock: _clock, winner: _winnerSign),
                ),
                _paint(PkFireworksPainter(clock: _clock, tint: _tint)),
                SafeArea(
                  child: Align(
                    alignment: const Alignment(0, -0.22),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: SizedBox(width: 360, child: _hero()),
                      ),
                    ),
                  ),
                ),
                if (widget.winnerSide != PkBattleSide.none)
                  _paint(PkConfettiPainter(clock: _clock, tint: _tint)),
                SafeArea(
                  child: Align(
                    alignment: Alignment.topRight,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: _closeButton(),
                    ),
                  ),
                ),
                SafeArea(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: _backToRoom(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _closeButton() => Semantics(
    button: true,
    label: 'Close winner screen',
    child: Material(
      color: Colors.black45,
      shape: const CircleBorder(side: BorderSide(color: Colors.white38)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onClose,
        child: const SizedBox(
          width: 44,
          height: 44,
          child: Icon(Icons.close_rounded, color: Colors.white, size: 24),
        ),
      ),
    ),
  );

  Widget _backToRoom() => Material(
    color: const Color(0xB3000000),
    shape: const StadiumBorder(side: BorderSide(color: Colors.white38)),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: widget.onClose,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
        child: Text(
          _secondsLeft > 0 ? 'Back to room · ${_secondsLeft}s' : 'Back to room',
          textScaler: TextScaler.noScaling,
          style: const TextStyle(
            color: Colors.white,
            fontFamily: 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.w700,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ),
    ),
  );

  Widget _paint(CustomPainter painter) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(painter: painter, size: Size.infinite),
    ),
  );

  Widget _hero() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 250,
          child: _hasWinner ? _winnerPortrait() : _bothPortraits(),
        ),
        const SizedBox(height: 6),
        _title(),
        const SizedBox(height: 8),
        if (_hasWinner) _nameRibbon(),
        const SizedBox(height: 16),
        _scoreLine(),
        if (_hasWinner && widget.topSupporters.isNotEmpty) ...[
          const SizedBox(height: 20),
          _supporters(),
        ],
      ],
    );
  }

  /// Rebuilds a small part of the scene on each tick with its own progress.
  Widget _beat(
    double from,
    double length,
    Widget Function(double p, Widget? child) build, {
    Widget? child,
  }) {
    return AnimatedBuilder(
      animation: _clock,
      builder: (_, c) =>
          build(PkVictoryBeats.at(_clock.value, from, length), c),
      child: child,
    );
  }

  Widget _portrait(_PkHost host, Color ring, double size) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [const Color(0xFFFFF6CF), ring, PkArenaColors.goldDeep],
        ),
        boxShadow: [
          BoxShadow(color: ring.withValues(alpha: 0.75), blurRadius: 34),
        ],
      ),
      child: AppUserAvatar(
        name: host.name,
        imageUrl: host.avatarUrl,
        size: size - 10,
        fontSize: size * 0.3,
        showFrame: false,
      ),
    );
  }

  Widget _winnerPortrait() {
    final host = widget.winnerSide == PkBattleSide.a
        ? widget.hostA
        : widget.hostB;
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: PkVictoryWingsPainter(clock: _clock, tint: _tint),
          ),
        ),
        Positioned(
          top: 78,
          child: _beat(
            PkVictoryBeats.portrait,
            0.7,
            (p, child) => Opacity(
              opacity: (p * 4).clamp(0.0, 1.0).toDouble(),
              child: Transform.scale(
                scale: 0.2 + 0.8 * Curves.elasticOut.transform(p),
                child: child,
              ),
            ),
            child: _portrait(host, PkArenaColors.gold, 148),
          ),
        ),
        Positioned(
          top: 14,
          child: _beat(
            PkVictoryBeats.crown,
            0.75,
            (p, child) => Opacity(
              opacity: (p * 5).clamp(0.0, 1.0).toDouble(),
              child: Transform.translate(
                offset: Offset(0, -210 * (1 - Curves.bounceOut.transform(p))),
                child: Transform.rotate(angle: (1 - p) * -0.5, child: child),
              ),
            ),
            child: const CustomPaint(
              painter: PkCrownPainter(),
              size: Size(104, 80),
            ),
          ),
        ),
      ],
    );
  }

  Widget _bothPortraits() {
    Widget side(_PkHost host, Color ring, double from) => _beat(
      PkVictoryBeats.portrait,
      0.7,
      (p, child) => Transform.translate(
        offset: Offset(from * (1 - Curves.easeOutBack.transform(p)), 0),
        child: Opacity(opacity: p, child: child),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _portrait(host, ring, 124),
          const SizedBox(height: 8),
          SizedBox(
            width: 140,
            child: Text(
              host.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                shadows: _shadow,
              ),
            ),
          ),
        ],
      ),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        side(widget.hostA, PkArenaColors.sideA, -160),
        const SizedBox(width: 14),
        side(widget.hostB, PkArenaColors.sideB, 160),
      ],
    );
  }

  /// Letters slam in one by one, then a shine keeps passing over them.
  Widget _title() {
    final letters = widget.title.split('');
    final fontSize = letters.length > 8 ? 46.0 : 62.0;
    return Semantics(
      label: widget.title,
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: AnimatedBuilder(
          animation: _clock,
          builder: (_, __) {
            final t = _clock.value;
            final shine = ((t - 2.4) % 1.9) / 1.9 * 3 - 1;
            return ShaderMask(
              blendMode: BlendMode.modulate,
              shaderCallback: (bounds) => LinearGradient(
                begin: Alignment(shine * 2 - 1.5, -0.4),
                end: Alignment(shine * 2 - 0.5, 0.4),
                colors: const [
                  Color(0xFFFFC93F),
                  Colors.white,
                  Color(0xFFFFC93F),
                ],
              ).createShader(bounds),
              // Room for the slanted last letter, so the shine covers all of it.
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < letters.length; i++)
                      _letter(
                        letters[i],
                        fontSize,
                        PkVictoryBeats.at(
                          t,
                          PkVictoryBeats.title + i * 0.06,
                          0.26,
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _letter(String letter, double fontSize, double p) {
    return Opacity(
      opacity: p,
      child: Transform.scale(
        scale: 1 + 2.4 * (1 - Curves.easeOutCubic.transform(p)),
        child: Text(
          letter,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: fontSize,
            height: 1.1,
            fontWeight: FontWeight.w900,
            fontStyle: FontStyle.italic,
            shadows: const [
              Shadow(color: Color(0xFF8A3B00), offset: Offset(0, 4)),
              Shadow(color: Color(0x99000000), blurRadius: 14),
            ],
          ),
        ),
      ),
    );
  }

  Widget _nameRibbon() {
    final host = widget.winnerSide == PkBattleSide.a
        ? widget.hostA
        : widget.hostB;
    final red = widget.winnerSide == PkBattleSide.b;
    return _beat(
      PkVictoryBeats.name,
      0.4,
      (p, child) => Opacity(
        opacity: p,
        child: Transform.scale(
          scaleX: Curves.easeOutBack.transform(p),
          child: child,
        ),
      ),
      child: ClipPath(
        clipper: const _RibbonClipper(),
        child: Container(
          constraints: const BoxConstraints(minWidth: 200, maxWidth: 330),
          padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 9),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: red
                  ? const [
                      PkArenaColors.redDeep,
                      PkArenaColors.red,
                      PkArenaColors.redDeep,
                    ]
                  : const [
                      PkArenaColors.blueDeep,
                      PkArenaColors.blue,
                      PkArenaColors.blueDeep,
                    ],
            ),
          ),
          child: Text(
            host.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 21,
              height: 1.25,
              fontWeight: FontWeight.w800,
              shadows: _shadow,
            ),
          ),
        ),
      ),
    );
  }

  Widget _scoreLine() {
    return _beat(PkVictoryBeats.scores, 0.9, (p, _) {
      final count = Curves.easeOutCubic.transform(p);
      Widget score(int value, Color color, bool won) => Text(
        _withCommas((value * count).round()),
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontSize: won ? 30 : 21,
          height: 1.2,
          fontWeight: FontWeight.w900,
          fontStyle: FontStyle.italic,
          color: color,
          shadows: _shadow,
        ),
      );
      return Opacity(
        opacity: (p * 4).clamp(0.0, 1.0).toDouble(),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            children: [
              score(
                widget.scoreA,
                const Color(0xFF8FD0FF),
                widget.winnerSide != PkBattleSide.b,
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14),
                child: Text(
                  'VS',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    fontStyle: FontStyle.italic,
                    color: PkArenaColors.gold,
                  ),
                ),
              ),
              score(
                widget.scoreB,
                const Color(0xFFFF8FA6),
                widget.winnerSide != PkBattleSide.a,
              ),
            ],
          ),
        ),
      );
    });
  }

  /// Thanks the fans who carried the winner.
  Widget _supporters() {
    const medals = [PkArenaColors.gold, Color(0xFFD9E2F2), Color(0xFFE59A62)];
    final fans = widget.topSupporters;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _beat(
          PkVictoryBeats.supporters,
          0.3,
          (p, child) => Opacity(opacity: p, child: child),
          child: const Text(
            'Top supporters',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              shadows: _shadow,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < fans.length; i++)
              _beat(
                PkVictoryBeats.supporters + 0.1 + i * 0.14,
                0.4,
                (p, child) => Opacity(
                  opacity: p,
                  child: Transform.translate(
                    offset: Offset(
                      0,
                      50 * (1 - Curves.easeOutBack.transform(p)),
                    ),
                    child: child,
                  ),
                ),
                child: SizedBox(
                  width: 92,
                  child: Column(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.bottomCenter,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: medals[i],
                            ),
                            child: AppUserAvatar(
                              name: fans[i].displayName,
                              imageUrl: fans[i].avatarUrl,
                              size: 50,
                              showFrame: false,
                            ),
                          ),
                          Positioned(
                            bottom: -7,
                            child: Container(
                              width: 21,
                              height: 21,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: medals[i],
                                border: Border.all(
                                  color: const Color(0xFF1A0B22),
                                  width: 2,
                                ),
                              ),
                              child: Text(
                                '${i + 1}',
                                textScaler: TextScaler.noScaling,
                                style: const TextStyle(
                                  fontSize: 11,
                                  height: 1,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF2A1400),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 11),
                      Text(
                        fans[i].displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          shadows: _shadow,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  static String _withCommas(int value) => value.toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]},',
  );
}

/// A ribbon with a notch cut into each end.
class _RibbonClipper extends CustomClipper<Path> {
  const _RibbonClipper();

  @override
  Path getClip(Size size) {
    const notch = 14.0;
    return Path()
      ..lineTo(size.width, 0)
      ..lineTo(size.width - notch, size.height / 2)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..lineTo(notch, size.height / 2)
      ..close();
  }

  @override
  bool shouldReclip(_RibbonClipper old) => false;
}
