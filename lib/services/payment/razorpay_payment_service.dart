import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:qobo_one_live/constants/razorpay_config.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

/// Result of a Razorpay Checkout session.
class RazorpayCheckoutResult {
  const RazorpayCheckoutResult._({
    required this.success,
    this.paymentId,
    this.orderId,
    this.signature,
    this.errorCode,
    this.errorMessage,
    this.cancelled = false,
    this.externalWallet = false,
  });

  factory RazorpayCheckoutResult.success({
    required String paymentId,
    String? orderId,
    String? signature,
  }) {
    return RazorpayCheckoutResult._(
      success: true,
      paymentId: paymentId,
      orderId: orderId,
      signature: signature,
    );
  }

  factory RazorpayCheckoutResult.failure({
    String? errorCode,
    String? errorMessage,
    bool cancelled = false,
    bool externalWallet = false,
  }) {
    return RazorpayCheckoutResult._(
      success: false,
      errorCode: errorCode,
      errorMessage: errorMessage,
      cancelled: cancelled,
      externalWallet: externalWallet,
    );
  }

  final bool success;
  final String? paymentId;
  final String? orderId;
  final String? signature;
  final String? errorCode;
  final String? errorMessage;
  final bool cancelled;
  final bool externalWallet;
}

/// Thin wrapper around [Razorpay]. The Key ID always comes from the backend.
class RazorpayPaymentService {
  RazorpayPaymentService() {
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _onError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _onExternalWallet);
  }

  late final Razorpay _razorpay;
  Completer<RazorpayCheckoutResult>? _pending;

  /// Opens Checkout for a server-created order.
  ///
  /// [keyId], [amountMinorUnits], and [orderId] must come from create-order.
  Future<RazorpayCheckoutResult> openCheckout({
    required String keyId,
    required int amountMinorUnits,
    required String currency,
    required String description,
    required String orderId,
    String? customerName,
    String? email,
    String? contact,
  }) async {
    final key = keyId.trim();
    final oid = orderId.trim();
    if (key.isEmpty || !key.startsWith('rzp_')) {
      return RazorpayCheckoutResult.failure(
        errorCode: 'MISSING_KEY',
        errorMessage: 'Razorpay is not configured.',
      );
    }
    if (oid.isEmpty) {
      return RazorpayCheckoutResult.failure(
        errorCode: 'MISSING_ORDER',
        errorMessage: 'Payment order is missing.',
      );
    }
    if (amountMinorUnits <= 0) {
      return RazorpayCheckoutResult.failure(
        errorCode: 'INVALID_AMOUNT',
        errorMessage: 'Invalid payment amount.',
      );
    }
    if (_pending != null && !_pending!.isCompleted) {
      return RazorpayCheckoutResult.failure(
        errorCode: 'IN_PROGRESS',
        errorMessage: 'Another payment is already in progress.',
      );
    }

    final completer = Completer<RazorpayCheckoutResult>();
    _pending = completer;

    final prefill = <String, dynamic>{
      if (customerName != null && customerName.trim().isNotEmpty)
        'name': customerName.trim(),
      if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
      if (contact != null && contact.trim().isNotEmpty)
        'contact': contact.trim(),
    };

    final options = <String, dynamic>{
      'key': key,
      'amount': amountMinorUnits,
      'currency': currency.toUpperCase(),
      'name': RazorpayConfig.companyName,
      'description': description,
      'order_id': oid,
      'timeout': 300,
      'retry': {'enabled': true, 'max_count': 1},
      'theme': {'color': '#FF4081'},
      if (prefill.isNotEmpty) 'prefill': prefill,
    };

    try {
      _razorpay.open(options);
    } catch (error, stack) {
      if (kDebugMode) {
        debugPrint('Razorpay open failed: $error\n$stack');
      }
      if (!completer.isCompleted) {
        completer.complete(
          RazorpayCheckoutResult.failure(
            errorCode: 'OPEN_FAILED',
            errorMessage: error.toString(),
          ),
        );
      }
    }

    return completer.future;
  }

  void _onSuccess(PaymentSuccessResponse response) {
    final pending = _pending;
    if (pending == null || pending.isCompleted) return;
    pending.complete(
      RazorpayCheckoutResult.success(
        paymentId: response.paymentId?.trim() ?? '',
        orderId: response.orderId?.trim(),
        signature: response.signature?.trim(),
      ),
    );
    _pending = null;
  }

  void _onError(PaymentFailureResponse response) {
    final pending = _pending;
    if (pending == null || pending.isCompleted) return;
    final code = response.code?.toString() ?? '';
    final message = response.message?.toString() ?? 'Payment failed';
    final cancelled =
        code.contains('2') ||
        message.toLowerCase().contains('cancel') ||
        message.toLowerCase().contains('dismiss');
    pending.complete(
      RazorpayCheckoutResult.failure(
        errorCode: code.isEmpty ? 'PAYMENT_ERROR' : code,
        errorMessage: message,
        cancelled: cancelled,
      ),
    );
    _pending = null;
  }

  void _onExternalWallet(ExternalWalletResponse response) {
    final pending = _pending;
    if (pending == null || pending.isCompleted) return;
    final wallet = response.walletName?.trim() ?? '';
    pending.complete(
      RazorpayCheckoutResult.failure(
        errorCode: 'EXTERNAL_WALLET',
        errorMessage: wallet.isEmpty
            ? 'Finish the payment in the wallet, then check status.'
            : 'Finish the payment in $wallet, then check status.',
        externalWallet: true,
      ),
    );
    _pending = null;
  }

  void dispose() {
    if (_pending != null && !_pending!.isCompleted) {
      _pending!.complete(
        RazorpayCheckoutResult.failure(
          errorCode: 'DISPOSED',
          errorMessage: 'Payment cancelled.',
          cancelled: true,
        ),
      );
    }
    _pending = null;
    _razorpay.clear();
  }
}
