import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/controllers/pk_v1_controller.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/models/v1/pk_gift_deduper.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/models/v1/pk_v1_models.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/widgets/pk_v1_battle_widgets.dart';
import 'package:qobo_one_live/repo/economy/economy_repo.dart';
import 'package:qobo_one_live/repo/pk/pk_v1_repo.dart';

typedef _Json = Map<String, dynamic>;

class _FakePkRepo extends PkV1Repo {
  _Json? session;
  _Json? result;
  _Json? giftReply;
  List<_Json> catalog = const [];
  final gifts = <_Json>[];

  @override
  Future<_Json?> getSession({
    required String pkId,
    bool isShowLoader = false,
  }) async => session;

  @override
  Future<_Json?> getResult({
    required String pkId,
    bool isShowLoader = false,
  }) async => result;

  @override
  Future<_Json?> getGiftCatalog({bool isShowLoader = false}) async => {
    'success': true,
    'data': {'items': catalog},
  };

  @override
  Future<_Json?> sendGift({
    required String pkId,
    required String giftId,
    required int quantity,
    required String targetSide,
    required String clientRequestId,
    bool isShowLoader = false,
  }) async {
    gifts.add({'giftId': giftId, 'quantity': quantity, 'side': targetSide});
    return giftReply;
  }
}

class _FakeEconomyRepo extends EconomyRepo {
  final roomGifts = <_Json>[];
  bool walletFails = false;

  @override
  Future<_Json?> getWalletBalances({bool isShowLoader = false}) async =>
      walletFails
      ? null
      : {
          'statusCode': 1,
          'data': {'diamonds': 5000, 'coins': 5000},
        };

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
    roomGifts.add({'receiver': receiverId, 'room': roomId, 'gift': giftId});
    return {'statusCode': 1, 'data': <String, dynamic>{}};
  }
}

_Json _battle(
  String id, {
  String status = 'LIVE',
  int duration = 60,
  int remaining = 34,
  int scoreA = 900,
  int scoreB = 400,
}) => {
  'success': true,
  'data': {
    'pkId': id,
    'status': status,
    'durationSec': duration,
    'remainingSec': remaining,
    'sideA': {
      'hostId': 'hostA',
      'displayName': 'Priya',
      'roomId': 'roomA',
      'score': scoreA,
    },
    'sideB': {
      'hostId': 'hostB',
      'displayName': 'Neha',
      'roomId': 'roomB',
      'score': scoreB,
    },
  },
};

PkSession _session(_Json body) => PkSession.fromJson(body['data'] as _Json);

const _rose = PkGiftCatalogItem(
  id: 'rose',
  name: 'Rose',
  iconUrl: '',
  animationUrl: '',
  soundUrl: '',
  coinCost: 10,
  pkPointValue: 10,
);

void main() {
  late _FakePkRepo repo;
  late _FakeEconomyRepo economy;
  late PkV1Controller pk;

  Future<void> start(
    WidgetTester tester, {
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    repo = _FakePkRepo();
    economy = _FakeEconomyRepo();
    pk = PkV1Controller(repo: repo, economyRepo: economy)
      ..selfUserId = 'viewer';
    await tester.pumpWidget(const GetMaterialApp(home: Scaffold()));
  }

  Future<void> stop(WidgetTester tester) async {
    pk.clearEmbeddedBattle();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  Future<int> secondsUntilWinner(WidgetTester tester, {int limit = 40}) async {
    for (var i = 1; i <= limit; i++) {
      await tester.pump(const Duration(seconds: 1));
      if (pk.stage.value == PkArenaStage.finished) return i;
    }
    return -1;
  }

  group('winner timer', () {
    testWidgets('a failed refresh does not lose the winner', (tester) async {
      await start(tester);
      pk.applySessionForTest(_session(_battle('net', remaining: 45)));
      repo.session = null; // every refresh and result call fails from here on

      await tester.pump(const Duration(seconds: 6));
      expect(pk.stage.value, PkArenaStage.battling);
      expect(await secondsUntilWinner(tester), inInclusiveRange(7, 10));
      expect(pk.remainingSeconds.value, 30);
      expect(pk.result.value!.winnerSide, PkBattleSide.a);
      await stop(tester);
    });

    testWidgets('an early 0-0 or TIE answer does not hide the real winner', (
      tester,
    ) async {
      await start(tester);
      repo.result = {
        'success': true,
        'data': {'pkId': 'tie', 'winnerSide': 'TIE', 'scoreA': 0, 'scoreB': 0},
      };
      repo.session = _battle('tie');
      pk.applySessionForTest(_session(_battle('tie')));
      expect(await secondsUntilWinner(tester), greaterThan(0));
      expect(pk.result.value!.winnerSide, PkBattleSide.a);
      expect(pk.result.value!.scoreA, 900);
      await stop(tester);
    });

    testWidgets('a lost "battle started" message still starts the fight', (
      tester,
    ) async {
      await start(tester);
      pk.applySessionForTest(
        _session(_battle('late', status: 'COUNTDOWN', remaining: 5)),
      );
      expect(pk.stage.value, PkArenaStage.starting);
      repo.session = _battle('late', remaining: 50);
      await tester.pump(const Duration(seconds: 3));
      expect(pk.stage.value, PkArenaStage.battling);
      expect(pk.stage.value == PkArenaStage.finished, isFalse);
      await stop(tester);
    });

    testWidgets('the end message without a result still names a winner', (
      tester,
    ) async {
      await start(tester);
      pk.applySessionForTest(_session(_battle('end', remaining: 50)));
      pk.applySessionForTest(
        _session(_battle('end', status: 'ENDED', remaining: 0)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(pk.stage.value == PkArenaStage.finished, isTrue);
      expect(pk.result.value!.winnerSide, PkBattleSide.a);
      await stop(tester);
    });

    testWidgets('a rematch opens while the last winner is on screen', (
      tester,
    ) async {
      await start(tester);
      pk.applySessionForTest(_session(_battle('one', remaining: 32)));
      expect(await secondsUntilWinner(tester), greaterThan(0));
      pk.applySessionForTest(
        _session(_battle('two', remaining: 58, scoreA: 0, scoreB: 0)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(pk.stage.value == PkArenaStage.finished, isFalse);
      expect(pk.session.value!.pkId, 'two');
      expect(pk.interactionsLocked.value, isFalse);
      expect(await secondsUntilWinner(tester), greaterThan(20));
      await stop(tester);
    });

    testWidgets('a wrong phone clock and a missing length are corrected', (
      tester,
    ) async {
      await start(tester);
      final body = _battle('clock', remaining: 100);
      final data = body['data'] as _Json;
      data.remove('durationSec');
      // The server is an hour ahead of this phone.
      data['endsAt'] = DateTime.now()
          .toUtc()
          .add(const Duration(hours: 1, seconds: 100))
          .toIso8601String();
      pk.applySessionForTest(_session(body));
      expect(pk.remainingSeconds.value, inInclusiveRange(98, 100));
      expect(pk.battleDurationSec, 120);
      expect(pk.winnerRevealLeadSec, 30);
      await stop(tester);
    });
  });

  group('audience gifts', () {
    testWidgets('scores, sender and rows update after a gift', (tester) async {
      await start(tester);
      repo.session = _battle('g1', remaining: 55);
      repo.giftReply = {
        'success': true,
        'data': {'scoreA': 910, 'scoreB': 400},
      };
      pk.applySessionForTest(_session(_battle('g1', remaining: 55)));

      for (var i = 0; i < 2; i++) {
        final sent = pk.sendGiftToSide(gift: _rose, side: PkBattleSide.a);
        await tester.pump();
        expect(await sent, isTrue);
      }
      expect(repo.gifts.length, 2);
      expect(repo.gifts.first['side'], 'A');
      expect(pk.scoreA.value, 910);
      expect(pk.recentGiftsA.single.quantity, 2, reason: 'both Roses count');
      expect(pk.recentGiftsA.single.pkPoints, 20);
      expect(pk.sideATopContributors.single.points, 20);
      expect(economy.roomGifts, isEmpty);
      await stop(tester);
    });

    testWidgets('a battle the PK gift API does not know uses the room gift', (
      tester,
    ) async {
      await start(tester);
      repo.session = _battle('g2', remaining: 55);
      repo.giftReply = {'success': false, 'message': 'PK battle not found'};
      pk.applySessionForTest(_session(_battle('g2', remaining: 55)));
      final sent = pk.sendGiftToSide(gift: _rose, side: PkBattleSide.b);
      await tester.pump();
      expect(await sent, isTrue);
      expect(economy.roomGifts.single, {
        'receiver': 'hostB',
        'room': 'roomB',
        'gift': 'rose',
      });
      expect(pk.recentGiftsB.length, 1);
      await stop(tester);
    });

    testWidgets('no reply is never sent twice, so nobody pays twice', (
      tester,
    ) async {
      await start(tester);
      repo.session = _battle('g3', remaining: 55);
      pk.applySessionForTest(_session(_battle('g3', remaining: 55)));
      final sent = pk.sendGiftToSide(gift: _rose, side: PkBattleSide.a);
      await tester.pump();
      expect(await sent, isFalse);
      expect(economy.roomGifts, isEmpty);
      expect(pk.recentGiftsA, isEmpty);
      await tester.pump(const Duration(seconds: 3));
      await stop(tester);
    });

    testWidgets('an unread wallet does not block the gift', (tester) async {
      await start(tester);
      economy.walletFails = true;
      repo.session = _battle('g4', remaining: 55);
      repo.giftReply = {'success': true, 'data': <String, dynamic>{}};
      pk.applySessionForTest(_session(_battle('g4', remaining: 55)));
      final sent = pk.sendGiftToSide(gift: _rose, side: PkBattleSide.a);
      await tester.pump();
      expect(await sent, isTrue);
      await stop(tester);
    });

    for (final size in const [Size(320, 568), Size(390, 844)]) {
      testWidgets('the last of 60 gifts can be sent on $size', (tester) async {
        await start(tester, size: size);
        repo.catalog = [
          for (var i = 1; i <= 60; i++)
            {'id': 'g$i', 'name': 'Gift $i', 'coinCost': i},
        ];
        repo.session = _battle('sheet$size', remaining: 58);
        repo.giftReply = {'success': true, 'data': <String, dynamic>{}};
        final s = _session(repo.session!);
        pk.applySessionForTest(s);
        Get.bottomSheet<void>(
          PkGiftPickerSheet(
            controller: pk,
            sideA: s.sideA,
            sideB: s.sideB,
            initialSide: PkBattleSide.b,
          ),
          isScrollControlled: true,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(
          find.text('Gift 60'),
          300,
          scrollable: find.descendant(
            of: find.byType(GridView),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.tap(find.text('Gift 60'));
        await tester.pump();
        await tester.tap(find.text('x5'));
        await tester.pump();
        expect(find.text('Send · 300'), findsOneWidget);
        await tester.tap(find.text('Send · 300'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(repo.gifts.single, {
          'giftId': 'g60',
          'quantity': 5,
          'side': 'B',
        });
        expect(find.byType(PkGiftPickerSheet), findsNothing);
        expect(tester.takeException(), isNull);
        await stop(tester);
      });
    }
  });

  test('each gift shows once, and repeats of the same gift still show', () {
    var now = DateTime(2026);
    final seen = PkGiftDeduper(now: () => now);
    PkGiftEvent gift(String sender) => PkGiftEvent(
      pkId: 'p',
      targetSide: PkBattleSide.a,
      giftId: 'rose',
      giftName: 'Rose',
      iconUrl: '',
      animationUrl: '',
      soundUrl: '',
      quantity: 1,
      pkPoints: 10,
      senderId: sender,
      senderName: '',
      senderAvatar: '',
    );
    bool take(String sender, PkGiftSource source) =>
        seen.accept(gift(sender), source: source, selfUserId: 'me');

    // Mine: shown when sent; both copies from the server are dropped.
    for (var i = 0; i < 2; i++) {
      expect(take('me', PkGiftSource.ownSend), isTrue);
      expect(take('me', PkGiftSource.scoreUpdate), isFalse);
      expect(take('me', PkGiftSource.giftEvent), isFalse);
    }
    // Someone else's: event plus score copy is one gift, two events are two.
    for (var i = 0; i < 2; i++) {
      expect(take('amit', PkGiftSource.giftEvent), isTrue);
      expect(take('amit', PkGiftSource.scoreUpdate), isFalse);
      now = now.add(const Duration(seconds: 1));
    }
  });

  test('the server number decides which gifts are the same', () {
    PkGiftEvent gift(String id) => PkGiftEvent.fromJson({
      'transaction_id': id,
      'targetSide': 'A',
      'sender_id': 'amit',
      'gift_id': 'rose',
      'gift_name': 'Rose',
      'quantity': 1,
      'coin_value': 10,
    });
    final now = DateTime(2026);
    final seen = PkGiftDeduper(now: () => now);
    bool take(String id, PkGiftSource source) =>
        seen.accept(gift(id), source: source, selfUserId: 'me');

    // Score message first, then the gift event for the same gift.
    expect(take('t1', PkGiftSource.scoreUpdate), isTrue);
    expect(take('t1', PkGiftSource.giftEvent), isFalse);
    // The same gift again within a second, in either order.
    expect(take('t2', PkGiftSource.giftEvent), isTrue);
    expect(take('t2', PkGiftSource.scoreUpdate), isFalse);
    expect(take('t3', PkGiftSource.scoreUpdate), isFalse);
    expect(take('t3', PkGiftSource.giftEvent), isTrue);
  });

  test('server time is read as an ISO date and as a number', () {
    final ms = DateTime.utc(2026, 12, 27, 10).millisecondsSinceEpoch;
    expect(pkServerTimeMs({'serverTime': '2026-12-27T10:00:00.000Z'}), ms);
    expect(pkServerTimeMs({'serverTime': ms}), ms);
    expect(pkServerTimeMs({}), 0);
  });
}
