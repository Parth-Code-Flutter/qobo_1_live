import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/widgets/pk_audience_sheet.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/controllers/pk_v1_controller.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/models/v1/pk_v1_models.dart';
import 'package:qobo_one_live/repo/economy/economy_repo.dart';
import 'package:qobo_one_live/repo/pk/pk_repo.dart';
import 'package:qobo_one_live/repo/pk/pk_v1_repo.dart';
import 'package:qobo_one_live/repo/room/room_repo.dart';
import 'package:qobo_one_live/services/pk/pk_live_room_bridge.dart';
import 'package:qobo_one_live/services/user_photo_lookup.dart';

typedef _Json = Map<String, dynamic>;

class _PkApi extends PkV1Repo {
  _Json? session = {'success': false, 'message': 'Not a participant'};
  _Json? giftReply;
  int sessionCalls = 0;

  @override
  Future<_Json?> getSession({
    required String pkId,
    bool isShowLoader = false,
  }) async {
    sessionCalls++;
    return session;
  }

  @override
  Future<_Json?> getResult({
    required String pkId,
    bool isShowLoader = false,
  }) async => null;

  @override
  Future<_Json?> getGiftCatalog({bool isShowLoader = false}) async => null;

  @override
  Future<_Json?> sendGift({
    required String pkId,
    required String giftId,
    required int quantity,
    required String targetSide,
    required String clientRequestId,
    bool isShowLoader = false,
  }) async => giftReply;
}

class _RoomPkApi extends PkRepo {
  _Json? active;

  @override
  Future<_Json?> getActivePk({
    required String roomId,
    bool isShowLoader = false,
  }) async => active;
}

class _Rooms extends RoomRepo {
  @override
  Future<_Json?> listActiveRooms({
    String? type, // 'audio'/'video' or legacy 'AUDIO'/'VIDEO'
    String? country,
    String? category,
    int page = 1,
    int limit = 20,
    bool isShowLoader = true,
  }) async => {
    'data': [
      {'id': 'room2', 'hostId': 'hostB', 'hostName': 'Neha'},
    ],
  };

  @override
  Future<_Json?> listLiveStreaming({
    String? category,
    String? search,
    int page = 1,
    int limit = 20,
    bool isShowLoader = false,
  }) async => null;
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
    sent.add({'to': receiverId, 'room': roomId});
    return {'statusCode': 1, 'data': <String, dynamic>{}};
  }
}

/// `GET /api/pk/active` as the backend guide documents it.
_Json _active(String id, {int remaining = 100, int s1 = 0, int s2 = 0}) => {
  'success': true,
  'data': {
    'request': null,
    'battle': {
      'id': id,
      'battle_id': id,
      'room1Id': 'room1',
      'room2Id': 'room2',
      'room1Score': s1,
      'room2Score': s2,
      'duration': 120,
      'remainingSeconds': remaining,
      'status': 'active',
    },
  },
};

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
  late _PkApi api;
  late _RoomPkApi rooms;
  late _Wallet wallet;
  late PkV1Controller pk;

  Future<void> enterRoom(WidgetTester tester, {String room = 'room1'}) async {
    api = _PkApi();
    rooms = _RoomPkApi();
    wallet = _Wallet();
    pk = PkV1Controller(
      repo: api,
      legacyPkRepo: rooms,
      roomRepo: _Rooms(),
      economyRepo: wallet,
    )..selfUserId = 'viewer';
    pk.bindLiveRoomContext(
      roomId: room,
      name: room == 'room1' ? 'Priya' : 'Neha',
      hostId: room == 'room1' ? 'hostA' : 'hostB',
    );
    await tester.pumpWidget(
      GetMaterialApp(
        home: const Scaffold(body: Text('home')),
        getPages: [
          GetPage(
            name: '/room',
            page: () => const Scaffold(body: Text('my room')),
          ),
        ],
      ),
    );
    Get.toNamed('/room');
    await tester.pumpAndSettle();
  }

  Future<void> leave(WidgetTester tester) async {
    pk.clearEmbeddedBattle();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 12));
  }

  testWidgets('a viewer the session API refuses still sees the battle', (
    tester,
  ) async {
    await enterRoom(tester);
    final body = _active('v1', s1: 300, s2: 100);
    expect(await pk.watchRoomBattle('v1', activeBody: body), isTrue);
    await tester.pump();
    final s = pk.session.value!;
    expect(PkLiveRoomBridge.isActive.value, isTrue);
    expect((pk.scoreA.value, pk.scoreB.value), (300, 100));
    expect(s.sideA.hostId, 'hostA');
    expect(s.sideB.hostId, 'hostB', reason: 'needed for video and gifts');
    expect(s.sideB.displayName, 'Neha');
    expect(pk.isSelfHost, isFalse);
    await leave(tester);
  });

  testWidgets('teams stay as the server names them in the second room', (
    tester,
  ) async {
    await enterRoom(tester, room: 'room2');
    final old = _active('v2', s1: 300, s2: 100)['data'] as Map;
    final battle = <String, dynamic>{
      ...old['battle'] as Map,
      'sideA': {'hostId': 'hostA'},
      'sideB': {'hostId': 'hostB'},
      'room1': {'room_id': 'room1', 'host_id': 'hostA', 'host_name': 'Priya'},
      'room2': {'room_id': 'room2', 'host_id': 'hostB', 'host_name': 'Neha'},
    };
    final body = <String, dynamic>{
      'success': true,
      'data': {'battle': battle},
    };
    rooms.active = body;
    expect(await pk.watchRoomBattle('v2', activeBody: body), isTrue);
    await tester.pump();
    final s = pk.session.value!;
    expect((s.sideA.hostId, s.sideA.roomId), ('hostA', 'room1'));
    expect((s.sideB.hostId, s.sideB.displayName), ('hostB', 'Neha'));
    expect((pk.scoreA.value, pk.scoreB.value), (300, 100));
    expect(pk.defaultGiftSide, PkBattleSide.b);
    pk.onRoomPkEvent('pk_score_update', {
      'battle_id': 'v2',
      'room1Id': 'room1',
      'room2Id': 'room2',
      'room1Score': 300,
      'room2Score': 150,
      'remainingSeconds': 90,
      'lastGift': {
        'transaction_id': 't1',
        'sender_id': 'amit',
        'sender_name': 'Amit',
        'receiver_room_id': 'room2',
        'gift_id': 'rose',
        'gift_name': 'Rose',
        'quantity': 5,
        'coin_value': 10,
      },
    });
    expect((pk.scoreA.value, pk.scoreB.value), (300, 150));
    expect(pk.recentGiftsB.single.senderName, 'Amit');
    expect(pk.recentGiftsA, isEmpty);
    await leave(tester);
  });

  test('a battle the server calls completed is over', () {
    expect(pkStatusFromRaw('completed'), PkSessionStatus.ended);
  });

  testWidgets('no reply is retried, not treated as a refusal', (tester) async {
    await enterRoom(tester);
    api.session = null;
    expect(
      await pk.watchRoomBattle('slow', activeBody: _active('slow')),
      isFalse,
    );
    expect(pk.session.value, isNull);
    await leave(tester);
  });

  testWidgets('a score message opens the battle for a viewer who missed it', (
    tester,
  ) async {
    await enterRoom(tester);
    rooms.active = _active('late');
    pk.onRoomPkEvent('pk_score_update', {'battle_id': 'late'});
    await tester.pump();
    await tester.pump();
    expect(pk.session.value?.pkId, 'late');
    await leave(tester);
  });

  for (final room in ['room1', 'room2']) {
    testWidgets('room score messages move gift share, seen from $room', (
      tester,
    ) async {
      await enterRoom(tester, room: room);
      final id = 'score_$room';
      rooms.active = _active(id);
      await pk.watchRoomBattle(id, activeBody: rooms.active);
      await tester.pump();
      pk.onRoomPkEvent('pk_score_update', {
        'battle_id': id,
        'room1Id': 'room1',
        'room2Id': 'room2',
        'room1Score': 1200,
        'room2Score': 400,
        'remainingSeconds': 90,
        'lastGift': {
          'sender_id': 'amit',
          'sender_name': 'Amit',
          'receiver_room_id': 'room1',
          'gift_id': 'rose',
          'gift_name': 'Rose',
          'coin_value': 100,
        },
      });
      await tester.pump();
      final own = room == 'room1';
      // This room's host is always Team A on the older API.
      expect(pk.scoreA.value, own ? 1200 : 400);
      expect(pk.scoreB.value, own ? 400 : 1200);
      expect(pk.sideAProgress, own ? 0.75 : 0.25);
      final gifts = own ? pk.recentGiftsA : pk.recentGiftsB;
      expect(gifts.single.senderName, 'Amit');
      final fans = own ? pk.sideATopContributors : pk.sideBTopContributors;
      expect(fans.single.displayName, 'Amit');
      await leave(tester);
    });
  }

  testWidgets('pk_completed names the winning room and returns to my room', (
    tester,
  ) async {
    await enterRoom(tester);
    rooms.active = _active('done', s1: 50, s2: 50);
    await pk.watchRoomBattle('done', activeBody: rooms.active);
    await tester.pump();
    pk.onRoomPkEvent('pk_completed', {
      'battleId': 'done',
      'winnerId': 'room2',
      'room1Id': 'room1',
      'room2Id': 'room2',
      'room1Score': 50,
      'room2Score': 50,
      'status': 'completed',
    });
    await tester.pump(const Duration(milliseconds: 300));
    expect(pk.stage.value == PkArenaStage.finished, isTrue);
    expect(pk.result.value!.winnerSide, PkBattleSide.b);
    await tester.pump(const Duration(seconds: 11));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('my room'), findsOneWidget);
    expect(PkLiveRoomBridge.isActive.value, isFalse);
    await leave(tester);
  });

  testWidgets('2 minute battle: winner at 0:30, then my room, never again', (
    tester,
  ) async {
    await enterRoom(tester);
    rooms.active = _active('two', remaining: 34, s1: 900, s2: 400);
    await pk.watchRoomBattle('two', activeBody: rooms.active);
    var shownAt = -1;
    for (var i = 0; i < 8 && shownAt < 0; i++) {
      await tester.pump(const Duration(seconds: 1));
      if (pk.stage.value == PkArenaStage.finished) {
        shownAt = pk.remainingSeconds.value;
      }
    }
    expect(shownAt, 30);
    expect(pk.result.value!.winnerSide, PkBattleSide.a);

    // Stays for the rest of the battle clock, not a few seconds.
    await tester.pump(const Duration(seconds: 27));
    expect(pk.stage.value == PkArenaStage.finished, isTrue);
    expect(find.text('my room'), findsOneWidget, reason: 'no other screen');
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('my room'), findsOneWidget);
    expect(pk.session.value, isNull);
    expect(pk.interactionsLocked.value, isFalse);

    // The server still calls it active for the last half minute.
    expect(
      await pk.watchRoomBattle('two', activeBody: _active('two')),
      isFalse,
    );
    pk.onRoomPkEvent('pk_score_update', {'battle_id': 'two'});
    pk.onRoomPkEvent('pk_completed', {'battleId': 'two'});
    await tester.pump(const Duration(seconds: 1));
    expect(pk.stage.value == PkArenaStage.finished, isFalse);
    expect(PkLiveRoomBridge.isActive.value, isFalse);
    await leave(tester);
  });

  testWidgets('the winner can be closed early', (tester) async {
    await enterRoom(tester);
    rooms.active = _active('early', remaining: 31, s1: 9);
    await pk.watchRoomBattle('early', activeBody: rooms.active);
    await tester.pump(const Duration(seconds: 2));
    expect(pk.stage.value, PkArenaStage.finished);
    pk.clearEmbeddedBattle(); // "Close PK" on the stage
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('my room'), findsOneWidget);
    expect(PkLiveRoomBridge.isActive.value, isFalse);
    expect(pk.interactionsLocked.value, isFalse);
    await leave(tester);
  });

  testWidgets('viewers get their photos, once each, also when late', (
    tester,
  ) async {
    const amit = '11197e1d-be4b-4dc1-a796-0795616e41e6';
    final asked = <String>[];
    UserPhotoLookup.instance = UserPhotoLookup(
      fetch: (id) async {
        asked.add(id);
        return {
          'data': {'name': 'Amit', 'displayPicture': 'https://x.test/amit.png'},
        };
      },
    );
    addTearDown(() => UserPhotoLookup.instance = UserPhotoLookup());
    await enterRoom(tester);
    rooms.active = _active('photos');
    await pk.watchRoomBattle('photos', activeBody: rooms.active);
    // Zego: no dashes, no photo. The API row is the same person.
    pk.syncLocalRoomAudience([
      PkAudienceMember(
        userId: amit.replaceAll('-', ''),
        displayName: 'Viewer',
        avatarUrl: '',
      ),
      const PkAudienceMember(userId: amit, displayName: 'Amit', avatarUrl: ''),
      const PkAudienceMember(
        userId: 'riya',
        displayName: 'Riya',
        avatarUrl: 'https://x.test/r.png',
      ),
    ]);
    await tester.pump(const Duration(milliseconds: 50));
    final people = pkAudienceOf(pk);
    expect(asked, [amit]);
    expect([for (final p in people) p.member.displayName], ['Amit', 'Riya']);
    expect(people.first.member.avatarUrl, 'https://x.test/amit.png');

    // A photo that reaches the room later replaces the initials.
    pk.syncLocalRoomAudience(const [
      PkAudienceMember(
        userId: 'bo',
        displayName: 'Bo',
        avatarUrl: 'https://x.test/b.png',
      ),
    ]);
    expect(pkAudienceOf(pk).single.member.avatarUrl, 'https://x.test/b.png');
    await leave(tester);
  });

  testWidgets('a gift no message told us about shows from the score', (
    tester,
  ) async {
    await enterRoom(tester);
    rooms.active = _active('missed', s1: 20, s2: 10);
    await pk.watchRoomBattle('missed', activeBody: rooms.active);
    await tester.pump();
    expect(pk.recentGiftsB, isEmpty);
    // Only the regular refresh brings the other room's score.
    rooms.active = _active('missed', remaining: 95, s1: 20, s2: 60);
    await pk.refreshSession('missed');
    expect(pk.coinsOf(PkBattleSide.b), 60);
    await tester.pump(const Duration(seconds: 4));
    expect(pk.recentGiftsB.single.pkPoints, 50);
    expect(pk.recentGiftsA, isEmpty);
    await leave(tester);
  });

  testWidgets('a gift already shown is not shown again from the score', (
    tester,
  ) async {
    await enterRoom(tester);
    rooms.active = _active('seen');
    await pk.watchRoomBattle('seen', activeBody: rooms.active);
    await tester.pump();
    rooms.active = _active('seen', remaining: 95, s2: 50);
    pk.onRoomChatGift(
      const PkGiftEvent(
        pkId: 'seen',
        targetSide: PkBattleSide.b,
        giftId: 'rose',
        giftName: 'Rose',
        iconUrl: '',
        animationUrl: '',
        soundUrl: '',
        quantity: 1,
        pkPoints: 50,
        senderId: 'amit',
        senderName: 'Amit',
        senderAvatar: '',
      ),
    );
    await tester.pump(const Duration(seconds: 6));
    expect(pk.scoreB.value, 50);
    expect(pk.coinsOf(PkBattleSide.b), 50);
    expect(pk.recentGiftsB.single.giftName, 'Rose');
    expect(pk.recentGiftsB.single.quantity, 1);
    await leave(tester);
  });

  for (final (name, target) in [
    ('the host', {'receiver_id': 'hostB'}),
    ('nobody', <String, dynamic>{}),
  ]) {
    testWidgets('a server gift naming $name finds its team', (tester) async {
      await enterRoom(tester);
      rooms.active = _active('team');
      await pk.watchRoomBattle('team', activeBody: rooms.active);
      await tester.pump();
      pk.onRoomPkEvent('pk_score_update', {
        'battle_id': 'team',
        'room1Id': 'room1',
        'room2Id': 'room2',
        'room1Score': 0,
        'room2Score': 100,
        'lastGift': {
          'sender_id': 'amit',
          'sender_name': 'Amit',
          'gift_id': 'rose',
          'gift_name': 'Rose',
          'coin_value': 100,
          ...target,
        },
      });
      await tester.pump();
      expect(pk.recentGiftsB.single.senderName, 'Amit');
      expect(pk.coinsOf(PkBattleSide.b), 100);
      await leave(tester);
    });
  }

  testWidgets('a gift seen in room chat and on the socket shows once', (
    tester,
  ) async {
    await enterRoom(tester);
    rooms.active = _active('chat');
    await pk.watchRoomBattle('chat', activeBody: rooms.active);
    const gift = PkGiftEvent(
      pkId: 'chat',
      targetSide: PkBattleSide.a,
      giftId: 'rose',
      giftName: 'Rose',
      iconUrl: '',
      animationUrl: '',
      soundUrl: '',
      quantity: 5,
      pkPoints: 50,
      senderId: 'amit',
      senderName: 'Amit',
      senderAvatar: '',
    );
    pk.onRoomChatGift(gift);
    pk.onRoomPkEvent('pk_score_update', {
      'battle_id': 'chat',
      'room1Id': 'room1',
      'room2Id': 'room2',
      'room1Score': 50,
      'room2Score': 0,
      'lastGift': {
        'sender_id': 'amit',
        'receiver_room_id': 'room1',
        'gift_id': 'rose',
        'gift_name': 'Rose',
        'coin_value': 50,
      },
    });
    await tester.pump();
    expect(pk.recentGiftsA, hasLength(1));
    expect(pk.sideATopContributors.single.points, 50);
    expect(pk.scoreA.value, 50);
    await leave(tester);
  });

  testWidgets('a sheet opened over the winner does not trap or close my room', (
    tester,
  ) async {
    await enterRoom(tester);
    rooms.active = _active('sheet', remaining: 31, s1: 9);
    await pk.watchRoomBattle('sheet', activeBody: rooms.active);
    await tester.pump(const Duration(seconds: 2));
    expect(pk.stage.value == PkArenaStage.finished, isTrue);
    Get.bottomSheet<void>(const SizedBox(height: 80, child: Text('sheet')));
    await tester.pump(const Duration(seconds: 31));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('sheet'), findsOneWidget);
    Get.back<void>();
    await tester.pumpAndSettle();
    expect(find.text('my room'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('a battle the server closed silently still ends', (tester) async {
    await enterRoom(tester);
    rooms.active = _active('gone', remaining: 110, s1: 10, s2: 70);
    await pk.watchRoomBattle('gone', activeBody: rooms.active);
    rooms.active = {
      'success': true,
      'data': {'request': null, 'battle': null},
    };
    await tester.pump(const Duration(seconds: 11));
    await tester.pump(const Duration(milliseconds: 100));
    expect(pk.result.value?.winnerSide, PkBattleSide.b);
    await leave(tester);
  });

  testWidgets('a gift reaches the other host and moves the share at once', (
    tester,
  ) async {
    await enterRoom(tester);
    rooms.active = _active('gift', s1: 30);
    await pk.watchRoomBattle('gift', activeBody: rooms.active);
    await tester.pump();
    final sent = pk.sendGiftToSide(gift: _rose, side: PkBattleSide.b);
    await tester.pump();
    expect(await sent, isTrue);
    expect(wallet.sent.single, {'to': 'hostB', 'room': 'room2'});
    expect(pk.scoreB.value, 10);
    expect(pk.sideBTopContributors.single.userId, 'viewer');

    // The server's score replaces the early points instead of adding to them.
    rooms.active = _active('gift', s1: 30, s2: 8);
    await tester.pump(const Duration(seconds: 5));
    expect(pk.scoreB.value, 8);
    expect(
      pk.sideBTopContributors.single.userId,
      'viewer',
      reason: 'a viewer stays among the fans after a refresh',
    );
    await leave(tester);
  });

  testWidgets('viewers of this room join and leave the audience strip', (
    tester,
  ) async {
    await enterRoom(tester);
    rooms.active = _active('crowd');
    await pk.watchRoomBattle('crowd', activeBody: rooms.active);
    PkAudienceMember person(String id) =>
        PkAudienceMember(userId: id, displayName: id, avatarUrl: '');
    pk.syncLocalRoomAudience([
      person('viewer'),
      person('amit'),
      person('hostA'),
    ]);
    expect(pk.sideAAudience.map((m) => m.userId), ['viewer', 'amit']);
    pk.syncLocalRoomAudience([person('viewer'), person('riya')]);
    expect(pk.sideAAudience.map((m) => m.userId), ['viewer', 'riya']);
    await tester.pump(const Duration(seconds: 6));
    expect(pk.sideAAudience.length, 2, reason: 'a refresh keeps them');
    await leave(tester);
  });
}
