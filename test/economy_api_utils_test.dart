import 'package:flutter_test/flutter_test.dart';
import 'package:qobo_one_live/repo/economy/economy_api_utils.dart';

void main() {
  group('coin USD conversion', () {
    test('converts recruitment coins into USD', () {
      expect(coinsToUsd(10000), 1);
      expect(coinsToUsd(100000), 10);
      expect(formatUsd(coinsToUsd(10000)), r'$1.00');
    });

    test('converts USD into recruitment coins', () {
      expect(usdToCoins(1), 10000);
      expect(usdToCoins(10), 100000);
    });

    test('formats coins with USD label', () {
      expect(formatCoinsWithUsd(10000), r'10,000 Coins ($1.00)');
      expect(formatCoinsWithUsd(100000), r'100,000 Coins ($10.00)');
    });

    test('uses the same rate for session earnings', () {
      expect(kCoinsPerDollar, kCoinUsdConversionRate);
      expect(coinsToDollars(10000), 1);
      expect(formatWholeUsdFromCoins(9999), r'$0');
      expect(formatWholeUsdFromCoins(12800), r'$1');
      expect(formatWholeUsdFromCoins(100000), r'$10');
    });
  });

  group('gift send balance', () {
    test('reads userCoins or remaining_diamonds from the response', () {
      expect(
        readGiftSendBalance({
          'data': {'userCoins': 1020, 'remaining_diamonds': 1000},
        }),
        1020,
      );
      expect(
        readGiftSendBalance({
          'data': {'remaining_diamonds': 950},
        }),
        950,
      );
      expect(
        readGiftSendBalance({
          'data': {'transactionId': 'tx'},
        }),
        isNull,
      );
      expect(readGiftSendBalance(null), isNull);
    });
  });
}
