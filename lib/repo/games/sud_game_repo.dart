import 'dart:convert';

import 'package:qobo_one_live/services/api_constants.dart';
import 'package:qobo_one_live/services/api_service.dart';
import 'package:qobo_one_live/utils/api_response_utils.dart';

/// Short-lived SUD login returned by `POST /api/v1/sud/get-code`.
class SudLoginCode {
  const SudLoginCode({
    required this.code,
    required this.appId,
    required this.appKey,
    required this.coins,
  });

  final String code;
  final String appId;
  final String appKey;

  /// Wallet balance sent to the game as an int score.
  final int coins;

  static SudLoginCode? tryParse(Map<String, dynamic>? body) {
    final data = body?['data'];
    if (data is! Map) return null;
    final code = data['code']?.toString().trim() ?? '';
    final appId = (data['appId'] ?? data['app_id'])?.toString().trim() ?? '';
    final appKey = (data['appKey'] ?? data['app_key'])?.toString().trim() ?? '';
    if (code.isEmpty || appId.isEmpty || appKey.isEmpty) return null;
    return SudLoginCode(
      code: code,
      appId: appId,
      appKey: appKey,
      coins: nonNegativeInt(data['coins']) ??
          nonNegativeInt(data['balance']) ??
          nonNegativeInt(data['user_coins']) ??
          sudFallbackCoins,
    );
  }
}

/// Balance used when `get-code` does not include a numeric `coins` value.
/// An explicit `0` from the API is kept.
const sudFallbackCoins = 28570;

/// Chip order the game asks for with `mg_common_game_create_order`.
class SudChipOrder {
  const SudChipOrder({required this.cmd, required this.value});

  final String cmd;
  final int value;

  /// Reads `cmd` and `value` from the game event. A missing command is
  /// `add_score`. A missing or non-positive value is not an order.
  static SudChipOrder? tryParse(String dataJson) {
    Map<String, dynamic>? data;
    try {
      final decoded = jsonDecode(dataJson);
      if (decoded is Map) data = Map<String, dynamic>.from(decoded);
    } catch (_) {
      return null;
    }
    if (data == null) return null;
    final value = positiveInt(data['value']);
    if (value == null) return null;
    final cmd = data['cmd']?.toString().trim() ?? '';
    return SudChipOrder(cmd: cmd.isEmpty ? 'add_score' : cmd, value: value);
  }
}

/// `remainingCoins` from `POST /api/v1/sud/order` when the backend accepted it.
int? sudRemainingCoins(Map<String, dynamic>? body) {
  if (body == null || !_orderAccepted(body)) return null;
  final data = body['data'];
  if (data is! Map) return null;
  return nonNegativeInt(data['remainingCoins'] ?? data['remaining_coins']);
}

bool _orderAccepted(Map<String, dynamic> body) {
  if (body['success'] == false) return false;
  if (body['success'] == true) return true;
  final status = ApiResponseUtils.tryGetBodyStatusCode(body);
  return status == 1 || status == 200 || status == 201;
}

int? nonNegativeInt(Object? raw) {
  final value = _asInt(raw);
  if (value == null || value < 0) return null;
  return value;
}

int? positiveInt(Object? raw) {
  final value = _asInt(raw);
  if (value == null || value <= 0) return null;
  return value;
}

int? _asInt(Object? raw) {
  if (raw is int) return raw;
  if (raw is num) return raw.round();
  if (raw is String) {
    final text = raw.trim();
    return int.tryParse(text) ?? double.tryParse(text)?.round();
  }
  return null;
}

class SudGameRepo {
  SudGameRepo({ApiService? api}) : _api = api ?? ApiService();

  final ApiService _api;

  /// Asks the backend for a fresh game code and the current coin balance.
  Future<SudLoginCode?> fetchCode() async {
    final response = await _api.postRequest(
      endPoint: SudEndpoints.getCode,
      requestModel: const <String, dynamic>{},
      isShowLoader: false,
    );
    if (response == null || response.statusCode >= 500) return null;
    return SudLoginCode.tryParse(ApiResponseUtils.tryDecodeMap(response.body));
  }

  /// Brings [order] chips into the game. Returns the balance left afterwards.
  /// A failed call leaves the previous balance unchanged.
  Future<int?> placeOrder(SudChipOrder order) async {
    final response = await _api.postRequest(
      endPoint: SudEndpoints.order,
      requestModel: <String, dynamic>{'cmd': order.cmd, 'value': order.value},
      isShowLoader: false,
    );
    if (response == null || response.statusCode < 200 || response.statusCode >= 300) {
      return null;
    }
    return sudRemainingCoins(ApiResponseUtils.tryDecodeMap(response.body));
  }
}
