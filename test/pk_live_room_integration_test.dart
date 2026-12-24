import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/controllers/live_broadcast_controller.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/controllers/pk_v1_controller.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/widgets/pk_winner_celebration_overlay.dart';
import 'package:qobo_one_live/services/firebase/pk_battle_push_handler.dart';
import 'package:qobo_one_live/services/pk/pk_live_room_bridge.dart';

/// The real room, socket handler, PK controller and API classes together; only
/// the network is replaced.
void main() {
  for (final (type, payload) in [
    ('AUDIO', 'audio'),
    ('VIDEO', 'video'),
    ('LIVE_STREAM', 'live_stream'),
  ]) {
    testWidgets('$type viewer: battle opens, scores move, room comes back', (
      tester,
    ) async {
      for (final name in [
        'plugins.it_nomads.com/flutter_secure_storage',
        'dev.fluttercommunity.plus/connectivity',
        'plugins.flutter.io/path_provider',
      ]) {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          MethodChannel(name),
          (_) async => null,
        );
      }
      final pkId = 'battle-$payload';
      final asked = <String>[];
      final client = MockClient((request) async {
        final path = request.url.path;
        asked.add('$path?${request.url.query}');
        Map<String, dynamic> body = {'success': false, 'message': 'Not found'};
        if (path == '/api/pk/active') {
          body = {
            'success': true,
            'data': {
              'request': null,
              'battle': {
                'id': pkId,
                'room1Id': 'room-1',
                'room2Id': 'room-2',
                'room1Score': 100,
                'room2Score': 100,
                'duration': 120,
                'remainingSeconds': 60,
                'status': 'active',
              },
            },
          };
        }
        return http.Response(jsonEncode(body), body['success'] ? 200 : 403);
      });

      await http.runWithClient(() async {
        await tester.pumpWidget(
          const GetMaterialApp(home: Scaffold(body: Text('my room'))),
        );
        Get.routing.args = {
          'isHost': false,
          'roomType': type,
          'roomData': {
            'type': payload,
            'id': 'room-1',
            'room_id': 'room-1',
            'hostId': 'host-1',
            'hostName': 'Priya',
          },
        };
        final live = Get.put(LiveBroadcastController());
        for (var i = 0; i < 8 && !live.isInRoomPkActive; i++) {
          await tester.pump(const Duration(seconds: 1));
        }
        expect(live.isInRoomPkActive, isTrue, reason: asked.join('\n'));
        final pk = Get.find<PkV1Controller>();
        expect(pk.scoreA.value, 100);

        await PkBattlePushHandler().handleSocketEvent('pk_score_update', {
          'battle_id': pkId,
          'room1Id': 'room-1',
          'room2Id': 'room-2',
          'room1Score': 700,
          'room2Score': 300,
        });
        expect((pk.scoreA.value, pk.scoreB.value), (700, 300));

        await PkBattlePushHandler().handleSocketEvent('pk_completed', {
          'battleId': pkId,
          'winnerId': 'room-1',
          'status': 'completed',
        });
        await tester.pump(const Duration(milliseconds: 300));
        expect(PkWinnerCelebrationOverlay.isShowing, isTrue);
        await tester.pump(const Duration(seconds: 11));
        await tester.pump(const Duration(milliseconds: 500));
        expect(PkLiveRoomBridge.isActive.value, isFalse);
        expect(live.isInRoomPkActive, isFalse);
        expect(find.text('my room'), findsOneWidget);

        // The server still lists it as active; it must not reopen.
        await tester.pump(const Duration(seconds: 6));
        expect(live.isInRoomPkActive, isFalse);
        await Get.delete<LiveBroadcastController>(force: true);
      }, () => client);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 15));
      Get.reset();
    });
  }
}
