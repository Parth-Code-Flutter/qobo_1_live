import 'package:qobo_one_live/constants/local_storage_constants.dart';
import 'package:qobo_one_live/utils/local_storage/controllers/local_storage_controller.dart';

/// Remembers the Razorpay order opened in Checkout so a killed app can sync it.
class RazorpayPendingOrderStore {
  RazorpayPendingOrderStore._();

  static Future<void> save(String razorpayOrderId) async {
    final id = razorpayOrderId.trim();
    if (id.isEmpty) return;
    await LocalStorage.shared.writeStringStorage(
      kStoragePendingRazorpayOrderId,
      id,
    );
  }

  static Future<String> read() async {
    return (await LocalStorage.shared.getStringFromStorage(
      kStoragePendingRazorpayOrderId,
    )).trim();
  }

  static Future<void> clear() async {
    await LocalStorage.shared.writeStringStorage(
      kStoragePendingRazorpayOrderId,
      '',
    );
  }
}
