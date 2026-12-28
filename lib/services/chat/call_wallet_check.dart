import 'package:qobo_one_live/repo/economy/economy_api_utils.dart';
import 'package:qobo_one_live/repo/economy/economy_repo.dart';
import 'package:qobo_one_live/utils/call_pricing.dart';

/// Stops a call the caller cannot pay for, before the other phone rings.
abstract final class CallWalletCheck {
  CallWalletCheck._();

  /// The message to show, or null when the call may start.
  ///
  /// [required] is the server's `minWalletCoinsRequired`, when it sent one.
  /// The server checks again, so an unknown wallet lets the call through.
  static Future<String?> problem({
    dynamic required,
    EconomyRepo? economyRepo,
  }) async {
    final fromServer = parseWalletAmount(required);
    final minimum = fromServer > 0 ? fromServer : CallPricing.minimumToStart;
    try {
      final response = await (economyRepo ?? EconomyRepo())
          .getWalletBalances(isShowLoader: false)
          .timeout(const Duration(seconds: 5));
      final data = response?['data'];
      if (!isEconomyApiSuccess(response) || data is! Map) return null;
      final coins = data['coins'] ?? data['coin'] ?? data['balance'];
      if (coins == null) return null;
      // Bought coins are kept apart; with enough of those the server decides.
      if (parseWalletAmount(coins) >= minimum ||
          giftSpendDiamonds(data) >= minimum) {
        return null;
      }
      return 'You need $minimum coins to call';
    } catch (_) {
      return null;
    }
  }
}
