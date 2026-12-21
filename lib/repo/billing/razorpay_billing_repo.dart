import 'package:qobo_one_live/services/api_constants.dart';
import 'package:qobo_one_live/services/api_service.dart';
import 'package:qobo_one_live/utils/api_response_utils.dart';

/// Razorpay pay-in APIs. Does not call `/api/economy/recharge`.
class RazorpayBillingRepo {
  RazorpayBillingRepo({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  final ApiService _apiService;

  Future<Map<String, dynamic>?> getConfig({bool isShowLoader = false}) async {
    final response = await _apiService.getRequest(
      endPoint: RazorpayBillingEndpoints.config,
      isShowLoader: isShowLoader,
    );
    if (response == null) return null;
    return ApiResponseUtils.tryDecodeMap(response.body);
  }

  Future<Map<String, dynamic>?> getPackages({
    String currency = 'INR',
    bool isShowLoader = false,
  }) async {
    final response = await _apiService.getRequest(
      endPoint: RazorpayBillingEndpoints.packages,
      queryParams: {'currency': currency},
      isShowLoader: isShowLoader,
    );
    if (response == null) return null;
    return ApiResponseUtils.tryDecodeMap(response.body);
  }

  /// Creates an order from [packageId] only. Amount and coins stay on the server.
  Future<Map<String, dynamic>?> createOrder({
    required String packageId,
    Map<String, String>? notes,
    bool isShowLoader = true,
  }) async {
    final response = await _apiService.postRequest(
      endPoint: RazorpayBillingEndpoints.createOrder,
      requestModel: <String, dynamic>{
        'packageId': packageId,
        'package_id': packageId,
        if (notes != null && notes.isNotEmpty) 'notes': notes,
      },
      isShowLoader: isShowLoader,
    );
    if (response == null) return null;
    return ApiResponseUtils.tryDecodeMap(response.body);
  }

  Future<Map<String, dynamic>?> verifyPayment({
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
    bool isShowLoader = true,
  }) async {
    final response = await _apiService.postRequest(
      endPoint: RazorpayBillingEndpoints.verifyPayment,
      requestModel: <String, dynamic>{
        'razorpay_order_id': razorpayOrderId,
        'razorpay_payment_id': razorpayPaymentId,
        'razorpay_signature': razorpaySignature,
        'razorpayOrderId': razorpayOrderId,
        'razorpayPaymentId': razorpayPaymentId,
        'razorpaySignature': razorpaySignature,
      },
      isShowLoader: isShowLoader,
    );
    if (response == null) return null;
    return ApiResponseUtils.tryDecodeMap(response.body);
  }

  Future<Map<String, dynamic>?> syncOrder(
    String orderId, {
    bool isShowLoader = false,
  }) async {
    final response = await _apiService.postRequest(
      endPoint: RazorpayBillingEndpoints.syncOrder(orderId),
      requestModel: const <String, dynamic>{},
      isShowLoader: isShowLoader,
    );
    if (response == null) return null;
    return ApiResponseUtils.tryDecodeMap(response.body);
  }

  Future<Map<String, dynamic>?> getOrders({
    int page = 1,
    int limit = 20,
    String? status,
    bool isShowLoader = false,
  }) async {
    final response = await _apiService.getRequest(
      endPoint: RazorpayBillingEndpoints.orders,
      queryParams: {
        'page': '$page',
        'limit': '${limit.clamp(1, 50)}',
        if (status != null && status.trim().isNotEmpty) 'status': status.trim(),
      },
      isShowLoader: isShowLoader,
    );
    if (response == null) return null;
    return ApiResponseUtils.tryDecodeMap(response.body);
  }
}
