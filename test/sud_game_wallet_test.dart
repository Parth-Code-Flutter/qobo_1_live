import 'package:flutter_test/flutter_test.dart';
import 'package:qobo_one_live/repo/games/sud_game_repo.dart';

void main() {
  group('Sud login coins', () {
    test('reads coins, and the balance aliases, as an int', () {
      final login = SudLoginCode.tryParse(<String, dynamic>{
        'success': true,
        'data': <String, dynamic>{
          'code': 'login-code',
          'appId': 'app-id',
          'appKey': 'app-key',
          'coins': 714218,
          'balance': 714218,
          'user_coins': 714218,
        },
      });

      expect(login?.coins, 714218);
    });

    test('uses the fallback balance when coins are missing', () {
      final login = SudLoginCode.tryParse(<String, dynamic>{
        'data': <String, dynamic>{
          'code': 'login-code',
          'appId': 'app-id',
          'appKey': 'app-key',
        },
      });

      expect(login?.coins, 28570);
    });

    test('keeps an explicit zero from the API', () {
      final login = SudLoginCode.tryParse(<String, dynamic>{
        'data': <String, dynamic>{
          'code': 'login-code',
          'appId': 'app-id',
          'appKey': 'app-key',
          'coins': 0,
        },
      });

      expect(login?.coins, 0);
    });

    test('parses a numeric string as an int score', () {
      final login = SudLoginCode.tryParse(<String, dynamic>{
        'data': <String, dynamic>{
          'code': 'login-code',
          'appId': 'app-id',
          'appKey': 'app-key',
          'coins': '28570',
        },
      });

      expect(login?.coins, 28570);
    });
  });

  group('Sud chip order', () {
    test('reads the chip amount the game asked to bring in', () {
      final order = SudChipOrder.tryParse('{"cmd":"add_score","value":100}');

      expect(order?.cmd, 'add_score');
      expect(order?.value, 100);
    });

    test('does not invent an amount when the game omits it', () {
      expect(SudChipOrder.tryParse('{"cmd":"add_score"}'), isNull);
      expect(SudChipOrder.tryParse('not-json'), isNull);
    });

    test('uses the balance the order API returns', () {
      final coins = sudRemainingCoins(<String, dynamic>{
        'success': true,
        'data': <String, dynamic>{
          'remainingCoins': 4900,
          'orderAmount': 100,
        },
      });

      expect(coins, 4900);
    });

    test('ignores a refused order so the old balance stays', () {
      expect(
        sudRemainingCoins(<String, dynamic>{
          'success': false,
          'data': <String, dynamic>{'remainingCoins': 0},
        }),
        isNull,
      );
    });
  });
}
