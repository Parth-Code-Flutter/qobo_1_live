import 'package:get/get.dart';
import '../controllers/transaction_history_controller.dart';

class TransactionHistoryBinding extends Bindings {
  @override
  void dependencies() {
    // A new visit must read the Top Up or Withdraw scope, not a leftover list.
    if (Get.isRegistered<TransactionHistoryController>()) {
      Get.delete<TransactionHistoryController>(force: true);
    }
    Get.put(TransactionHistoryController());
  }
}
