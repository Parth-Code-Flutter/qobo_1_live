import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:qobo_one_live/services/gifts/lucky_gift_session.dart';

class FakeLuckyRepo extends LuckyGiftRepo {
  final calls = <Map<String, dynamic>>[];
  bool fail = false;
  bool reject = false;
  bool duplicate = false;
  @override
  Future<Map<String, dynamic>?> catalog() async => {
    'statusCode': 1,
    'data': [
      {
        'id': 'heart',
        'name': 'Heart',
        'price': 100,
        'luckyThreshold': 5,
        'luckyRewardRate': 40,
        'iconUrl': '/heart.png',
      },
    ],
  };
  @override
  Future<Map<String, dynamic>?> send(
    Map<String, dynamic> body,
    String token,
  ) async {
    calls.add(Map.of(body));
    await Future<void>.delayed(Duration.zero);
    if (fail) return null;
    if (reject) return {'statusCode': 0, 'message': 'Insufficient coins'};
    final c = body['combo'] as int;
    if (duplicate)
      return {
        'statusCode': 1,
        'data': {'idempotent': true, 'combo': c},
      };
    return {
      'statusCode': 1,
      'data': {
        'combo': c,
        'userCoins': c == 5 ? 1200 : 1000 - c * 100,
        'luckyRewardTriggered': c == 5,
        'luckyRewardCoins': 700,
        'luckyRewardBonus': 200,
      },
    };
  }
}

Future<void> settle(LuckyGiftSession s) async {
  while (s.busy) {
    await Future<void>.delayed(const Duration(milliseconds: 1));
  }
}

void main() {
  test('catalog row keeps the clip separate from the icon', () {
    final gift = LuckyGift.fromJson({
      'id': 'clover',
      'name': 'Clover',
      'price': 10,
      'iconUrl': 'https://cdn.example.com/clover.png',
      'animationUrl': 'https://cdn.example.com/clover.svga',
      'soundUrl': 'https://cdn.example.com/clover.mp3',
    });
    expect(gift.icon, 'https://cdn.example.com/clover.png');
    expect(gift.animation, 'https://cdn.example.com/clover.svga');
    expect(gift.sound, 'https://cdn.example.com/clover.mp3');

    final thumb = LuckyGift.fromJson({
      'id': 'clover',
      'thumbnail': '',
      'thumbnailUrl': 'https://cdn.example.com/thumb.png',
      'iconUrl': 'https://cdn.example.com/clover.png',
      'animationUrl': 'https://cdn.example.com/clover.svga',
    });
    expect(thumb.icon, 'https://cdn.example.com/thumb.png');
    expect(thumb.animation, 'https://cdn.example.com/clover.svga');

    final clipOnly = LuckyGift.fromJson({
      'id': 'clover',
      'animationUrl': 'https://cdn.example.com/clover.svga',
    });
    expect(clipOnly.icon, '🎁');
    expect(clipOnly.animation, 'https://cdn.example.com/clover.svga');
  });

  test(
    'preview uses each catalog threshold without changing paid combos or wallet',
    () {
      final s = LuckyGiftSession(
        repo: LuckyGiftRepo(),
        token: 'test',
        isOwner: () => true,
        onSuccess: (_, __, ___) => fail('Preview must not send'),
      );
      s.balance = 100;
      for (final threshold in [3, 6, 7]) {
        final gift = LuckyGift.fromJson({
          'id': '$threshold',
          'price': 10,
          'luckyThreshold': threshold,
          'luckyRewardRate': 40,
        });
        for (var i = 1; i <= threshold * 3 + 2; i++) {
          expect(s.previewTap(gift), i % threshold == 0);
          expect(s.displayedCombo(gift.id), i);
        }
      }
      expect(s.balance, 100);
      expect(s.combos, isEmpty);
      s.resetPreview();
      expect(s.displayedCombo('7'), 0);
      s.dispose();
    },
  );

  test('catalog thresholds drive estimates and remaining confirmed sends', () {
    for (final threshold in [2, 3, 4, 5, 6, 7]) {
      final gift = LuckyGift.fromJson({
        'id': 'a',
        'price': 10,
        'luckyThreshold': threshold,
        'luckyRewardRate': 40,
      });
      expect(gift.estimatedReward, threshold * 14);
      expect(gift.remaining(threshold - 1), 1);
      expect(gift.remaining(threshold), threshold);
    }
  });

  test('serial taps advance combos and use server reward/balance', () async {
    final repo = FakeLuckyRepo();
    var successes = 0;
    final s = LuckyGiftSession(
      repo: repo,
      token: 'test',
      isOwner: () => true,
      onSuccess: (_, __, ___) => successes++,
    );
    await s.load();
    for (var i = 0; i < 5; i++) {
      s.tap(s.gifts.first, host: 'host', channel: 'room');
    }
    await settle(s);
    expect(repo.calls.map((c) => c['combo']), [1, 2, 3, 4, 5]);
    expect(repo.calls.map((c) => c['clientGiftId']).toSet().length, 5);
    expect(repo.calls.first['host_id'], 'host');
    expect(repo.calls.first['channel_id'], 'room');
    expect(s.balance, 1200);
    expect(successes, 5);
    expect(s.message, contains('700 Coins'));
    s.dispose();
  });

  test(
    'taps within 2 seconds continue the combo and a longer gap restarts it',
    () async {
      final repo = FakeLuckyRepo();
      var now = DateTime(2026, 10, 27, 14);
      final s = LuckyGiftSession(
        repo: repo,
        token: 'test',
        isOwner: () => true,
        onSuccess: (_, __, ___) {},
        clock: () => now,
      );
      await s.load();
      final gift = s.gifts.first;
      s.tap(gift, host: 'host');
      now = now.add(const Duration(milliseconds: 1500));
      expect(s.continuesFromLastTap(gift.id), isTrue);
      s.tap(gift, host: 'host');
      now = now.add(const Duration(seconds: 3));
      expect(s.continuesFromLastTap(gift.id), isFalse);
      s.tap(gift, host: 'host');
      await settle(s);
      expect(repo.calls.map((c) => c['combo']), [1, 2, 1]);
      expect(repo.calls.map((c) => c['continueTap']), [false, true, false]);
      s.dispose();
    },
  );
  test(
    'uncertain send retries same id and combo without dispatching queued sends',
    () async {
      final repo = FakeLuckyRepo()..fail = true;
      final s = LuckyGiftSession(
        repo: repo,
        token: 'test',
        isOwner: () => true,
        onSuccess: (_, __, ___) {},
      );
      await s.load();
      s.tap(s.gifts.first);
      s.tap(s.gifts.first);
      await settle(s);
      expect(s.needsRetry, true);
      expect(repo.calls.length, 1);
      repo.fail = false;
      await s.retry();
      expect(repo.calls[0], repo.calls[1]);
      expect(s.combos['heart'], 1);
      expect(repo.calls.first.containsKey('host_id'), false);
      s.dispose();
    },
  );
  test(
    'duplicate confirmation advances once without inventing wallet or reward',
    () async {
      final repo = FakeLuckyRepo()..fail = true;
      var successes = 0;
      final s = LuckyGiftSession(
        repo: repo,
        token: 'test',
        isOwner: () => true,
        onSuccess: (_, __, ___) => successes++,
      );
      await s.load();
      s.tap(s.gifts.first);
      await settle(s);
      repo.fail = false;
      repo.duplicate = true;
      await s.retry();
      expect(successes, 1);
      expect(s.balance, isNull);
      expect(s.message, contains('Previous send confirmed'));
      expect(repo.calls.first, repo.calls.last);
      s.dispose();
    },
  );
  test('one send without an answer never locks Lucky for good', () async {
    final repo = FakeLuckyRepo()..fail = true;
    final s = LuckyGiftSession(
      repo: repo,
      token: 'test',
      isOwner: () => true,
      onSuccess: (_, __, ___) {},
    );
    await s.load();
    s.tap(s.gifts.first);
    await settle(s);
    expect(s.needsRetry, isTrue);
    // Closing and opening the sheet loads again. The reason must stay.
    await s.load();
    expect(s.message, contains('Retry'));
    await s.retry();
    await s.retry();
    expect(s.needsRetry, isFalse);
    expect(repo.calls.map((c) => c['clientGiftId']).toSet().length, 1);
    repo.fail = false;
    s.tap(s.gifts.first);
    await settle(s);
    expect(s.combos['heart'], 1);
    expect(repo.calls.last['combo'], 1);
    expect(s.message, contains('4 more for a chance to win'));
    s.dispose();
  });
  test('account switch suppresses old response and further sends', () async {
    final repo = FakeLuckyRepo();
    var owner = true;
    var successes = 0;
    final s = LuckyGiftSession(
      repo: repo,
      token: 'test',
      isOwner: () => owner,
      onSuccess: (_, __, ___) => successes++,
    );
    await s.load();
    s.tap(s.gifts.first);
    owner = false;
    await settle(s);
    s.tap(s.gifts.first);
    expect(successes, 0);
    expect(repo.calls.length, 1);
    s.dispose();
  });
  test('rejected send never advances combo or runs success callback', () async {
    final repo = FakeLuckyRepo()..reject = true;
    var successes = 0;
    final s = LuckyGiftSession(
      repo: repo,
      token: 'test',
      isOwner: () => true,
      onSuccess: (_, __, ___) => successes++,
    );
    await s.load();
    s.tap(s.gifts.first);
    await settle(s);
    expect(successes, 0);
    expect(s.combos, isEmpty);
    expect(s.message, contains('Not enough diamonds. You need 100'));
    s.dispose();
  });
}
