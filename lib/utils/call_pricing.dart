/// Price of a 1:1 call, voice or video, in coins.
///
/// The server charges; this is the app's preview and its fallback for replies
/// that do not name a rate.
abstract final class CallPricing {
  CallPricing._();

  static const int hostPerMinute = 1000;
  static const int companyPerMinute = 800;
  static const int callerPerMinute = hostPerMinute + companyPerMinute;

  static const double callerPerSecond = callerPerMinute / 60;

  /// Coins needed to start a call: one full minute.
  static const int minimumToStart = callerPerMinute;

  /// The server ends and charges every call at this length.
  static const int maxCallSeconds = 2 * 60 * 60;

  /// The host's part of what the caller pays per second.
  static double hostRate(double callerRate) =>
      callerRate * hostPerMinute / callerPerMinute;

  /// Call screen arguments from the server's accept reply, if it names rates.
  static Map<String, dynamic> ratesFrom(dynamic data) => data is! Map
      ? const {}
      : {
          'coinsPerSecond': data['coinsPerSecond'] ?? data['coins_per_second'],
          'earnCoinsPerSecond': data['hostCoinsPerSecond'] ?? data['host_coins_per_second'],
        };

  /// Whole coins after [seconds]. The host's rate is not a whole number, so
  /// rounding each second on its own would drift away from 1000 a minute.
  static int total(int seconds, double perSecond) =>
      (seconds * perSecond + 1e-6).floor();

  static String perMinute(double perSecond) => '${(perSecond * 60).round()}';
}
