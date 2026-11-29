import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/controllers/live_broadcast_controller.dart';
import 'package:qobo_one_live/services/pk/pk_live_room_bridge.dart';

void main() {
  final created = <LiveBroadcastController>[];

  tearDown(() {
    // Release PK bridge workers so earlier controllers don't react to later tests.
    for (final controller in created) {
      controller.onClose();
    }
    created.clear();
    Get.reset();
  });

  LiveBroadcastController _controllerWithArgs(Map<String, dynamic> args) {
    Get.testMode = true;
    Get.routing.args = args;
    final controller = LiveBroadcastController();
    created.add(controller);
    return controller;
  }

  test('VIDEO create args open group-call UI even without payload type', () {
    final controller = _controllerWithArgs({
      'isHost': true,
      'roomType': 'VIDEO',
      'roomData': {'id': 'room-1', 'name': "Star's Room"},
    });
    controller.onInit();

    expect(controller.isAudioVideoRoom, isTrue);
    expect(controller.isVideoRoom, isTrue);
    expect(controller.isLiveStreamingSession, isFalse);
    expect(controller.isAudioRoom, isFalse);
  });

  test('AUDIO create args open audio group-call UI', () {
    final controller = _controllerWithArgs({
      'isHost': true,
      'roomType': 'AUDIO',
      'roomData': {'id': 'room-2', 'name': "Star's Room"},
    });
    controller.onInit();

    expect(controller.isAudioVideoRoom, isTrue);
    expect(controller.isVideoRoom, isFalse);
    expect(controller.isAudioRoom, isTrue);
    expect(controller.isLiveStreamingSession, isFalse);
  });

  test('live_stream payload keeps live streaming UI', () {
    final controller = _controllerWithArgs({
      'isHost': true,
      'roomType': 'LIVE_STREAM',
      'roomData': {
        'type': 'live_stream',
        'id': 'live-1',
        'room_id': 'live-1',
        'zegoLiveId': 'live-1',
      },
    });
    controller.onInit();

    expect(controller.isAudioVideoRoom, isFalse);
    expect(controller.isLiveStreamingSession, isTrue);
    expect(controller.isVideoRoom, isTrue);
  });

  test('live stream host camera control toggles renderer state', () {
    final controller = _controllerWithArgs({
      'isHost': true,
      'roomType': 'LIVE_STREAM',
      'roomData': {
        'type': 'live_stream',
        'id': 'live-camera-toggle',
        'room_id': 'live-camera-toggle',
        'zegoLiveId': 'live-camera-toggle',
      },
    });
    controller.onInit();

    expect(controller.isCameraOff.value, isFalse);
    controller.toggleCamera();
    expect(controller.isCameraOff.value, isTrue);
    controller.toggleCamera();
    expect(controller.isCameraOff.value, isFalse);
  });

  group('PK host camera lock', () {
    tearDown(() => PkLiveRoomBridge.setActive(false));

    Future<void> settle() => Future<void>.delayed(Duration.zero);

    test(
      'live stream host with camera off gets it turned on at PK start',
      () async {
        final controller = _controllerWithArgs({
          'isHost': true,
          'roomType': 'LIVE_STREAM',
          'roomData': {
            'type': 'live_stream',
            'id': 'live-pk-1',
            'room_id': 'live-pk-1',
            'zegoLiveId': 'live-pk-1',
          },
        });
        controller.onInit();
        controller.toggleCamera();
        expect(controller.isCameraOff.value, isTrue);

        PkLiveRoomBridge.setActive(true);
        await settle();

        expect(controller.isPkHostCameraLocked, isTrue);
        expect(controller.isCameraOff.value, isFalse);
      },
    );

    test('camera cannot be switched off during PK and unlocks after', () async {
      final controller = _controllerWithArgs({
        'isHost': true,
        'roomType': 'LIVE_STREAM',
        'roomData': {
          'type': 'live_stream',
          'id': 'live-pk-2',
          'room_id': 'live-pk-2',
          'zegoLiveId': 'live-pk-2',
        },
      });
      controller.onInit();

      PkLiveRoomBridge.setActive(true);
      await settle();
      expect(controller.isCameraOff.value, isFalse);

      controller.isCameraOff.value = true;
      await settle();
      expect(controller.isCameraOff.value, isFalse);

      PkLiveRoomBridge.setActive(false);
      await settle();
      expect(controller.isPkHostCameraLocked, isFalse);
      controller.toggleCamera();
      expect(controller.isCameraOff.value, isTrue);
    });

    test('audio room host is never locked', () {
      final audioHost = _controllerWithArgs({
        'isHost': true,
        'roomType': 'AUDIO',
        'roomData': {'id': 'room-pk-audio'},
      });
      audioHost.onInit();
      // Flag only; the bridge would drive the voice-only mic path (needs Zego).
      audioHost.isPkBattleActive.value = true;

      expect(audioHost.isInRoomPkActive, isTrue);
      expect(audioHost.isPkHostCameraLocked, isFalse);
    });

    test('viewers are never locked', () async {
      final viewer = _controllerWithArgs({
        'isHost': false,
        'roomType': 'LIVE_STREAM',
        'roomData': {
          'type': 'live_stream',
          'id': 'live-pk-3',
          'room_id': 'live-pk-3',
          'zegoLiveId': 'live-pk-3',
        },
      });
      viewer.onInit();

      PkLiveRoomBridge.setActive(true);
      await settle();

      expect(viewer.isPkHostCameraLocked, isFalse);
    });
  });

  test('legacy VIDEO nav + live_stream type still opens live UI', () {
    final controller = _controllerWithArgs({
      'isHost': false,
      'roomType': 'VIDEO',
      'roomData': {
        'type': 'live_stream',
        'id': 'live-2',
        'room_id': 'live-2',
        'zegoLiveId': 'live-2',
      },
    });
    controller.onInit();

    expect(controller.isAudioVideoRoom, isFalse);
    expect(controller.isLiveStreamingSession, isTrue);
  });

  test('live stream gift room id uses liveStreamingId like economy docs', () {
    final controller = _controllerWithArgs({
      'isHost': false,
      'roomType': 'LIVE_STREAM',
      'roomData': {
        'type': 'live_stream',
        'id': '11197e1d-be4b-4dc1-a796-0795616e41e6',
        'room_id': '11197e1d-be4b-4dc1-a796-0795616e41e6',
        'backendRoomId': '11197e1d-be4b-4dc1-a796-0795616e41e6',
        'liveStreamingId': 'ls_1787331523501_934491',
        'zegoLiveId': 'ls_1787331523501_934491',
        'hostId': 'host-user-1',
      },
    });
    controller.onInit();

    expect(controller.isLiveStreamingSession, isTrue);
    expect(controller.economyGiftRoomId, 'ls_1787331523501_934491');
  });

  test('live stream gift room id works when only ls_ channel exists', () {
    final controller = _controllerWithArgs({
      'isHost': true,
      'roomType': 'LIVE_STREAM',
      'roomData': {
        'type': 'live_stream',
        'liveStreamingId': 'ls_only_abc',
        'zegoLiveId': 'ls_only_abc',
        'channelName': 'ls_only_abc',
      },
    });
    controller.onInit();

    expect(controller.economyGiftRoomId, 'ls_only_abc');
  });
}
