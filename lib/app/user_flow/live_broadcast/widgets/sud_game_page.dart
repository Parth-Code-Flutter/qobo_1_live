import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/constants/color_constants.dart';
import 'package:qobo_one_live/repo/games/sud_game_repo.dart';
import 'package:qobo_one_live/services/games/sud_game_catalog.dart';
import 'package:qobo_one_live/utils/text_utils/app_text.dart';
import 'package:sud_gip_plugin/sud_gip_plugin.dart';

/// Full-screen SUD game on top of the current room.
///
/// The SDK starts here and is destroyed when this page closes. The room,
/// gifts, and microphone stay on the route underneath.
class SudGamePage extends StatefulWidget {
  const SudGamePage({
    super.key,
    required this.userId,
    required this.roomId,
    required this.game,
  });

  final String userId;
  final String roomId;
  final SudGame game;

  @override
  State<SudGamePage> createState() => _SudGamePageState();
}

class _SudGamePageState extends State<SudGamePage> with WidgetsBindingObserver {
  final _repo = SudGameRepo();
  final _viewKey = GlobalKey();
  late final SudGIPFSMGameDelegate _events;

  Widget? _gameView;
  int? _viewId;
  String? _error;
  var _loading = true;
  var _closed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _events = SudGIPFSMGameDelegate(
      onGameStarted: () {
        if (!mounted || _closed) return;
        setState(() => _loading = false);
      },
      onExpireCode: (_) => unawaited(_refreshCode()),
    );
    final mobile =
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    if (!mobile) {
      _loading = false;
      _error = 'Games open on the Android or iPhone app.';
      return;
    }
    _gameView = getSudGIPPlatformView(_onViewCreated);
  }

  void _onViewCreated(int viewId) {
    _viewId = viewId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _closed) return;
      unawaited(_startGame());
    });
  }

  Future<void> _startGame() async {
    final viewId = _viewId;
    if (viewId == null || _closed) return;
    try {
      final login = await _repo.fetchCode();
      if (!mounted || _closed) return;
      if (login == null) {
        _fail('Could not start the game. The room is still open.');
        return;
      }
      final init = await SudGipPlugin.initSDK(
        login.appId,
        login.appKey,
        widget.userId,
      );
      if (!mounted || _closed) return;
      if (_resultCode(init) != 0) {
        _fail('This game could not start. The room is still open.');
        return;
      }
      SudGipPlugin.setFSMGame(viewId, _events);
      final box = _viewKey.currentContext?.findRenderObject() as RenderBox?;
      final size = box?.size ?? MediaQuery.sizeOf(context);
      final ratio = MediaQuery.devicePixelRatioOf(context);
      final loaded = await SudGipPlugin.loadGame(
        viewId,
        widget.userId,
        widget.roomId,
        login.code,
        widget.game.id,
        sudGameLanguage(),
        _viewInfo(size, ratio),
        '{}',
      );
      if (!mounted || _closed) return;
      if (_resultCode(loaded) != 0) {
        _fail('This game could not start. The room is still open.');
      }
    } catch (_) {
      if (!mounted || _closed) return;
      _fail('This game could not start. The room is still open.');
    }
  }

  Future<void> _refreshCode() async {
    final viewId = _viewId;
    if (viewId == null || _closed) return;
    final login = await _repo.fetchCode();
    if (login == null || _closed) return;
    try {
      await SudGipPlugin.updateCode(viewId, login.code);
    } catch (_) {}
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = message;
    });
  }

  int _resultCode(Map<String, dynamic> result) {
    final raw = result['retCode'];
    if (raw is int) return raw;
    return int.tryParse(raw?.toString() ?? '') ?? -1;
  }

  String _viewInfo(Size size, double ratio) {
    final top = (ratio * 72).ceil();
    return jsonEncode({
      'ret_code': 0,
      'ret_msg': 'success',
      'view_size': {
        'width': (size.width * ratio).ceil(),
        'height': (size.height * ratio).ceil(),
      },
      'view_game_rect': {'left': 0, 'top': top, 'right': 0, 'bottom': 0},
    });
  }

  Future<void> _destroyGame() async {
    final viewId = _viewId;
    _viewId = null;
    if (viewId == null) return;
    try {
      SudGipPlugin.removeFSMGame(viewId);
      await SudGipPlugin.destroyGame(viewId);
      await SudGipPlugin.dispose(viewId);
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final viewId = _viewId;
    if (viewId == null) return;
    if (state == AppLifecycleState.paused) {
      unawaited(SudGipPlugin.pauseGame(viewId));
    } else if (state == AppLifecycleState.resumed) {
      unawaited(SudGipPlugin.playGame(viewId));
    }
  }

  @override
  void dispose() {
    _closed = true;
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_destroyGame());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      child: Scaffold(
        backgroundColor: const Color(0xFF0E0B16),
        body: Stack(
          children: [
            Positioned.fill(
              key: _viewKey,
              child: _gameView ?? const SizedBox.shrink(),
            ),
            if (_loading)
              const Center(
                child: CircularProgressIndicator(color: kColorWhite),
              ),
            if (_error != null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: AppText(
                    text: _error!,
                    fontSize: 15,
                    color: kColorWhite,
                    align: TextAlign.center,
                  ),
                ),
              ),
            SafeArea(
              child: Align(
                alignment: Alignment.topLeft,
                child: IconButton(
                  onPressed: () => Get.back(),
                  icon: const Icon(Icons.close_rounded, color: kColorWhite),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
