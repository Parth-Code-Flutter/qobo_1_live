import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/controllers/live_broadcast_controller.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/widgets/gifts_bottom_sheet.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/widgets/pk_audience_sheet.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/controllers/pk_v1_controller.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/models/v1/pk_gift_deduper.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/models/v1/pk_v1_models.dart';
import 'package:qobo_one_live/repo/economy/economy_repo.dart';
import 'package:qobo_one_live/repo/pk/pk_v1_repo.dart';
import 'package:qobo_one_live/services/gifts/gift_catalog_store.dart';
import 'package:qobo_one_live/services/gifts/lucky_gift_session.dart';
import 'package:qobo_one_live/services/pk/pk_live_room_bridge.dart';
import 'package:qobo_one_live/utils/ui_utils/gift_media_utils.dart';
import 'package:toastification/toastification.dart';

typedef _Json = Map<String, dynamic>;

class _PkApi extends PkV1Repo {
  final gifts = <_Json>[];
  _Json reply = {'success': true, 'data': <String, dynamic>{}};

  @override
  Future<_Json?> getSession({
    required String pkId,
    bool isShowLoader = false,
  }) async => null;

  @override
  Future<_Json?> sendGift({
    required String pkId,
    required String giftId,
    required int quantity,
    required String targetSide,
    required String clientRequestId,
    bool isShowLoader = false,
  }) async {
    gifts.add({'gift': giftId, 'quantity': quantity, 'side': targetSide});
    return reply;
  }
}

class _Wallet extends EconomyRepo {
  final sent = <_Json>[];

  @override
  Future<_Json?> getWalletBalances({bool isShowLoader = false}) async => null;

  @override
  Future<_Json?> sendGift({
    String? receiverId,
    required String giftId,
    required String roomId,
    int quantity = 1,
    String scope = 'user',
    String? clientGiftId,
    List<String>? seatedUserIds,
    String? sessionType,
    bool isShowLoader = true,
  }) async {
    sent.add({'to': receiverId, 'room': roomId, 'gift': giftId});
    return {'statusCode': 1, 'data': <String, dynamic>{}};
  }
}

const _catalog = [
  {'id': 'rose', 'name': 'Rose', 'price': '10', 'category': 'Popular'},
  {'id': 'car', 'name': 'Car', 'price': '300', 'category': 'Popular'},
];

PkAudienceMember _person(String id, {int points = 0}) => PkAudienceMember(
  userId: id,
  displayName: id,
  avatarUrl: 'https://x.test/$id.png',
  points: points,
);

void main() {
  late LiveBroadcastController live;
  late PkV1Controller pk;
  late _PkApi api;
  late _Wallet wallet;

  Future<void> run(
    WidgetTester tester,
    Future<void> Function() body, {
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final messenger = tester.binding.defaultBinaryMessenger;
    for (final name in [
      'plugins.it_nomads.com/flutter_secure_storage',
      'dev.fluttercommunity.plus/connectivity',
      'plugins.flutter.io/path_provider',
      'plugins.zego.im/zego_express_engine',
    ]) {
      messenger.setMockMethodCallHandler(MethodChannel(name), (call) async {
        return call.method == 'sendBroadcastMessage'
            ? {'errorCode': 0, 'messageID': 1}
            : null;
      });
    }
    await http.runWithClient(() async {
      await tester.pumpWidget(
        ToastificationWrapper(
          child: ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, _) =>
                const GetMaterialApp(home: Scaffold(body: Text('my room'))),
          ),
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
      api = _PkApi();
      wallet = _Wallet();
      pk = Get.put(PkV1Controller(repo: api, economyRepo: wallet));
      GiftCatalogStore.ensureRegistered().gifts.assignAll(_catalog);
      live = Get.put(LiveBroadcastController());
      live.giftCatalog.assignAll(_catalog);
      pk.selfUserId = 'viewer';
      pk.bindLiveRoomContext(roomId: 'room-1', name: 'Priya', hostId: 'host-1');
      PkSideInfo side(int n, String name) => PkSideInfo(
        hostId: 'host-$n',
        displayName: name,
        avatarUrl: '',
        roomId: 'room-$n',
        score: 0,
      );
      pk.applySessionForTest(
        PkSession(
          pkId: 'gift-pk',
          status: PkSessionStatus.battleActive,
          mode: 'ONE_VS_ONE',
          durationSec: 180,
          remainingSec: 150,
          startsAt: null,
          endsAt: DateTime.now().toUtc().add(const Duration(seconds: 150)),
          serverTime: null,
          currentUserSide: PkBattleSide.none,
          sideA: side(1, 'Priya'),
          sideB: side(2, 'Neha'),
        ),
      );
      await tester.pump();
      await body();
      pk.clearEmbeddedBattle();
      await Get.delete<LiveBroadcastController>(force: true);
    }, () => MockClient((_) async => http.Response('{"success":false}', 403)));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 15));
    PkLiveRoomBridge.setActive(false);
    Get.reset();
  }

  for (final size in const [Size(320, 568), Size(390, 844)]) {
    testWidgets('PK sends from the room gift sheet, a 300 coin gift is 300 '
        'on $size', (tester) async {
      await run(tester, size: size, () async {
        live.openGiftsSheet();
        live.openGiftsSheet();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(GiftsBottomSheet), findsOneWidget);
        expect(tester.takeException(), isNull);
        // The room's own catalog, not a second list.
        expect(find.text('Rose'), findsOneWidget);
        await tester.tap(find.text('Team B · Neha'));
        await tester.pump();
        await tester.tap(find.text('Car'));
        await tester.pump();
        await tester.tap(find.text('Send'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(find.text('×1'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(api.gifts, [
          {'gift': 'car', 'quantity': 1, 'side': 'B'},
        ]);
        expect(pk.coinsOf(PkBattleSide.b), 300);
        expect(find.byType(GiftsBottomSheet), findsNothing);
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('a gift the server values at 1 point shows its price', (
    tester,
  ) async {
    await run(tester, () async {
      await pk.loadGiftCatalog();
      expect(pk.giftCatalog.map((g) => g.id), ['rose', 'car']);
      pk.socketEventForTest('PK_GIFT_RECEIVED', {
        'pkId': 'gift-pk',
        'transactionId': 't1',
        'targetSide': 'A',
        'gift': {'id': 'car', 'name': 'Car', 'quantity': 2, 'pkPoints': 2},
        'sender': {'userId': 'amit', 'displayName': 'Amit'},
      });
      expect(pk.coinsOf(PkBattleSide.a), 600);
      expect(pk.recentGiftsA.single.pkPoints, 600);
      await tester.pump(const Duration(seconds: 6));
    });
  });

  testWidgets('the guide example: 2 cars are 600 coins and show once', (
    tester,
  ) async {
    await run(tester, () async {
      const scores = {
        'scoreA': 1200,
        'scoreB': 600,
        'hostA_earnings': 1200,
        'hostB_earnings': 600,
        'hostA_diamonds': 960,
        'hostB_diamonds': 480,
      };
      api.reply = {
        'success': true,
        'data': {'transactionId': 't9', 'targetSide': 'B', ...scores},
      };
      final sent = PkGiftSendResult.fromJson(api.reply['data'] as _Json);
      expect((sent.hostADiamonds, sent.hostBDiamonds), (1200, 600));

      live.selectPkGiftSide(PkBattleSide.b);
      final car = _catalog.firstWhere((g) => g['id'] == 'car');
      expect(await live.sendPkGift(car, comboCount: 2), isTrue);
      // Both events reach the sender too, the score one under three names and
      // here without the quantity.
      pk.socketEventForTest('PK_SCORE_UPDATE', {
        'pkId': 'gift-pk',
        ...scores,
        'lastGift': {
          'transactionId': 't9',
          'giftId': 'car',
          'targetSide': 'B',
          'senderId': 'viewer',
          'coin_value': 600,
        },
      });
      pk.socketEventForTest('PK_GIFT_RECEIVED', {
        'pkId': 'gift-pk',
        'transactionId': 't9',
        'targetSide': 'B',
        ...scores,
        'gift': {'id': 'car', 'name': 'Car', 'quantity': 2, 'pkPoints': 600},
        'sender': {'userId': 'viewer', 'displayName': 'Me'},
      });
      expect(pk.coinsOf(PkBattleSide.a), 1200);
      expect(pk.coinsOf(PkBattleSide.b), 600);
      expect(pk.recentGiftsB.single.quantity, 2);
      expect(pk.recentGiftsB.single.pkPoints, 600);
      await tester.pump(const Duration(seconds: 8));
    });
  });

  testWidgets('a gift the PK API refuses goes the way room gifts go', (
    tester,
  ) async {
    await run(tester, () async {
      api.reply = {'success': false, 'message': 'Bad id', 'httpStatus': 400};
      live.selectPkGiftSide(PkBattleSide.b);
      expect(await live.sendPkGift(_catalog.first), isTrue);
      expect(wallet.sent, [
        {'to': 'host-2', 'room': 'room-2', 'gift': 'rose'},
      ]);
      await tester.pump(const Duration(seconds: 6));
    });
  });

  test('a gift is never sent twice when money or time is the reason', () {
    for (final (message, status) in [
      ('PK scoring has ended', 400),
      ('Insufficient balance', 400),
      ('Insufficient coins balance', 400),
      ('Not enough diamonds', 400),
      ('Server error', 500),
      ('Not authorized, no token', 401),
    ]) {
      expect(
        pkGiftNeedsRoomSend({
          'success': false,
          'message': message,
          'httpStatus': status,
        }),
        isFalse,
        reason: message,
      );
    }
  });

  testWidgets('this room lists only who is in it, never the default people', (
    tester,
  ) async {
    await run(tester, () async {
      _Json people(List<String> ids) => {
        'audienceList': [
          for (final id in ids) {'userId': id, 'displayName': id},
        ],
      };
      void score() => pk.socketEventForTest('PK_SCORE_UPDATE', {
        'pkId': 'gift-pk',
        'sideA': people(['default-1', 'default-2', 'amit']),
        'sideB': people(['bo', 'amit']),
      });
      pk.syncLocalRoomAudience([_person('amit'), _person('riya')]);
      score();
      expect(pk.sideAAudience.map((m) => m.userId), ['amit', 'riya']);
      expect(pk.sideAAudience.first.avatarUrl, 'https://x.test/amit.png');
      expect(pk.sideBAudience.map((m) => m.userId), ['bo']);

      // A gifter who left is no viewer; one who stayed comes first.
      pk.sideATopContributors.assignAll([
        _person('gone', points: 900),
        _person('riya', points: 50),
      ]);
      expect(pkAudienceOf(pk).map((p) => p.member.userId), [
        'riya',
        'amit',
        'bo',
      ]);

      // The host alone in the room.
      pk.syncLocalRoomAudience(const [], connected: true);
      score();
      expect(pk.sideAAudience, isEmpty);
      await tester.pump(const Duration(seconds: 6));
    });
  });

  group('Lucky', () {
    LuckyGift gift() =>
        LuckyGift.fromJson({'id': 'lucky', 'name': 'Lucky', 'price': 10});

    test('a server that fails on the room still gets the gift, once', () async {
      final calls = <_Json>[];
      var ok = 0;
      final s = LuckyGiftSession(
        repo: _LuckyRepo((body) {
          calls.add(body);
          return body.containsKey('channel_id')
              ? null
              : {'statusCode': 1, 'data': <String, dynamic>{}};
        }),
        token: 't',
        isOwner: () => true,
        onSuccess: (_, _, _) => ok++,
        onProblem: (m) => fail(m),
      );
      s.tap(gift(), host: 'h', channel: 'room');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(calls.length, 2);
      expect(calls[1]['clientGiftId'], calls[0]['clientGiftId']);
      expect((ok, s.needsRetry), (1, false));
    });

    test(
      'a refusal is told, and a stuck send clears on the next tap',
      () async {
        final told = <String>[];
        _Json? reply = {'statusCode': 0, 'message': 'Insufficient coins'};
        final ids = <Object?>[];
        final s = LuckyGiftSession(
          repo: _LuckyRepo((body) {
            ids.add(body['clientGiftId']);
            return reply;
          }),
          token: 't',
          isOwner: () => true,
          onSuccess: (_, _, _) {},
          onProblem: told.add,
        );
        Future<void> tap() async {
          s.tap(gift(), host: 'h');
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }

        await tap();
        expect(told.single, contains('Not enough diamonds. You need 10'));
        reply = null;
        await tap();
        expect((told.length, s.needsRetry), (2, true));
        reply = {'statusCode': 1, 'data': <String, dynamic>{}};
        await tap();
        expect(s.needsRetry, isFalse);
        expect(ids[2], ids[1], reason: 'the same send, not a new charge');
      },
    );

    test('a missing clip on the server falls back to the gift picture', () {
      final g = LuckyGift.fromJson({
        'id': '1',
        'icon': 'https://x.test/1.jpeg',
        'animationUrl': 'https://x.test/uploads/avatars/default_avatar.jpg',
      });
      expect(g.animation, 'https://x.test/1.jpeg');
      // What the server sends now for a gift without a clip.
      final empty = {
        'id': '1',
        'iconUrl': 'https://x.test/1.jpeg',
        'animationUrl': '',
      };
      expect(LuckyGift.fromJson(empty).animation, 'https://x.test/1.jpeg');
      final room = GiftMediaUtils.mapGiftFromApi(empty);
      expect(room['animationUrl'], 'https://x.test/1.jpeg');
      expect(room['icon'], 'https://x.test/1.jpeg');
      expect(jsonEncode(LuckyGift.fromJson({'id': '2'}).animation), '""');
    });
  });
}

class _LuckyRepo extends LuckyGiftRepo {
  _LuckyRepo(this.answer);

  final _Json? Function(_Json body) answer;

  @override
  Future<_Json?> send(_Json body, String token) async => answer(Map.of(body));
}
