import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qobo_one_live/app/user_flow/wallet/controllers/wallet_controller.dart';
import 'package:qobo_one_live/repo/billing/razorpay_billing_repo.dart';

class _Billing extends RazorpayBillingRepo {
  _Billing(this.packs);

  /// Coins and rupees.
  final List<(int, int)> packs;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;

  @override
  Future<Map<String, dynamic>?> getConfig({bool isShowLoader = false}) async =>
      {
        'statusCode': 1,
        'data': {'configured': true, 'isConfigured': true, 'keyId': 'key'},
      };

  @override
  Future<Map<String, dynamic>?> getPackages({
    String currency = 'INR',
    bool isShowLoader = false,
  }) async => {
    'statusCode': 1,
    'data': [
      for (final (coins, rupees) in packs)
        {
          'id': '$coins-$rupees',
          'coins': coins,
          'amount': rupees,
          'amountInPaise': rupees * 100,
          'currency': 'INR',
        },
    ],
  };
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized()
        .defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('razorpay_flutter'),
          (_) async => null,
        );
  });

  Future<WalletController> load(List<(int, int)> packs) async {
    final c = WalletController(razorpayBillingRepo: _Billing(packs));
    await c.loadCoinPackages();
    return c;
  }

  test('packs with fewer coins than rupees are not sold', () async {
    final c = await load([
      (1, 300),
      (8000, 100),
      (1, 400),
      (4000, 50),
      (1, 500),
    ]);
    expect(c.packages.map((p) => p.id), ['8000-100', '4000-50']);
    expect(c.selectedPackage?.id, '8000-100');
  });

  test('only broken packs leaves an empty list with a message', () async {
    final c = await load([(1, 300)]);
    expect(c.packages, isEmpty);
    expect(c.packageError.value, 'No coin packages found.');
  });
}
