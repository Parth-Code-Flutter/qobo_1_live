import 'package:qobo_one_live/app/user_flow/wallet/models/razorpay_billing_models.dart';
import 'package:qobo_one_live/repo/billing/razorpay_billing_repo.dart';
import 'package:qobo_one_live/repo/economy/economy_api_utils.dart';
import 'package:qobo_one_live/services/payment/razorpay_pending_order_store.dart';

/// Syncs a saved Razorpay order after the app was closed mid-payment.
class RazorpayPaymentRecovery {
  RazorpayPaymentRecovery({RazorpayBillingRepo? repo})
    : _repo = repo ?? RazorpayBillingRepo();

  final RazorpayBillingRepo _repo;

  /// Returns the settlement when a pending order exists, otherwise null.
  Future<RazorpaySettlement?> syncPendingIfAny() async {
    final orderId = await RazorpayPendingOrderStore.read();
    if (orderId.isEmpty) return null;
    return sync(orderId);
  }

  Future<RazorpaySettlement?> sync(String orderId) async {
    final response = await _repo.syncOrder(orderId);
    final data = response?['data'];
    if (!isEconomyApiSuccess(response) || data is! Map) return null;
    final settlement = RazorpaySettlement.fromData(
      Map<String, dynamic>.from(data),
    );
    if (settlement.isPaid || settlement.isFailed) {
      await RazorpayPendingOrderStore.clear();
    }
    return settlement;
  }
}
