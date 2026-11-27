import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/controllers/live_broadcast_controller.dart';
import 'package:qobo_one_live/app/user_flow/messages/chat_voice_call/controllers/chat_voice_call_controller.dart';
import 'package:qobo_one_live/utils/security/screen_capture_guard.dart';

/// Live and call routes that are allowed to float over other apps.
const _liveRoute = '/live-broadcast';
const _callRoute = '/chat-voice-call';

/// Android system picture-in-picture for a live room or a 1:1 call.
///
/// Armed only while that screen is the current route. Another page on top, or
/// leaving the room, turns it off so the rest of the app stays unchanged.
abstract final class AndroidPip {
  static const _channel = MethodChannel('com.qobo1live.live/pip');

  static final isInPip = false.obs;

  static bool _ready = false;
  static bool _armed = false;
  static bool _video = true;

  static void install() {
    if (_ready || !Platform.isAndroid) return;
    _ready = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'mode') return;
      final inPip = call.arguments == true;
      isInPip.value = inPip;
      if (inPip) {
        await ScreenCaptureGuard.suspend();
        _closeSheets();
      } else {
        await ScreenCaptureGuard.resume();
      }
    });
  }

  /// [current] is the route GetX just opened.
  static void onRoute(String? current) {
    if (!Platform.isAndroid) return;
    install();
    final route = _bare(current);
    if (route == _liveRoute) {
      final video = Get.isRegistered<LiveBroadcastController>() &&
          Get.find<LiveBroadcastController>().isLiveStreamingSession;
      unawaited(arm(video: video));
      return;
    }
    if (route == _callRoute) {
      final video = Get.isRegistered<ChatVoiceCallController>() &&
          Get.find<ChatVoiceCallController>().isVideo.value;
      unawaited(arm(video: video));
      return;
    }
    unawaited(disarm());
  }

  /// Corrects the window shape once the room or call knows if it has video.
  static void armIfCurrent({required bool video}) {
    if (!Platform.isAndroid) return;
    final route = _bare(Get.currentRoute);
    if (route != _liveRoute && route != _callRoute) {
      return;
    }
    unawaited(arm(video: video));
  }

  static void disarmIfLeft() {
    if (!Platform.isAndroid) return;
    final route = _bare(Get.currentRoute);
    if (route == _liveRoute || route == _callRoute) {
      return;
    }
    unawaited(disarm());
  }

  static Future<void> arm({required bool video}) async {
    if (!Platform.isAndroid) return;
    install();
    if (_armed && _video == video) return;
    _armed = true;
    _video = video;
    try {
      await _channel.invokeMethod<void>('arm', <String, dynamic>{'video': video});
    } catch (_) {}
  }

  static Future<void> disarm() async {
    if (!Platform.isAndroid) return;
    install();
    if (!_armed && !isInPip.value) return;
    _armed = false;
    try {
      await _channel.invokeMethod<void>('disarm');
    } catch (_) {}
  }

  static String _bare(String? route) {
    final value = (route ?? '').trim();
    final query = value.indexOf('?');
    return query == -1 ? value : value.substring(0, query);
  }

  static void _closeSheets() {
    var guard = 0;
    while (Get.isBottomSheetOpen == true && guard < 3) {
      Get.back();
      guard++;
    }
  }
}
