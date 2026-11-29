import 'package:flutter_test/flutter_test.dart';
import 'package:qobo_one_live/services/gifts/lucky_gift_reward.dart';

void main() {
  test('winner notice reads a nested room broadcast', () {
    final notice = LuckyGiftRewardNotice.tryParse({
      'event': 'lucky_gift_reward',
      'data': {
        'transaction_id': 'tx-1',
        'channel_id': 'room-9',
        'sender': {'id': 'idc1057300', 'name': 'Niks'},
        'gift': {'name': 'Lucky Clover', 'isLucky': true},
        'luckyRewardCoins': 700,
        'luckyRewardBonus': 200,
        'combo': 5,
      },
    });

    expect(notice, isNotNull);
    expect(notice!.id, 'tx-1');
    expect(notice.winnerId, 'idc1057300');
    expect(notice.winnerName, 'Niks');
    expect(notice.giftName, 'Lucky Clover');
    expect(notice.total, 700);
    expect(notice.bonus, 200);
    expect(notice.combo, 5);
    expect(notice.roomId, 'room-9');
    expect(notice.chatLine, 'Niks won 700 coins on Lucky Clover');
  });

  test('a zero-coin payload is not a winner banner', () {
    expect(
      LuckyGiftRewardNotice.tryParse({
        'event': 'lucky_gift_reward',
        'luckyRewardCoins': 0,
        'sender': {'name': 'Niks'},
      }),
      isNull,
    );
  });

  test(
    'snake_case diamond balance is accepted and a replay is not announced',
    () {
      expect(
        readLuckyDiamondBalance({'user_coins': '1,200', 'userCoins': null}),
        1200,
      );
      expect(
        readLuckyDiamondBalance({
          'luckyReward': {'userCoins': 80},
        }),
        80,
      );
      expect(readLuckyDiamondBalance({'combo': 2}), isNull);
      expect(luckySendShouldBroadcast({'idempotent': false}), isTrue);
      expect(luckySendShouldBroadcast({'idempotent': true}), isFalse);
      expect(luckySendShouldBroadcast({'combo': 1}), isTrue);
    },
  );

  test('a lucky gift_sent is recognized so the clip is not played twice', () {
    expect(
      luckySocketPayloadIsLuckyGift({
        'gift': {'name': 'Clover', 'isLucky': true},
      }),
      isTrue,
    );
    expect(
      luckySocketPayloadIsLuckyGift({
        'data': {
          'type': 'lucky_gift',
          'gift': {'name': 'Clover'},
        },
      }),
      isTrue,
    );
    expect(
      luckySocketPayloadIsLuckyGift({
        'gift': {'name': 'Rose', 'isLucky': false},
      }),
      isFalse,
    );
  });

  group('lucky win gating', () {
    test('threshold reached without a win is not a win', () {
      expect(
        luckyWinCoins({
          'luckyRewardTriggered': false,
          'luckyRewardCoins': 0,
          'luckyReward': {'rewardTriggered': false, 'currentCombo': 5},
        }),
        0,
      );
      // Coins without the trigger flag must not celebrate either.
      expect(
        luckyWinCoins({'luckyRewardTriggered': false, 'luckyRewardCoins': 70}),
        0,
      );
      expect(luckyWinCoins({'luckyRewardCoins': 70}), 0);
    });

    test('a triggered win needs coins above zero', () {
      expect(
        luckyWinCoins({'luckyRewardTriggered': true, 'luckyRewardCoins': 70}),
        70,
      );
      expect(
        luckyWinCoins({'luckyRewardTriggered': true, 'luckyRewardCoins': 0}),
        0,
      );
      expect(
        luckyWinCoins({
          'luckyReward': {'rewardTriggered': true, 'rewardCoins': 40},
        }),
        40,
      );
    });

    test('a socket payload flagged as not triggered is ignored', () {
      expect(
        LuckyGiftRewardNotice.tryParse({
          'event': 'lucky_win',
          'luckyRewardTriggered': false,
          'rewardCoins': 70,
          'winner': {'id': 'u1', 'name': 'Niks'},
        }),
        isNull,
      );
    });

    test('lucky_win alias payload parses like lucky_gift_reward', () {
      final notice = LuckyGiftRewardNotice.tryParse({
        'event': 'lucky_win',
        'type': 'lucky_win',
        'roomId': 'room-1',
        'winner': {'id': 'u1', 'name': 'Niks'},
        'rewardCoins': 70,
        'rewardBonus': 20,
        'timestamp': '2026-11-28T14:35:00.000Z',
      });
      expect(notice, isNotNull);
      expect(notice!.total, 70);
      expect(notice.bonus, 20);
      expect(notice.timestamp, '2026-11-28T14:35:00.000Z');
    });
  });
}
