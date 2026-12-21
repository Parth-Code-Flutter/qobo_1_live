import 'package:flutter_test/flutter_test.dart';
import 'package:qobo_one_live/app/user_flow/wallet/models/razorpay_billing_models.dart';

void main() {
  test('package parser keeps coins separate from the rupee amount', () {
    final pack = RazorpayCoinPackage.fromJson({
      'id': '2e0a4d1d-a267-4d33-9a00-bf93db79d5ad',
      'name': 'Starter Pack',
      'coins': 1,
      'amount': 1,
      'amountInPaise': 100,
      'currency': 'INR',
    });
    expect(pack.coins, 1);
    expect(pack.amount, 1);
    expect(pack.amountInPaise, 100);
  });

  test('verify success treats an already credited payment as paid', () {
    final settlement = RazorpaySettlement.fromData({
      'alreadyProcessed': true,
      'status': 'PAID',
      'coinsCredited': 0,
      'totalOrderCoins': 1,
      'newBalance': 99751,
    });
    expect(settlement.isPaid, isTrue);
    expect(settlement.alreadyProcessed, isTrue);
    expect(settlement.totalOrderCoins, 1);
    expect(settlement.newBalance, 99751);
  });

  test('sync reads status from the nested order when the top level has none', () {
    final settlement = RazorpaySettlement.fromData({
      'synced': true,
      'alreadyFinalized': true,
      'order': {'status': 'PAID', 'coinsToCredit': 1000},
      'newBalance': 1500,
    });
    expect(settlement.isPaid, isTrue);
    expect(settlement.totalOrderCoins, 1000);
    expect(settlement.newBalance, 1500);
  });

  test('sync keeps a created order pending', () {
    final settlement = RazorpaySettlement.fromData({
      'synced': true,
      'alreadyFinalized': false,
      'order': {'status': 'CREATED'},
      'paymentsFound': 0,
    });
    expect(settlement.isPaid, isFalse);
    expect(settlement.isPending, isTrue);
  });
}
