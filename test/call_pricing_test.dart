import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qobo_one_live/app/user_flow/messages/chat_voice_call/controllers/chat_voice_call_controller.dart';
import 'package:qobo_one_live/repo/call/call_repo.dart';
import 'package:qobo_one_live/repo/calling/calling_repo.dart';
import 'package:qobo_one_live/repo/economy/economy_repo.dart';
import 'package:qobo_one_live/repo/room/room_repo.dart';
import 'package:qobo_one_live/services/chat/call_wallet_check.dart';
import 'package:qobo_one_live/services/chat/chat_call_service.dart';
import 'package:qobo_one_live/services/user_session_controller.dart';
import 'package:qobo_one_live/utils/call_pricing.dart';
import 'package:qobo_one_live/utils/local_storage/controllers/local_storage_controller.dart';
import 'package:toastification/toastification.dart';
import 'package:zego_uikit/zego_uikit.dart';

typedef _Json = Map<String, dynamic>;

class _Service extends ChatCallService {
  final active = StreamController<_Json>.broadcast(sync: true);
  _Json last = {'status': 'ringing'};

  /// Answered this many seconds ago.
  void connected(int seconds) {
    last = {
      'status': 'accepted',
      'connectedAt': DateTime.now()
          .toUtc()
          .subtract(Duration(seconds: seconds, milliseconds: 200))
          .toIso8601String(),
    };
    active.add(last);
  }

  @override
  Stream<_Json> watchActiveCall(String roomId) => active.stream;

  @override
  Future<_Json> fetchActiveCall(String roomId) async => last;

  @override
  Future<void> clearActiveCall(String roomId, {String? endedByUserId}) async {}
}

class _Calls extends CallRepo {
  final ended = <int?>[];

  /// Replies in order; then an empty success.
  final replies = <_Json?>[];

  @override
  Future<_Json?> endDirectCall({
    required String callId,
    required String reason,
    int? durationSeconds,
    String? hostId,
    bool isShowLoader = false,
  }) async {
    ended.add(durationSeconds);
    if (replies.isNotEmpty) return replies.removeAt(0);
    return {'statusCode': 1, 'data': <String, dynamic>{}};
  }
}

class _Wallet extends EconomyRepo {
  int coins = 100000;
  int diamonds = 500;
  bool fails = false;

  @override
  Future<_Json?> getWalletBalances({bool isShowLoader = false}) async => fails
      ? null
      : {
          'statusCode': 1,
          'data': {'coins': coins, 'diamonds': diamonds},
        };

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Rooms extends RoomRepo {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  test('a minute is 1000 for the host and 800 for the company', () {
    const paid = CallPricing.callerPerSecond;
    final earned = CallPricing.hostRate(paid);
    expect(paid, 30);
    expect(CallPricing.total(60, paid), 1800);
    expect(CallPricing.total(60, earned), 1000);
    for (var minutes = 1; minutes <= 600; minutes++) {
      expect(CallPricing.total(minutes * 60, earned), minutes * 1000);
    }
    expect(CallPricing.total(1, earned), 16);
    expect(CallPricing.total(30, earned), 500);
    expect(CallPricing.perMinute(paid), '1800');
    expect(CallPricing.perMinute(earned), '1000');
  });

  test('rates are read in both spellings', () {
    for (final data in [
      {'coinsPerSecond': 30, 'hostCoinsPerSecond': 16.6667},
      {'coins_per_second': 30, 'host_coins_per_second': 16.6667},
    ]) {
      final rates = CallPricing.ratesFrom(data);
      expect(rates['coinsPerSecond'], 30);
      expect(CallPricing.total(60, rates['earnCoinsPerSecond']), 1000);
      expect(CallPricing.total(7200, rates['earnCoinsPerSecond']), 120000);
    }
  });

  test('a call needs one paid minute', () async {
    final wallet = _Wallet()..coins = 1799;
    Future<String?> check([dynamic required]) =>
        CallWalletCheck.problem(required: required, economyRepo: wallet);
    expect(await check(), 'You need 1800 coins to call');
    expect(await check(0), 'You need 1800 coins to call');
    expect(await check(2000), 'You need 2000 coins to call');
    wallet.coins = 1800;
    expect(await check(), isNull);
    wallet
      ..coins = 0
      ..diamonds = 5000;
    expect(await check(), isNull, reason: 'the server decides');
    wallet
      ..diamonds = 0
      ..fails = true;
    expect(await check(), isNull, reason: 'unknown wallet');
  });

  group('call screen', () {
    late _Service service;
    late _Calls calls;
    late _Wallet wallet;

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
            (_) async => null,
          );
      LocalStorage.ensureRegistered();
      // The old bug: this user's own rate was used for the call.
      await Get.put(
        UserSessionController(),
      ).saveProfile({'id': 'me', 'name': 'Aarav', 'coinsPerSecond': 5});
      service = _Service();
      calls = _Calls();
      wallet = _Wallet();
    });

    tearDown(Get.reset);

    Future<ChatVoiceCallController> open(
      WidgetTester tester, {
      required bool isCaller,
      double? rate,
    }) async {
      await tester.pumpWidget(
        const ToastificationWrapper(
          child: GetMaterialApp(home: Scaffold(body: Text('call'))),
        ),
      );
      Get.routing.args = {
        'roomId': 'room',
        'callId': 'call-1',
        'hostId': 'peer',
        'isCaller': isCaller,
        'recordCallHistory': false,
        'coinsPerSecond': ?rate,
      };
      final c = Get.put(
        ChatVoiceCallController(
          callService: service,
          callModuleRepo: calls,
          economyRepo: wallet,
          roomRepo: _Rooms(),
        ),
      );
      await tester.pump();
      return c;
    }

    Future<void> at(WidgetTester tester, int seconds) async {
      service.connected(seconds);
      await tester.pump(const Duration(seconds: 1));
    }

    Future<void> close(WidgetTester tester) async {
      await Get.delete<ChatVoiceCallController>();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 20));
    }

    testWidgets('the caller sees 1800 a minute, also after a refresh', (
      tester,
    ) async {
      final c = await open(tester, isCaller: true);
      expect(c.coinsPerSecond.value, 30);
      await at(tester, 10);
      expect(c.coinsBalance.value, 100000 - 300);
      await at(tester, 60);
      expect(c.coinsBalance.value, 98200);
      expect(c.sessionEarningsSubtitle, startsWith('1800/min'));
      await c.loadWalletBalance();
      expect(c.coinsBalance.value, 98200, reason: 'not charged yet');

      wallet.coins = 98200;
      await c.finishCall(refreshInbox: false);
      await tester.pump();
      expect(calls.ended, [60]);
      expect(c.coinsBalance.value, 98200, reason: 'charged now');
      await close(tester);
    });

    testWidgets('a lost end reply is sent again and billing is shown', (
      tester,
    ) async {
      calls.replies.addAll([
        null,
        {
          'statusCode': 1,
          'data': {
            'callId': 'call-1',
            'billing': {
              'durationSeconds': 60,
              'totalCoinsDeducted': 1800,
              'hostEarnedDiamonds': 1000,
              'platformCommission': 800,
            },
          },
        },
      ]);
      final c = await open(tester, isCaller: true);
      await at(tester, 60);
      await c.finishCall(refreshInbox: false);
      await tester.pump();
      expect(calls.ended, [60, 60]);
      expect(c.lastChargeTotalCoinsDeducted.value, 1800);
      expect(c.lastChargeHostEarnedDiamonds.value, 1000);
      await close(tester);
    });

    ZegoUIKitError joinError(int code) => ZegoUIKitError(
      code: ZegoUIKitErrorCode.roomLoginError,
      message:
          'login room error:$code, room id:call-1, large room:false, '
          '${ZegoUIKitErrorCode.expressErrorCodeDocumentTips}',
      method: 'joinRoom',
    );

    testWidgets('a small Zego notice never touches the call', (tester) async {
      final c = await open(tester, isCaller: true);
      c.onZegoError(
        ZegoUIKitError(
          code: 1006001,
          message: 'camera busy ${ZegoUIKitErrorCode.expressErrorCodeDocumentTips}',
          method: 'express-api:enableCamera',
        ),
      );
      c.onCallRoomConnected();
      c.onZegoError(joinError(1002031));
      await tester.pump(const Duration(seconds: 3));
      expect(find.textContaining('5548'), findsNothing);
      expect(find.textContaining('code'), findsNothing);
      expect(calls.ended, isEmpty);
      await at(tester, 10);
      expect(c.coinsBalance.value, 100000 - 300);
      await close(tester);
    });

    for (final caller in [true, false]) {
      testWidgets(
        'a room that never opens ends the call, caller: $caller',
        (tester) async {
          final c = await open(tester, isCaller: caller);
          c.onZegoError(joinError(1002035));
          for (var i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 150));
          }
          expect(
            find.text(
              'Too many calls right now. Please try again in a moment. '
              '(code 1002035)',
            ),
            findsOneWidget,
          );
          await tester.pump(const Duration(seconds: 3));
          await tester.pump(const Duration(seconds: 1));
          expect(c.didForceLeaveOutgoingRing, isTrue);
          await close(tester);
        },
      );
    }

    testWidgets('a call ends at 2 hours', (tester) async {
      wallet.coins = 100000000;
      await open(tester, isCaller: true);
      await at(tester, 7190);
      expect(calls.ended, isEmpty);
      await at(tester, 7200);
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 1));
      expect(calls.ended, hasLength(1));
      await close(tester);
    });

    testWidgets('the charge API names the call', (tester) async {
      late _Json body;
      await http.runWithClient(
        () => CallingRepo().chargeCall(
          hostId: 'h',
          durationSeconds: 60,
          callId: 'call-1',
        ),
        () => MockClient((request) async {
          body = jsonDecode(request.body) as _Json;
          return http.Response('{"statusCode":1}', 200);
        }),
      );
      expect(body['callId'], 'call-1');
      expect(body['durationSeconds'], 60);
    });

    testWidgets('the host sees 1000 a minute', (tester) async {
      final c = await open(tester, isCaller: false);
      for (final (seconds, earned) in [(1, 16), (2, 33), (3, 50), (60, 1000)]) {
        await at(tester, seconds);
        expect(c.sessionTotalCoinsEarned, earned, reason: '$seconds s');
      }
      // Earned coins, not bought diamonds.
      expect(c.coinsBalance.value, 101000);
      expect(c.diamondsBalance.value, 500);
      expect(c.sessionEarningsSubtitle, startsWith('1000/min'));
      await close(tester);
    });

    for (final (caller, text) in [
      (true, 'Call ended • 1 min • 1,800 coins spent'),
      (false, 'Call ended • 1 min • 1,000 coins earned'),
    ]) {
      testWidgets('the final bill is shown, caller: $caller', (tester) async {
        calls.replies.add({
  'statusCode': 1,
  'data': {
    'callId': 'call-1',
    'billing': {
      'durationSeconds': 60,
      'totalCoinsDeducted': 1800,
      'hostEarnedDiamonds': 1000,
      'platformCommission': 800,
    },
  },
});
        final c = await open(tester, isCaller: caller);
        await at(tester, 60);
        await c.finishCall(refreshInbox: false);
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 150));
        }
        expect(find.text(text), findsOneWidget);
        await close(tester);
      });
    }

    testWidgets('the caller sees the bought coins go down, not the earned', (
      tester,
    ) async {
      wallet
        ..coins = 70000
        ..diamonds = 5000;
      final c = await open(tester, isCaller: true);
      expect(c.coinsBalance.value, 5000);
      await at(tester, 60);
      expect(c.coinsBalance.value, 3200);
      wallet.diamonds = 3200;
      await c.finishCall(refreshInbox: false);
      await tester.pump();
      expect(c.coinsBalance.value, 3200);
      await close(tester);
    });

    testWidgets('a rate from the server wins', (tester) async {
      final c = await open(tester, isCaller: true, rate: 36);
      await at(tester, 60);
      expect(c.coinsBalance.value, 100000 - 2160);
      expect(c.earnCoinsPerSecond.value, 20);
      await close(tester);
    });

    testWidgets('the call ends when the coins are finished', (tester) async {
      wallet.coins = 1000;
      final c = await open(tester, isCaller: true);
      await at(tester, 20);
      expect(calls.ended, isEmpty);
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      expect(find.text('Less than 30 seconds of coins left.'), findsOneWidget);
      // The phone was busy: the next tick is far past the 33 paid seconds.
      await at(tester, 50);
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 1));
      expect(calls.ended.first, 33);
      expect(33 * c.coinsPerSecond.value, lessThanOrEqualTo(1000));
      await close(tester);
    });

    testWidgets('bought coins keep a call going too', (tester) async {
      wallet
        ..coins = 0
        ..diamonds = 5000;
      final c = await open(tester, isCaller: true);
      expect(c.coinsBalance.value, 5000);
      await at(tester, 60);
      expect(c.coinsBalance.value, 3200);
      await c.loadWalletBalance();
      expect(c.coinsBalance.value, 3200);
      await tester.pump(const Duration(seconds: 3));
      expect(calls.ended, isEmpty);
      await close(tester);
    });

    for (final video in [false, true]) {
      testWidgets('5000 coins go down by 30 a second, video: $video', (
        tester,
      ) async {
        wallet.coins = 5000;
        final c = await open(tester, isCaller: true);
        c.isVideo.value = video;
        expect(c.coinsBalance.value, 5000, reason: 'ringing is free');
        for (final (seconds, left) in [
          (1, 4970),
          (10, 4700),
          (30, 4100),
          (60, 3200),
          (90, 2300),
        ]) {
          await at(tester, seconds);
          expect(c.coinsBalance.value, left, reason: '$seconds s');
        }
        await close(tester);
      });
    }

    testWidgets('an unknown wallet never ends a call', (tester) async {
      wallet.fails = true;
      await open(tester, isCaller: true);
      await at(tester, 60);
      await tester.pump(const Duration(seconds: 3));
      expect(calls.ended, isEmpty);
      await close(tester);
    });
  });
}
