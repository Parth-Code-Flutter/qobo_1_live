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

    testWidgets('PK gifts raise the host earnings at the top, less the fee', (
      tester,
    ) async {
      await run(tester, () async {
        live.sessionEarnings.seed(coins: 40);
        final amit = ZegoUser(_amit.replaceAll('-', ''), 'Amit');
        await live.announcePkGift(
          const PkGiftEvent(
            pkId: 'chat-pk',
            targetSide: PkBattleSide.a,
            giftId: 'rose',
            giftName: 'Rose',
            iconUrl: '',
            animationUrl: '',
            soundUrl: '',
            quantity: 1,
            pkPoints: 100,
            senderId: 'viewer',
            senderName: '',
            senderAvatar: '',
          ),
          hostName: 'Priya',
          hostId: 'host-1',
        );
        live.receiveExpressLiveMessages([
          ZegoBroadcastMessageInfo(sent.single, 5, 5, amit),
        ]);
        expect(pk.coinsOf(PkBattleSide.a), 100);
        expect(live.sessionEarnings.displayCoins, 80);
        // The server's score is the same gift, not another one.
        pk.scoreA.value = 100;
        expect(live.sessionEarnings.displayCoins, 80);
        pk.scoreB.value = 900;
        expect(live.sessionEarnings.displayCoins, 80, reason: 'other team');
        pk.scoreA.value = 200;
        expect(live.sessionEarnings.displayCoins, 160);
        await tester.pump(const Duration(seconds: 6));
      });
    });

    testWidgets('the host passes a gift on, and it shows once over there', (
      tester,
    ) async {
      await run(tester, () async {
        // What a viewer's phone sends to its own room.
        await live.announcePkGift(
          const PkGiftEvent(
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
          hostId: 'host-2',
        );
        final amit = ZegoUser(_amit.replaceAll('-', ''), 'Amit');
        final line = ZegoBroadcastMessageInfo(sent.single, 7, 7, amit);
        live.receiveExpressLiveMessages([line]);
        await tester.pump(const Duration(seconds: 1));
        expect(toOtherRoom, isEmpty, reason: 'only the host passes it on');

        live.isHost.value = true;
        live.receiveExpressLiveMessages([
          ZegoBroadcastMessageInfo(sent.single, 8, 8, amit),
        ]);
        await tester.pump(const Duration(seconds: 2));
        live.isHost.value = false;
        final gifts = [...toOtherRoom.where((p) => p['kind'] == 'pk_gift')];
        expect(gifts, hasLength(6));
        expect(gifts.first['host'], 'host-2');
        expect(gifts.first['qty'], 5);

        // The other room, where the older API calls that same host Team A.
        pk.recentGiftsA.clear();
        pk.recentGiftsB.clear();
        final s = pk.session.value!;
        pk.session.value = s.withSides(s.sideB, s.sideA);
        await tester.pump(const Duration(seconds: 6));
        final before = live.chatMessages.length;
        for (final p in gifts) {
          live.receiveExpressStreamData(
            utf8.encode(
              jsonEncode({...p, 'room': 'ls_room_2', 'from': 'riya', 'name': 'Riya'}),
            ),
          );
        }
        expect(pk.recentGiftsA.single.senderName, 'Riya');
        expect(pk.recentGiftsA.single.quantity, 5);
        expect(pk.recentGiftsA.single.pkPoints, 50);
        expect(pk.recentGiftsB, isEmpty);
        expect(live.chatMessages.length, before + 1);
        expect(live.chatMessages.last['message'], '🎁 sent Rose x5 to Neha');
        await tester.pump(const Duration(seconds: 6));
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

  Future<PkV1Controller> showStage(
    WidgetTester tester, {
    int teamA = 0,
    int teamB = 0,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    List<PkAudienceMember> fans(String team, int count) => [
      for (var i = 0; i < count; i++)
        PkAudienceMember(
          userId: '$team$i',
          displayName: '$team Fan $i',
          avatarUrl: '',
        ),
    ];
    final pk = PkV1Controller()..loadUiPreview();
    pk.sideATopContributors.clear();
    pk.sideBTopContributors.clear();
    pk.sideAAudience.assignAll(fans('A', teamA));
    pk.sideBAudience.assignAll(fans('B', teamB));
    await tester.pumpWidget(
      GetMaterialApp(
        home: Scaffold(
          body: InRoomPkStageOverlay(
            controller: pk,
            compact: false,
            maxHeight: 560,
            actions: PkStageActions(onMoreFans: () => PkAudienceSheet.open(pk)),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    return pk;
  }

  Future<void> close(WidgetTester tester, PkV1Controller pk) async {
    pk.clearEmbeddedBattle();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets('Team A viewers are on the left, Team B on the right', (
    tester,
  ) async {
    final pk = await showStage(tester, teamA: 3, teamB: 30);
    final a = find.bySemanticsLabel('Team A audience, 3');
    final b = find.bySemanticsLabel('Team B audience, 30');
    expect(tester.getRect(a).right, lessThan(195));
    expect(tester.getRect(b).left, greaterThan(195));
    // Three fit on their side; thirty offer the rest.
    final more = find.textContaining(RegExp(r'^\+\d+$'));
    expect(more, findsOneWidget);
    final shown = 30 - int.parse(tester.widget<Text>(more).data!.substring(1));
    expect(shown, greaterThanOrEqualTo(3));

    await tester.tap(b);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Live audience (33)'), findsOneWidget);
    expect(tester.getCenter(find.text('A Fan 0')).dx, lessThan(195));
    expect(tester.getCenter(find.text('B Fan 0')).dx, greaterThan(195));
    expect(tester.takeException(), isNull);
    await close(tester, pk);
  });

  testWidgets('a team without viewers says so on its own side', (tester) async {
    final pk = await showStage(tester, teamA: 2);
    expect(tester.getCenter(find.text('No viewers yet')).dx, greaterThan(195));
    await close(tester, pk);
  });

  for (final (host, room, side) in [
    ('host-1', 'room-1', PkBattleSide.a),
    ('host-2', 'room-2', PkBattleSide.b),
  ]) {
    test('a viewer in $room is on team ${side.name}, whatever the server says', () {
      final pk = PkV1Controller()..selfUserId = 'viewer';
      pk.bindLiveRoomContext(roomId: room, name: '', hostId: host);
      // The wrong team on purpose.
      pk.session.value = _twoRooms(
        side == PkBattleSide.a ? PkBattleSide.b : PkBattleSide.a,
      );
      expect(pk.defaultGiftSide, side);
    });
  }

  test('coins are the most any source knows of', () {
    final pk = PkV1Controller()..session.value = _twoRooms(PkBattleSide.none);
    pk.sideAGifted.value = 50;
    expect(pk.coinsOf(PkBattleSide.a), 50, reason: 'the server is silent');
    pk.scoreA.value = 150;
    expect(pk.coinsOf(PkBattleSide.a), 150);
    pk.sideADiamonds.value = 90;
    expect(pk.coinsOf(PkBattleSide.a), 150);
    expect(pk.coinsOf(PkBattleSide.b), 0);
  });

  test('a gift with only a price still scores its price', () {
    final gift = PkGiftCatalogItem.fromJson({'id': 'r', 'price': 10});
    expect(gift.points, 10);
  });
}

PkSession _twoRooms(PkBattleSide currentUserSide) {
  PkSideInfo side(int n) => PkSideInfo(
    hostId: 'host-$n',
    displayName: 'Host $n',
    avatarUrl: '',
    roomId: 'room-$n',
    score: 0,
  );
  return PkSession(
    pkId: 'two-rooms',
    status: PkSessionStatus.battleActive,
    mode: 'ONE_VS_ONE',
    durationSec: 120,
    remainingSec: 100,
    startsAt: null,
    endsAt: null,
    serverTime: null,
    currentUserSide: currentUserSide,
    sideA: side(1),
    sideB: side(2),
  );
}
