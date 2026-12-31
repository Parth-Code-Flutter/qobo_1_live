import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/controllers/live_broadcast_controller.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/views/live_broadcast_view.dart';
import 'package:qobo_one_live/utils/zego_engine_utils.dart';
import 'package:zego_express_engine/zego_express_engine.dart';

class _Live extends LiveBroadcastController {
  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  // ignore: must_call_super
  void onClose() {}

  @override
  Future<void> applyExpressBeautyAfterEngineReady() async {}
}

void main() {
  final zego = <MethodCall>[];
  int count(String method) => zego.where((c) => c.method == method).length;

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.zego.im/zego_express_engine'),
          (call) async {
            if (call.method != 'sendCustomLogMessage') zego.add(call);
            return switch (call.method) {
              'loginRoom' => {'errorCode': 0, 'extendedData': '{}'},
              'createTextureRenderer' => 7,
              'destroyTextureRenderer' => true,
              _ => null,
            };
          },
        );
    zego.clear();
  });
  tearDown(Get.reset);

  Future<void> run(WidgetTester tester, int seconds) async {
    for (var i = 0; i < seconds * 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<_Live> open(WidgetTester tester, {required bool isHost}) async {
    final live = Get.put<LiveBroadcastController>(_Live()) as _Live;
    live.isHost.value = isHost;
    await tester.pumpWidget(
      MaterialApp(home: liveStreamEngineForTest(isHost: isHost)),
    );
    await run(tester, 5);
    expect(count('loginRoom'), 1);
    expect(live.isZegoConnected.value, isTrue);
    return live;
  }

  // One test: the queue of engine resets is shared, and a queue started in one
  // test's fake clock never moves in the next.
  testWidgets('a call on top of a live stream', (tester) async {
    for (final isHost in [true, false]) {
      final live = await open(tester, isHost: isHost);
      final media = isHost ? 'startPublishingStream' : 'startPlayingStream';
      expect(count(media), 1);
      live.isMicMuted.value = true;

      final onRoomState = ZegoExpressEngine.onRoomStateUpdate!;
      ZegoEngineUtils.resetForCallProject();
      final call = ZegoEngineUtils.callNumber;
      // The closed engine reports the live room as gone.
      onRoomState('ls_1', ZegoRoomState.Disconnected, 0, {});
      ZegoExpressEngine.onRoomStateUpdate?.call(
        'ls_1',
        ZegoRoomState.Disconnected,
        0,
        {},
      );
      await run(tester, 1);
      zego.clear();

      // The old reconnect came after 2 seconds and closed the call.
      await run(tester, 20);
      expect(zego.map((c) => c.method), isEmpty);

      ZegoEngineUtils.releaseCall(call);
      await run(tester, 6);
      expect(ZegoEngineUtils.callHoldsEngine, isFalse);
      expect(count('loginRoom'), 1);
      expect(count(media), 1);
      expect(live.isZegoConnected.value, isTrue);
      expect(live.connectionIssue.value, isEmpty);
      if (isHost) {
        final mute = zego.lastWhere((c) => c.method == 'muteMicrophone');
        expect((mute.arguments as Map)['mute'], isTrue, reason: 'still muted');
      }

      await tester.pumpWidget(const SizedBox());
      await run(tester, 5);
      Get.reset();
      zego.clear();
    }

    // The end of the live does not close a call on top.
    await open(tester, isHost: false);
    ZegoEngineUtils.resetForCallProject();
    await run(tester, 4);
    zego.clear();
    await tester.pumpWidget(const SizedBox());
    await run(tester, 5);
    expect(zego.map((c) => c.method), isEmpty);
    ZegoEngineUtils.releaseCall(ZegoEngineUtils.callNumber);
    await run(tester, 5);

    // An older call cannot close a newer one.
    final changes = <bool>[];
    final sub = ZegoEngineUtils.callHoldsEngineChanges.listen(changes.add);
    ZegoEngineUtils.resetForCallProject();
    final first = ZegoEngineUtils.callNumber;
    await run(tester, 4);
    ZegoEngineUtils.releaseCall(first);
    ZegoEngineUtils.resetForCallProject();
    await run(tester, 5);
    expect(ZegoEngineUtils.callHoldsEngine, isTrue);
    expect(changes, [true, true]);
    ZegoEngineUtils.releaseCall(ZegoEngineUtils.callNumber);
    await run(tester, 5);
    expect(changes, [true, true, false]);
    unawaited(sub.cancel());
  });
}
