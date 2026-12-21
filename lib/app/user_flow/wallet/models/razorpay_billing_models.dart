/// Razorpay config from `GET /api/billing/razorpay/config`.
class RazorpayConfigInfo {
  const RazorpayConfigInfo({
    required this.keyId,
    required this.currency,
    required this.mode,
    required this.isConfigured,
  });

  final String keyId;
  final String currency;
  final String mode;
  final bool isConfigured;

  factory RazorpayConfigInfo.fromJson(Map<String, dynamic> json) {
    return RazorpayConfigInfo(
      keyId: _text(json['keyId'] ?? json['key_id']),
      currency: _text(json['currency']).isEmpty
          ? 'INR'
          : _text(json['currency']),
      mode: _text(json['mode']),
      isConfigured: json['isConfigured'] == true || json['is_configured'] == true,
    );
  }
}

/// One INR pack from `GET /api/billing/razorpay/packages`.
class RazorpayCoinPackage {
  const RazorpayCoinPackage({
    required this.id,
    required this.name,
    required this.coins,
    required this.amount,
    required this.amountInPaise,
    required this.currency,
  });

  final String id;
  final String name;
  final num coins;
  final num amount;
  final int amountInPaise;
  final String currency;

  factory RazorpayCoinPackage.fromJson(Map<String, dynamic> json) {
    final coins = _num(json['coins']);
    final amount = _num(json['amount']);
    final paiseRaw = json['amountInPaise'] ?? json['amount_in_paise'];
    final paise = paiseRaw is num
        ? paiseRaw.round()
        : int.tryParse(paiseRaw?.toString() ?? '') ?? (amount * 100).round();
    return RazorpayCoinPackage(
      id: _text(json['id'] ?? json['packageId'] ?? json['package_id']),
      name: _text(json['name']).isEmpty ? 'Coin Package' : _text(json['name']),
      coins: coins,
      amount: amount,
      amountInPaise: paise < 0 ? 0 : paise,
      currency: _text(json['currency']).isEmpty
          ? 'INR'
          : _text(json['currency']),
    );
  }
}

/// Order created by `POST /create-order`. `keyId` is the only checkout key.
class RazorpayCreatedOrder {
  const RazorpayCreatedOrder({
    required this.razorpayOrderId,
    required this.keyId,
    required this.amountInPaise,
    required this.currency,
    required this.coins,
    required this.packageName,
    required this.prefillName,
    required this.prefillEmail,
    required this.prefillContact,
  });

  final String razorpayOrderId;
  final String keyId;
  final int amountInPaise;
  final String currency;
  final num coins;
  final String packageName;
  final String prefillName;
  final String prefillEmail;
  final String prefillContact;

  factory RazorpayCreatedOrder.fromJson(Map<String, dynamic> json) {
    final prefill = json['prefill'] is Map
        ? Map<String, dynamic>.from(json['prefill'] as Map)
        : const <String, dynamic>{};
    final paiseRaw = json['amountInPaise'] ?? json['amount_in_paise'];
    return RazorpayCreatedOrder(
      razorpayOrderId: _text(
        json['razorpayOrderId'] ?? json['razorpay_order_id'] ?? json['orderId'],
      ),
      keyId: _text(json['keyId'] ?? json['key_id']),
      amountInPaise: paiseRaw is num
          ? paiseRaw.round()
          : int.tryParse(paiseRaw?.toString() ?? '') ?? 0,
      currency: _text(json['currency']).isEmpty
          ? 'INR'
          : _text(json['currency']),
      coins: _num(json['coins']),
      packageName: _text(json['packageName'] ?? json['package_name']),
      prefillName: _text(prefill['name']),
      prefillEmail: _text(prefill['email']),
      prefillContact: _text(prefill['contact']),
    );
  }
}

/// Shared result of verify-payment and order sync.
class RazorpaySettlement {
  const RazorpaySettlement({
    required this.status,
    required this.alreadyProcessed,
    required this.coinsCredited,
    required this.totalOrderCoins,
    this.newBalance,
  });

  final String status;
  final bool alreadyProcessed;
  final num coinsCredited;
  final num totalOrderCoins;
  final num? newBalance;

  bool get isPaid => status.toUpperCase() == 'PAID';
  bool get isFailed => status.toUpperCase() == 'FAILED';
  bool get isPending => !isPaid && !isFailed && status.toUpperCase() != 'REFUNDED';

  /// Reads verify-payment and all three `/sync` shapes.
  factory RazorpaySettlement.fromData(Map<String, dynamic> data) {
    final order = data['order'] is Map
        ? Map<String, dynamic>.from(data['order'] as Map)
        : const <String, dynamic>{};
    final status = _text(data['status'] ?? order['status']);
    final balanceRaw = data['newBalance'] ?? data['new_balance'];
    return RazorpaySettlement(
      status: status,
      alreadyProcessed:
          data['alreadyProcessed'] == true || data['already_processed'] == true,
      coinsCredited: _num(data['coinsCredited'] ?? data['coins_credited']),
      totalOrderCoins: _num(
        data['totalOrderCoins'] ??
            data['total_order_coins'] ??
            order['coinsToCredit'] ??
            order['coins_to_credit'],
      ),
      newBalance: balanceRaw == null ? null : _num(balanceRaw),
    );
  }
}

String _text(dynamic value) {
  final text = value?.toString().trim() ?? '';
  if (text.isEmpty || text == 'null') return '';
  return text;
}

num _num(dynamic value) {
  if (value is num) return value;
  return num.tryParse(value?.toString() ?? '') ?? 0;
}
