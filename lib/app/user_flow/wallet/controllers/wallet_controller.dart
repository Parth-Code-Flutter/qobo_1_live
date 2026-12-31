import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/services/api_constants.dart';
// Google Play checkout is paused. Wallet purchases use Razorpay on Android and iOS.
// import 'package:qobo_one_live/services/payment/google_play_billing_service.dart';
import 'package:qobo_one_live/repo/billing/razorpay_billing_repo.dart';
import 'package:qobo_one_live/repo/economy/economy_api_utils.dart';
import 'package:qobo_one_live/repo/economy/economy_repo.dart';
import 'package:qobo_one_live/services/payment/razorpay_payment_recovery.dart';
import 'package:qobo_one_live/services/payment/razorpay_payment_service.dart';
import 'package:qobo_one_live/services/payment/razorpay_pending_order_store.dart';

import '../models/razorpay_billing_models.dart';

import '../models/withdraw_config.dart';
import '../models/withdraw_history_item.dart';
import '../models/withdraw_request_result.dart';

class CoinPackage {
  const CoinPackage({
    required this.id,
    required this.name,
    required this.amount,
    required this.price,
    required this.currency,
    this.googlePlayProductId = '',
    this.amountInPaise = 0,
  });

  final String id;
  final String name;
  final int amount;
  final num price;
  final String currency;
  final String googlePlayProductId;

  /// Backend paise for Razorpay. Zero means fall back to [price] × 100.
  final int amountInPaise;

  String get coinsLabel => '$amount Coins';
  String get priceLabel =>
      '$currency ${price % 1 == 0 ? price.toInt() : price}';

  /// Razorpay expects amount in the smallest currency unit (paise for INR).
  int get priceInMinorUnits {
    if (amountInPaise > 0) return amountInPaise;
    final scaled = (price * 100).round();
    return scaled < 0 ? 0 : scaled;
  }

  factory CoinPackage.fromJson(Map<String, dynamic> json) {
    final amountRaw =
        json['amount'] ??
        json['coins'] ??
        json['coin'] ??
        json['coinAmount'] ??
        json['coin_amount'];
    final priceRaw =
        json['price'] ??
        json['amountInr'] ??
        json['amount_inr'] ??
        json['inr'] ??
        json['cost'];
    final id =
        json['id']?.toString() ??
        json['_id']?.toString() ??
        json['packageId']?.toString() ??
        json['package_id']?.toString() ??
        '';
    final currencyRaw =
        json['currency']?.toString() ??
        json['currencyCode']?.toString() ??
        json['currency_code']?.toString() ??
        'INR';

    return CoinPackage(
      id: id,
      googlePlayProductId:
          (json['googlePlayProductId'] ?? json['google_play_product_id'] ?? '')
              .toString()
              .trim(),
      name:
          json['name']?.toString() ??
          json['title']?.toString() ??
          'Coin Package',
      amount: amountRaw is num
          ? amountRaw.round()
          : int.tryParse(amountRaw?.toString() ?? '') ?? 0,
      price: priceRaw is num
          ? priceRaw
          : num.tryParse(priceRaw?.toString() ?? '') ?? 0,
      currency: currencyRaw.trim().isNotEmpty ? currencyRaw.trim() : 'INR',
    );
  }
}

/// Controller for wallet flow.
class WalletController extends GetxController with WidgetsBindingObserver {
  WalletController({
    EconomyRepo? economyRepo,
    RazorpayBillingRepo? razorpayBillingRepo,
    RazorpayPaymentService? razorpayPaymentService,
  }) : _economyRepo = economyRepo ?? EconomyRepo(),
       _razorpayRepo = razorpayBillingRepo ?? RazorpayBillingRepo(),
       _razorpay = razorpayPaymentService ?? RazorpayPaymentService();

  final EconomyRepo _economyRepo;
  final RazorpayBillingRepo _razorpayRepo;
  final RazorpayPaymentService _razorpay;
  final RazorpayPaymentRecovery _razorpayRecovery = RazorpayPaymentRecovery();
  // Worker? _billingWorker;
  // Google Play checkout is paused so Android uses Razorpay too.
  bool get usesGooglePlay => false;
  // bool get usesGooglePlay => GooglePlayBillingService.isAndroid;
  // GooglePlayBillingService? get billing =>
  //     Get.isRegistered<GooglePlayBillingService>()
  //     ? Get.find<GooglePlayBillingService>()
  //     : null;
  String purchasePrice(CoinPackage plan) => plan.priceLabel;
  // String purchasePrice(CoinPackage plan) => usesGooglePlay
  //     ? billing?.products[plan.googlePlayProductId]?.price ?? 'Unavailable'
  //     : plan.priceLabel;
  // Future<void> buyWithGooglePlay(CoinPackage plan) async {
  //   await billing?.buy(plan.googlePlayProductId);
  // }

  final coinBalance = '0'.obs;
  final diamondBalance = '0'.obs;
  final coinDollarBalance = '\$0.00'.obs;

  /// USD equivalent from wallet API (`dollars`), else at [kCoinsPerDollar].
  final dollarBalance = '\$0.00'.obs;
  final dollarBalanceValue = 0.0.obs;
  final withdrawalLimit = '0'.obs;
  final withdrawableBalance = '0'.obs;
  final withdrawCurrencySymbol = '\$'.obs;
  final isEligibleForWithdrawThisWeek = true.obs;
  final allowedWithdrawTiers = <int>[].obs;
  final withdrawHistory = <WithdrawHistoryItem>[].obs;
  final selectedWithdrawTier = RxnInt();
  final isLoadingWithdrawConfig = false.obs;
  final isLoadingWithdrawHistory = false.obs;
  final isSubmittingWithdrawal = false.obs;
  final withdrawError = ''.obs;
  final packages = <CoinPackage>[].obs;
  final selectedPlanIndex = 0.obs;
  final isLoadingPackages = false.obs;
  final packageError = ''.obs;
  final isBuying = false.obs;

  /// False until `GET /config` says Razorpay is ready.
  final razorpayConfigured = false.obs;
  final pendingRazorpayOrderId = ''.obs;
  final lastRazorpayCoins = 0.obs;

  CoinPackage? get selectedPackage {
    if (packages.isEmpty) return null;
    final index = selectedPlanIndex.value;
    if (index < 0 || index >= packages.length) return null;
    return packages[index];
  }

  @override
  void onInit() {
    super.onInit();
    // if (usesGooglePlay && billing != null) {
    //   _billingWorker = ever(billing!.walletRevision, (_) => loadWallet());
    // }
    WidgetsBinding.instance.addObserver(this);
    loadWallet();
    loadCoinPackages();
    loadWithdrawConfig();
    loadWithdrawHistory();
    unawaitedRefreshPendingOrder();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaitedRefreshPendingOrder();
    }
  }

  void unawaitedRefreshPendingOrder() {
    recoverPendingRazorpayOrder();
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    // _billingWorker?.dispose();
    _razorpay.dispose();
    super.onClose();
  }

  Future<void> loadWallet() async {
    final response = await _economyRepo.getWalletBalances(isShowLoader: false);
    final data = response?['data'];
    if (isEconomyApiSuccess(response) && data is Map) {
      final coins = parseWalletAmount(
        data['coins'] ??
            data['coin'] ??
            data['balance'] ??
            data['coinBalance'] ??
            data['myCoins'] ??
            data['earnings'],
      );
      final diamonds = giftSpendDiamonds(data);
      coinBalance.value = _formatAmount(coins);
      diamondBalance.value = _formatAmount(diamonds);
      coinDollarBalance.value = formatUsd(coinsToDollars(coins));
      final dollars = resolveEarnedDollars(
        data: data,
        diamondsFallback: diamonds,
        coinsFallback: coins,
      );
      dollarBalanceValue.value = dollars;
      dollarBalance.value = formatUsd(dollars);
    }
  }

  /// Refresh wallet and Razorpay packs. Google Play recovery is paused.
  Future<void> refreshPurchases() async {
    // await billing?.recover();
    await loadWallet();
    await loadCoinPackages();
  }

  Future<void> loadCoinPackages() async {
    await _loadRazorpayPackages();
  }

  // Google Play catalog. Paused while Razorpay is the coin checkout.
  // Future<void> loadCoinPackages() async {
  //   isLoadingPackages.value = true;
  //   packageError.value = '';
  //   try {
  //     final response = await _economyRepo.getCoinPackages(isShowLoader: false);
  //     final data = response?['data'];
  //     final list = _extractPackageList(data);
  //     if (isEconomyApiSuccess(response) && list != null) {
  //       final parsed = list
  //           .whereType<Map>()
  //           .map((e) => CoinPackage.fromJson(Map<String, dynamic>.from(e)))
  //           .where((e) => e.id.isNotEmpty && e.amount > 0 && e.price > 0)
  //           .toList();
  //       packages.assignAll(parsed);
  //       await billing?.loadProducts(
  //         parsed
  //             .map((p) => p.googlePlayProductId)
  //             .where((id) => id.isNotEmpty)
  //             .toSet(),
  //       );
  //       if (selectedPlanIndex.value >= parsed.length) {
  //         selectedPlanIndex.value = 0;
  //       }
  //       if (parsed.isEmpty) {
  //         packageError.value = 'No coin packages found.';
  //       }
  //     } else {
  //       packages.clear();
  //       packageError.value =
  //           response?['message']?.toString() ?? 'No coin packages found.';
  //     }
  //   } catch (_) {
  //     packages.clear();
  //     packageError.value = 'Unable to load coin packages.';
  //   } finally {
  //     isLoadingPackages.value = false;
  //   }
  // }

  /// Razorpay packs for Android and iOS.
  Future<void> _loadRazorpayPackages() async {
    isLoadingPackages.value = true;
    packageError.value = '';
    razorpayConfigured.value = false;
    try {
      final configResponse = await _razorpayRepo.getConfig();
      final configData = configResponse?['data'];
      if (!isEconomyApiSuccess(configResponse) || configData is! Map) {
        packages.clear();
        packageError.value =
            configResponse?['message']?.toString() ??
            'Razorpay is unavailable right now.';
        return;
      }
      final config = RazorpayConfigInfo.fromJson(
        Map<String, dynamic>.from(configData),
      );
      razorpayConfigured.value = config.isConfigured;
      if (!config.isConfigured) {
        packages.clear();
        packageError.value = 'Razorpay payments are unavailable right now.';
        return;
      }

      final response = await _razorpayRepo.getPackages(currency: 'INR');
      final data = response?['data'];
      final list = data is List ? data : _extractPackageList(data);
      if (!isEconomyApiSuccess(response) || list == null) {
        packages.clear();
        packageError.value =
            response?['message']?.toString() ?? 'No coin packages found.';
        return;
      }
      final parsed = list
          .whereType<Map>()
          .map(
            (e) => RazorpayCoinPackage.fromJson(Map<String, dynamic>.from(e)),
          )
          .where(
            (e) =>
                e.id.isNotEmpty &&
                e.coins > 0 &&
                e.amount > 0 &&
                e.amountInPaise > 0 &&
                // Broken entries, such as 1 coin for INR 500. Real packs give
                // about 80 coins a rupee.
                !(e.currency == 'INR' && e.coins < e.amount),
          )
          .map(
            (e) => CoinPackage(
              id: e.id,
              name: e.name,
              amount: e.coins.round(),
              price: e.amount,
              currency: e.currency,
              amountInPaise: e.amountInPaise,
            ),
          )
          .toList();
      packages.assignAll(parsed);
      if (selectedPlanIndex.value >= parsed.length) {
        selectedPlanIndex.value = 0;
      }
      if (parsed.isEmpty) {
        packageError.value = 'No coin packages found.';
      }
    } catch (_) {
      packages.clear();
      packageError.value = 'Unable to load coin packages.';
    } finally {
      isLoadingPackages.value = false;
    }
  }

  List? _extractPackageList(dynamic data) {
    if (data is List) return data;
    if (data is Map) {
      final nested =
          data['packages'] ??
          data['items'] ??
          data['list'] ??
          data['plans'] ??
          data['coinPackages'];
      if (nested is List) return nested;
    }
    return null;
  }

  Future<void> loadWithdrawConfig() async {
    isLoadingWithdrawConfig.value = true;
    withdrawError.value = '';
    try {
      final response = await _economyRepo.getWithdrawConfig(
        isShowLoader: false,
      );
      final data = response?['data'];
      if (isEconomyApiSuccess(response) && data is Map) {
        final config = WithdrawConfig.fromJson(Map<String, dynamic>.from(data));
        allowedWithdrawTiers.assignAll(config.allowedTiers);
        withdrawCurrencySymbol.value = config.currencySymbol;
        isEligibleForWithdrawThisWeek.value = config.isEligibleThisWeek;
        withdrawableBalance.value = _formatAmount(config.userBalance);
        withdrawalLimit.value = _formatAmount(config.maxLimit);
        if (selectedWithdrawTier.value != null &&
            !config.allowedTiers.contains(selectedWithdrawTier.value)) {
          selectedWithdrawTier.value = null;
        }
      } else {
        withdrawError.value =
            response?['message']?.toString() ??
            'Unable to load withdrawal config.';
      }
    } catch (_) {
      withdrawError.value = 'Unable to load withdrawal config.';
    } finally {
      isLoadingWithdrawConfig.value = false;
    }
  }

  Future<void> loadWithdrawHistory() async {
    isLoadingWithdrawHistory.value = true;
    try {
      final response = await _economyRepo.getWithdrawHistory(
        isShowLoader: false,
      );
      final data = response?['data'];
      if (isEconomyApiSuccess(response) && data is List) {
        final parsed = data
            .whereType<Map>()
            .map(
              (e) => WithdrawHistoryItem.fromJson(Map<String, dynamic>.from(e)),
            )
            .where((e) => e.transactionId.isNotEmpty)
            .toList();
        withdrawHistory.assignAll(parsed);
      } else {
        withdrawHistory.clear();
      }
    } catch (_) {
      withdrawHistory.clear();
    } finally {
      isLoadingWithdrawHistory.value = false;
    }
  }

  void selectWithdrawTier(int amount) {
    if (!allowedWithdrawTiers.contains(amount)) return;
    selectedWithdrawTier.value = amount;
    // The sheet is outside the page route, so refresh keeps the highlight in sync.
    selectedWithdrawTier.refresh();
  }

  Future<WithdrawRequestResult?> submitWithdrawalRequest({
    String? accountNumber,
    String? ifscCode,
    String? upiId,
  }) async {
    final amount = selectedWithdrawTier.value;
    if (amount == null) {
      withdrawError.value = 'Please select a withdrawal amount.';
      return null;
    }
    if (!isEligibleForWithdrawThisWeek.value) {
      withdrawError.value = 'You have already requested a weekly withdrawal.';
      return null;
    }

    isSubmittingWithdrawal.value = true;
    withdrawError.value = '';
    try {
      final response = await _economyRepo.requestWithdrawal(
        amount: amount,
        accountNumber: accountNumber,
        ifscCode: ifscCode,
        upiId: upiId,
        isShowLoader: true,
      );
      final data = response?['data'];
      if (isEconomyApiSuccess(response) && data is Map) {
        final result = WithdrawRequestResult.fromJson(
          Map<String, dynamic>.from(data),
        );
        await Future.wait([
          loadWallet(),
          loadWithdrawConfig(),
          loadWithdrawHistory(),
        ]);
        return result;
      }
      withdrawError.value =
          response?['message']?.toString() ?? 'Withdrawal request failed.';
      return null;
    } finally {
      isSubmittingWithdrawal.value = false;
    }
  }

  String tierLabel(int amount) => '${withdrawCurrencySymbol.value}$amount';

  /// Creates a Razorpay order, opens Checkout, then verifies on the server.
  ///
  /// Does not call `/api/economy/recharge`. Google Play checkout is paused.
  Future<bool> buyPackageWithRazorpay({CoinPackage? package}) async {
    // if (usesGooglePlay) {
    //   packageError.value = 'Please use Google Play to purchase coins.';
    //   return false;
    // }
    if (isBuying.value) return false;
    if (!razorpayConfigured.value) {
      packageError.value = 'Razorpay payments are unavailable right now.';
      return false;
    }
    final plan = package ?? selectedPackage;
    if (plan == null) {
      packageError.value = 'No coin package selected.';
      return false;
    }

    isBuying.value = true;
    packageError.value = '';
    lastRazorpayCoins.value = 0;
    try {
      final createdResponse = await _razorpayRepo.createOrder(
        packageId: plan.id,
        notes: {
          'platform': _checkoutPlatform(),
          'appVersion': ApiConstants.appVersionLabel,
        },
      );
      final createdData = createdResponse?['data'];
      if (!isEconomyApiSuccess(createdResponse) || createdData is! Map) {
        packageError.value = _razorpayError(
          createdResponse,
          'Unable to start Razorpay checkout.',
        );
        return false;
      }
      final order = RazorpayCreatedOrder.fromJson(
        Map<String, dynamic>.from(createdData),
      );
      if (order.razorpayOrderId.isEmpty ||
          order.keyId.isEmpty ||
          order.amountInPaise <= 0) {
        packageError.value = 'Unable to start Razorpay checkout.';
        return false;
      }

      // Save before Checkout so a killed app can sync this order later.
      await RazorpayPendingOrderStore.save(order.razorpayOrderId);
      pendingRazorpayOrderId.value = order.razorpayOrderId;

      final checkout = await _razorpay.openCheckout(
        keyId: order.keyId,
        amountMinorUnits: order.amountInPaise,
        currency: order.currency,
        description: '${order.coins} Coins - ${order.packageName}',
        orderId: order.razorpayOrderId,
        customerName: order.prefillName,
        email: order.prefillEmail,
        contact: order.prefillContact,
      );

      if (!checkout.success) {
        if (checkout.externalWallet || !checkout.cancelled) {
          final recovered = await checkPendingRazorpayOrder(showErrors: false);
          if (recovered) return true;
        }
        if (checkout.cancelled) {
          packageError.value = 'Payment cancelled.';
        } else {
          packageError.value = checkout.errorMessage?.trim().isNotEmpty == true
              ? checkout.errorMessage!
              : 'Payment failed.';
        }
        return false;
      }

      final paymentId = checkout.paymentId?.trim() ?? '';
      final signature = checkout.signature?.trim() ?? '';
      final paidOrderId = (checkout.orderId?.trim().isNotEmpty == true)
          ? checkout.orderId!.trim()
          : order.razorpayOrderId;
      if (paymentId.isEmpty || signature.isEmpty) {
        final recovered = await checkPendingRazorpayOrder(showErrors: false);
        if (recovered) return true;
        packageError.value =
            'Payment is verifying. Tap Check Status in a moment.';
        return false;
      }

      final verified = await _razorpayRepo.verifyPayment(
        razorpayOrderId: paidOrderId,
        razorpayPaymentId: paymentId,
        razorpaySignature: signature,
      );
      final verifyData = verified?['data'];
      if (isEconomyApiSuccess(verified) && verifyData is Map) {
        final settlement = RazorpaySettlement.fromData(
          Map<String, dynamic>.from(verifyData),
        );
        if (settlement.isPaid || settlement.alreadyProcessed) {
          await _finishPaidRazorpay(settlement);
          return true;
        }
      }

      // Verify timed out or failed on the network. Do not call this a failure yet.
      final recovered = await checkPendingRazorpayOrder(showErrors: false);
      if (recovered) return true;
      packageError.value =
          verified?['message']?.toString().trim().isNotEmpty == true
          ? verified!['message'].toString()
          : 'Payment is verifying. Tap Check Status in a moment.';
      return false;
    } catch (_) {
      packageError.value = 'Unable to start Razorpay checkout.';
      return false;
    } finally {
      isBuying.value = false;
    }
  }

  /// Syncs the saved order. Used after Checkout errors and on app resume.
  Future<bool> checkPendingRazorpayOrder({bool showErrors = true}) async {
    final orderId = pendingRazorpayOrderId.value.trim().isNotEmpty
        ? pendingRazorpayOrderId.value.trim()
        : await RazorpayPendingOrderStore.read();
    if (orderId.isEmpty) {
      if (showErrors) {
        packageError.value = 'No payment is waiting to be checked.';
      }
      return false;
    }
    pendingRazorpayOrderId.value = orderId;
    final settlement = await _razorpayRecovery.sync(orderId);
    if (settlement == null) {
      if (showErrors) {
        packageError.value = 'Unable to check this payment yet.';
      }
      return false;
    }
    if (settlement.isPaid) {
      await _finishPaidRazorpay(settlement);
      return true;
    }
    if (settlement.isFailed) {
      pendingRazorpayOrderId.value = '';
      if (showErrors) packageError.value = 'Payment failed.';
      return false;
    }
    if (showErrors) {
      packageError.value = 'Payment is still pending.';
    }
    return false;
  }

  Future<void> recoverPendingRazorpayOrder() async {
    final orderId = await RazorpayPendingOrderStore.read();
    pendingRazorpayOrderId.value = orderId;
    if (orderId.isEmpty || isBuying.value) return;
    final paid = await checkPendingRazorpayOrder(showErrors: false);
    if (paid) await loadWallet();
  }

  Future<void> _finishPaidRazorpay(RazorpaySettlement settlement) async {
    await RazorpayPendingOrderStore.clear();
    pendingRazorpayOrderId.value = '';
    final credited = settlement.totalOrderCoins > 0
        ? settlement.totalOrderCoins
        : settlement.coinsCredited;
    lastRazorpayCoins.value = credited.round();
    await loadWallet();
  }

  String _checkoutPlatform() {
    if (kIsWeb) return 'web';
    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
        return 'ios';
      case TargetPlatform.android:
        return 'android';
      default:
        return 'mobile';
    }
  }

  String _razorpayError(Map<String, dynamic>? response, String fallback) {
    final code = response?['code']?.toString().trim().toUpperCase() ?? '';
    switch (code) {
      case 'RAZORPAY_NOT_CONFIGURED':
        return 'Razorpay payments are unavailable right now.';
      case 'PACKAGE_NOT_FOUND':
        return 'This coin package is no longer available.';
      case 'AMOUNT_TOO_SMALL':
      case 'INVALID_PACKAGE_PRICE':
        return 'This coin package cannot be purchased.';
      case 'RAZORPAY_ORDER_FAILED':
        return 'Razorpay could not start this payment. Please try again.';
      case 'INVALID_SIGNATURE':
        return 'Payment could not be verified.';
    }
    final message = response?['message']?.toString().trim() ?? '';
    return message.isNotEmpty ? message : fallback;
  }

  /// Legacy non-gateway path (Google Pay / PayPal placeholders). Prefer
  /// [buyPackageWithRazorpay] for real purchases.
  Future<bool> buySelectedPackage(String method) async {
    // if (usesGooglePlay) {
    //   packageError.value = 'Please use Google Play to purchase coins.';
    //   return false;
    // }
    final normalized = method.trim().toLowerCase();
    if (normalized.contains('razor')) {
      return buyPackageWithRazorpay();
    }

    final package = selectedPackage;
    if (package == null) {
      packageError.value = 'No coin package selected.';
      return false;
    }
    isBuying.value = true;
    try {
      final response = await _economyRepo.rechargeCurrency(
        amount: package.amount,
        method: normalized,
        packageId: package.id,
        paidAmount: package.price,
        currency: package.currency,
        isShowLoader: true,
      );
      if (isEconomyApiSuccess(response)) {
        await loadWallet();
        return true;
      }
      packageError.value =
          response?['message']?.toString() ?? 'Payment failed.';
      return false;
    } finally {
      isBuying.value = false;
    }
  }

  String _formatAmount(dynamic value) {
    final number = value is num
        ? value.round()
        : int.tryParse(value?.toString() ?? '') ?? 0;
    return number.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
  }
}
