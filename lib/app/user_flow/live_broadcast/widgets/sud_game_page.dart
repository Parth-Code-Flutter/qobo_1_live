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
  var _coins = 0;
  var _coinsSynced = false;
  Future<void> _walletChain = Future<void>.value();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _events = SudGIPFSMGameDelegate(
      onGameLoadingProgress: (stage, retCode, progress) {
        if (retCode != 0 || _closed) return;
        if (stage == 3 || progress >= 100) _armCoinSync();
      },
      onGameStarted: () {
        if (!mounted || _closed) return;
        setState(() => _loading = false);
        _coinsSynced = false;
        _armCoinSync();
      },
      onExpireCode: (_) => unawaited(_refreshCode()),
      onGameStateChange: (state, dataJson) {
        _armCoinSync();
        _afterWallet(() => _onGameState(state, dataJson));
      },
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
      _coins = login.coins;
      final init = await SudGipPlugin.initSDKWithEnv(
        login.appId,
        login.appKey,
        widget.userId,
        true,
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
        return;
      }
      _armCoinSync();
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
    _coins = login.coins;
    try {
      await SudGipPlugin.updateCode(viewId, login.code);
    } catch (_) {}
    await _pushScore();
  }

  /// Sends the get-code balance into the game once it can accept state.
  /// Repeated calls are safe. The fishing counter stays at 0 until this lands.
  void _armCoinSync() {
    if (_closed || _viewId == null || _coinsSynced) return;
    _coinsSynced = true;
    _afterWallet(_enterTable);
    for (final delay in const [
      Duration(milliseconds: 400),
      Duration(milliseconds: 1200),
    ]) {
      Future<void>.delayed(delay, () {
        if (_closed) return;
        _afterWallet(_pushScore);
      });
    }
  }

  /// Runs wallet updates one at a time so a chip tap cannot overwrite the
  /// balance that was just sent into the game.
  void _afterWallet(Future<void> Function() action) {
    _walletChain = _walletChain.then((_) async {
      try {
        await action();
      } catch (_) {}
    });
  }

  Future<void> _notify(String state, Map<String, Object> data) async {
    final viewId = _viewId;
    if (viewId == null || _closed) return;
    try {
      await SudGipPlugin.notifyStateChange(viewId, state, jsonEncode(data));
    } catch (_) {}
  }

  Future<void> _pushScore() {
    return _notify('app_common_game_score', {'score': _coins});
  }

  /// Puts this player in a seat, ready, then playing, and shows their coins.
  Future<void> _enterTable() async {
    await _pushScore();
    await _notify('app_common_self_in', {'isIn': true, 'seatIndex': -1});
    await _notify('app_common_self_ready', {'isReady': true});
    await _notify('app_common_self_playing', {'isPlaying': true});
  }

  Future<void> _onGameState(String state, String dataJson) async {
    if (_closed) return;
    switch (state) {
      case 'mg_common_game_get_score':
        await _pushScore();
        return;
      case 'mg_common_game_create_order':
        await _placeOrder(dataJson);
        return;
      case 'mg_common_self_click_join_btn':
        await _notify('app_common_self_in', {'isIn': true, 'seatIndex': -1});
        return;
      case 'mg_common_self_click_ready_btn':
        await _notify('app_common_self_ready', {'isReady': true});
        return;
      case 'mg_common_self_click_start_btn':
        await _notify('app_common_self_playing', {'isPlaying': true});
        return;
      case 'mg_common_game_set_score':
        return;
      default:
        return;
    }
  }

  Future<void> _placeOrder(String dataJson) async {
    final order = SudChipOrder.tryParse(dataJson);
    if (order == null) {
      await _pushScore();
      return;
    }
    final remaining = await _repo.placeOrder(order);
    if (_closed) return;
    if (remaining != null) _coins = remaining;
    await _pushScore();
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
