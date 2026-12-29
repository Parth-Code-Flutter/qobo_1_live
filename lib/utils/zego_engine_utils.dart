import 'dart:async';

import 'package:flutter/services.dart';
import 'package:qobo_one_live/utils/logger_utils/logger_utils.dart';
import 'package:zego_express_engine/zego_express_engine.dart' as express;
import 'package:zego_uikit/zego_uikit.dart';

/// Resets the shared Zego Express engine between Zego console projects.
///
/// Features use different App IDs. ZegoUIKit only initializes once per process,
/// so switching use cases must uninit the old engine first.
abstract final class ZegoEngineUtils {
  /// Native uninit can exceed 700ms. Joining before it finishes paints a black
  /// canvas, so callers must wait for this full reset (including settle delay).
  static const Duration resetTimeout = Duration(seconds: 3);

  static Future<void> resetForCallProject() async {
    await _resetEngine('call');
  }

  static Future<void> resetAfterCall() async {
    await _resetEngine('post-call');
  }

  static Future<void> resetForLiveProject() async {
    await _resetEngine('live');
  }

  static Future<void> resetForRoomProject() async {
    await _resetEngine('room-call');
  }

  /// Goes up each time a reset is asked for.
  static int get resetCount => _resetCount;
  static int _resetCount = 0;
  static Future<void> _resets = Future<void>.value();

  /// One reset at a time: two together can close the engine a new call just
  /// opened.
  static Future<void> _resetEngine(String reason) {
    _resetCount++;
    return _resets = _resets.then((_) => _runReset(reason));
  }

  static Future<void> _runReset(String reason) async {
    try {
      await Future<void>(() async {
        try {
          await ZegoUIKit().leaveRoom();
        } catch (e) {
          if (!_isAlreadyDestroyedEngineError(e)) {
            LoggerUtils.logWarning('ZegoEngineUtils: leaveRoom ($reason) — $e');
          }
        }
        try {
          await ZegoUIKit().uninit();
          LoggerUtils.logInfo('ZegoEngineUtils: engine reset ($reason)');
        } catch (e) {
          if (!_isAlreadyDestroyedEngineError(e)) {
            LoggerUtils.logWarning('ZegoEngineUtils: uninit ($reason) — $e');
          }
        }
        try {
          await express.ZegoExpressEngine.destroyEngine();
        } catch (e) {
          if (!_isAlreadyDestroyedEngineError(e)) {
            LoggerUtils.logWarning(
              'ZegoEngineUtils: destroyEngine ($reason) — $e',
            );
          }
        }
        // Native teardown can lag uninit(); joining immediately causes a black canvas.
        await Future<void>.delayed(const Duration(milliseconds: 280));
      }).timeout(resetTimeout);
    } on TimeoutException {
      LoggerUtils.logWarning('ZegoEngineUtils: reset timed out ($reason)');
    }
  }

  static bool _isAlreadyDestroyedEngineError(Object error) {
    if (error is! PlatformException) return false;
    final message = [
      error.code,
      error.message,
      error.details,
    ].whereType<Object>().join(' ').toLowerCase();
    return message.contains('stopSoundLevelMonitor'.toLowerCase()) &&
        message.contains('null object reference');
  }
}
