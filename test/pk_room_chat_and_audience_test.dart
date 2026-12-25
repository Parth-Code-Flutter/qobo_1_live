import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/controllers/live_broadcast_controller.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/widgets/in_room_pk_stage_overlay.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/widgets/pk_audience_sheet.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/controllers/pk_v1_controller.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/models/v1/pk_v1_models.dart';
import 'package:qobo_one_live/services/pk/pk_live_room_bridge.dart';
import 'package:qobo_one_live/services/user_photo_lookup.dart';
import 'package:qobo_one_live/utils/zego_live_id_utils.dart';
import 'package:toastification/toastification.dart';
import 'package:zego_express_engine/zego_express_engine.dart';

const _amit = '11197e1d-be4b-4dc1-a796-0795616e41e6';
const _zegoChannel = MethodChannel('plugins.zego.im/zego_express_engine');

void main() {
  test('a Zego id gets its dashes back, other ids stay', () {
    expect(ZegoLiveIdUtils.toApiUserId(_amit.replaceAll('-', '')), _amit);
    expect(ZegoLiveIdUtils.toApiUserId(_amit), _amit);
    expect(ZegoLiveIdUtils.toApiUserId('user_12'), 'user_12');
  });

  group('live stream room during PK', () {
    late LiveBroadcastController live;
    late PkV1Controller pk;
    late List<String> sent;
    late int sendError;
    late List<Map<String, dynamic>> toOtherRoom;

    Future<void> run(WidgetTester tester, Future<void> Function() body) async {
      sent = [];
      sendError = 0;
      toOtherRoom = [];
      final messenger = tester.binding.defaultBinaryMessenger;
      for (final name in [
        'plugins.it_nomads.com/flutter_secure_storage',
        'dev.fluttercommunity.plus/connectivity',
        'plugins.flutter.io/path_provider',
      ]) {
        messenger.setMockMethodCallHandler(
          MethodChannel(name),
          (_) async => null,
        );
      }
      messenger.setMockMethodCallHandler(_zegoChannel, (call) async {
        if (call.method == 'sendSEI') {
          toOtherRoom.add(
            jsonDecode(utf8.decode(call.arguments['data'] as List<int>))
                as Map<String, dynamic>,
          );
        }
        if (call.method != 'sendBroadcastMessage') return null;
        if (sendError == 0) sent.add(call.arguments['message'] as String);
        return {'errorCode': sendError, 'messageID': 1};
      });
      UserPhotoLookup.instance = UserPhotoLookup(
        fetch: (id) async => {
          'data': {'name': 'Amit', 'displayPicture': 'https://x.test/$id.png'},
        },
      );
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const ToastificationWrapper(
              child: GetMaterialApp(home: Scaffold(body: Text('my room'))),
            ),
          );
          Get.routing.args = {
            'isHost': false,
            'roomType': 'LIVE_STREAM',
            'roomData': {
              'type': 'live_stream',
              'id': 'room-1',
              'room_id': 'room-1',
              'zegoLiveId': 'ls_room_1',
              'hostId': 'host-1',
              'hostName': 'Priya',
            },
          };
          live = Get.put(LiveBroadcastController());
          pk = Get.isRegistered<PkV1Controller>()
              ? Get.find<PkV1Controller>()
              : Get.put(PkV1Controller());
          pk.selfUserId = 'viewer';
          pk.bindLiveRoomContext(
            roomId: 'room-1',
            name: 'Priya',
            hostId: 'host-1',
          );
          pk.applySessionForTest(
            PkSession(
              pkId: 'chat-pk',
              status: PkSessionStatus.battleActive,
              mode: 'ONE_VS_ONE',
              durationSec: 180,
              remainingSec: 120,
              startsAt: null,
              endsAt: DateTime.now().toUtc().add(const Duration(seconds: 120)),
              serverTime: null,
              currentUserSide: PkBattleSide.none,
              sideA: const PkSideInfo(
                hostId: 'host-1',
                displayName: 'Priya',
                avatarUrl: '',
                roomId: 'room-1',
                score: 0,
              ),
              sideB: const PkSideInfo(
                hostId: 'host-2',
                displayName: 'Neha',
                avatarUrl: '',
                roomId: 'room-2',
                score: 0,
              ),
            ),
          );
          await tester.pump();
          expect(live.isInRoomPkActive, isTrue);
          await body();
          pk.clearEmbeddedBattle();
          await Get.delete<LiveBroadcastController>(force: true);
        },
        () => MockClient((_) async => http.Response('{"success":false}', 403)),
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 15));
      messenger.setMockMethodCallHandler(_zegoChannel, null);
      UserPhotoLookup.instance = UserPhotoLookup();
      PkLiveRoomBridge.setActive(false);
      Get.reset();
    }

    testWidgets('a message is really sent, also after a camera error', (
      tester,
    ) async {
      await run(tester, () async {
        live.isZegoConnected.value = false;
        live.chatTextController.text = 'hello';
        await live.sendMessage();
        expect(sent, ['hello']);
        expect(live.chatMessages.last['message'], 'hello');
      });
    });

    testWidgets('chat also works while the winner is up', (tester) async {
      await run(tester, () async {
        pk.interactionsLocked.value = true;
        live.chatTextController.text = 'gg';
        await live.sendMessage();
        expect(sent, ['gg']);
      });
    });

    testWidgets('the host passes room chat on to the other team, 3 copies', (
      tester,
    ) async {
      await run(tester, () async {
        final amit = ZegoUser(_amit.replaceAll('-', ''), 'Amit');
        final hi = [ZegoBroadcastMessageInfo('hi team', 1, 1, amit)];
        live.receiveExpressLiveMessages(hi);
        await tester.pump(const Duration(seconds: 1));
        expect(toOtherRoom, isEmpty, reason: 'a viewer does not relay');

        live.isHost.value = true;
        live.receiveExpressLiveMessages(hi);
        live.chatTextController.text = 'welcome';
        await live.sendMessage();
        await tester.pump(const Duration(seconds: 2));
        final texts = [for (final p in toOtherRoom) p['text']];
        expect(texts.where((t) => t == 'hi team'), hasLength(3));
        expect(texts.where((t) => t == 'welcome'), hasLength(3));
        expect(toOtherRoom.first['name'], 'Amit');
        live.isHost.value = false;
      });
    });

    testWidgets('chat of the other team shows once, own room is ignored', (
      tester,
    ) async {
      await run(tester, () async {
        List<int> packet(String id, {String room = 'ls_room_2', String? pk}) =>
            utf8.encode(
              jsonEncode({
                'kind': 'pk_chat',
                'pk': pk ?? 'chat-pk',
                'room': room,
                'id': id,
                'name': 'Riya',
                'text': 'नमस्ते 👋',
              }),
            );
        final before = live.chatMessages.length;
        for (var i = 0; i < 3; i++) {
          live.receiveExpressStreamData(packet('1'));
        }
        live.receiveExpressStreamData(packet('2', room: live.liveZegoRoomId));
        live.receiveExpressStreamData(packet('3', pk: 'old'));
        live.receiveExpressStreamData([0, 255, 3]);
        expect(live.chatMessages.length, before + 1);
        expect(live.chatMessages.last['sender'], 'Riya');
        expect(live.chatMessages.last['message'], 'नमस्ते 👋');
        await tester.pump(const Duration(seconds: 1));
        expect(toOtherRoom, isEmpty, reason: 'must not go round in circles');
      });
    });

    testWidgets('a refused message is given back, not shown as sent', (
      tester,
    ) async {
      await run(tester, () async {
        sendError = 1000002;
        final before = live.chatMessages.length;
        live.chatTextController.text = 'hello';
        final sending = live.sendMessage();
        await tester.pump(const Duration(seconds: 1));
        await sending;
        expect(live.chatMessages.length, before);
        expect(live.chatTextController.text, 'hello');
        await tester.pump(const Duration(seconds: 6));
      });
    });

    testWidgets('messages and the first gift of others arrive, once', (
      tester,
    ) async {
      await run(tester, () async {
        final amit = ZegoUser(_amit.replaceAll('-', ''), 'Amit');
        live.syncExpressLiveUsers(
          users: [(id: amit.userID, name: 'Amit')],
          replaceAll: false,
        );
        await tester.pump(const Duration(milliseconds: 50));
        final fan = pk.sideAAudience.single;
        expect(fan.displayName, 'Amit');
        expect(fan.avatarUrl, 'https://x.test/$_amit.png');
        expect(live.liveViewers.single['avatarUrl'], fan.avatarUrl);

        live.receiveExpressLiveMessages([
          ZegoBroadcastMessageInfo('hi all', 1, 1, amit),
        ]);
        expect(live.chatMessages.last['message'], 'hi all');

        // What a gifting phone sends.
        await live.announcePkGift(
          PkGiftEvent(
            pkId: 'chat-pk',
            targetSide: PkBattleSide.b,
            giftId: 'rose',
            giftName: 'Rose',
            iconUrl: '',
            animationUrl: '',
            soundUrl: '',
            quantity: 5,
            pkPoints: 50,
            senderId: 'viewer',
            senderName: '',
            senderAvatar: '',
          ),
          hostName: 'Neha',
        );
        expect(live.chatMessages.last['message'], '🎁 sent Rose x5 to Neha');
        // The same line arriving from someone else, as the first gift here.
        live.receiveExpressLiveMessages([
          ZegoBroadcastMessageInfo(sent.single, 2, 2, amit),
        ]);
        expect(pk.recentGiftsB.single.senderName, 'Amit');
        expect(pk.recentGiftsB.single.quantity, 5);
        expect(pk.scoreB.value, 0, reason: 'only the server moves the score');
        await tester.pump(const Duration(seconds: 6));
      });
    });
  });

  for (final (count, more) in [(5, null), (30, '+')]) {
    testWidgets('$count viewers: the row fills, then offers the rest', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final pk = PkV1Controller()..loadUiPreview();
      pk.sideATopContributors.clear();
      pk.sideBTopContributors.clear();
      pk.sideBAudience.clear();
      pk.sideAAudience.assignAll([
        for (var i = 0; i < count; i++)
          PkAudienceMember(
            userId: 'fan$i',
            displayName: 'Fan $i',
            avatarUrl: '',
          ),
      ]);
      await tester.pumpWidget(
        GetMaterialApp(
          home: Scaffold(
            body: InRoomPkStageOverlay(
              controller: pk,
              compact: false,
              maxHeight: 560,
              actions: PkStageActions(
                onMoreFans: () => PkAudienceSheet.open(pk),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      final button = find.textContaining('More >');
      if (more == null) {
        expect(button, findsNothing);
      } else {
        final hidden = int.parse(
          RegExp(
            r'\+(\d+)',
          ).firstMatch(tester.widget<Text>(button).data!)!.group(1)!,
        );
        expect(count - hidden, greaterThanOrEqualTo(5));
        await tester.tap(button);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Live audience (30)'), findsOneWidget);
        expect(find.text('Fan 0'), findsOneWidget);
      }
      pk.clearEmbeddedBattle();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }
}
