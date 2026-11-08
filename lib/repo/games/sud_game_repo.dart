import 'package:qobo_one_live/services/api_constants.dart';
import 'package:qobo_one_live/services/api_service.dart';
import 'package:qobo_one_live/utils/api_response_utils.dart';

/// Short-lived SUD login returned by `POST /api/v1/sud/get-code`.
class SudLoginCode {
  const SudLoginCode({
    required this.code,
    required this.appId,
    required this.appKey,
  });

  final String code;
  final String appId;
  final String appKey;
}

class SudGameRepo {
  SudGameRepo({ApiService? api}) : _api = api ?? ApiService();

  final ApiService _api;

  /// Asks the backend for a fresh game code. Does not touch the wallet or room.
  Future<SudLoginCode?> fetchCode() async {
    final response = await _api.postRequest(
      endPoint: SudEndpoints.getCode,
      requestModel: const <String, dynamic>{},
      isShowLoader: false,
    );
    if (response == null || response.statusCode >= 500) return null;
    final body = ApiResponseUtils.tryDecodeMap(response.body);
    final data = body?['data'];
    if (data is! Map) return null;
    final code = data['code']?.toString().trim() ?? '';
    final appId = (data['appId'] ?? data['app_id'])?.toString().trim() ?? '';
    final appKey = (data['appKey'] ?? data['app_key'])?.toString().trim() ?? '';
    if (code.isEmpty || appId.isEmpty || appKey.isEmpty) return null;
    return SudLoginCode(code: code, appId: appId, appKey: appKey);
  }
}
