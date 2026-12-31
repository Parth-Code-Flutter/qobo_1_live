import 'package:flutter_test/flutter_test.dart';
import 'package:qobo_one_live/app/user_flow/transaction_history/controllers/transaction_history_controller.dart';
import 'package:qobo_one_live/repo/economy/economy_repo.dart';

class _Economy extends EconomyRepo {
  _Economy(this.rows);
  final List<Map<String, dynamic>> rows;

  @override
  Future<Map<String, dynamic>?> getTransactionHistory({
    bool isShowLoader = true,
  }) async => {'statusCode': 1, 'data': rows};
}

void main() {
  Future<Map<String, dynamic>> row(Map<String, dynamic> raw) async {
    final c = TransactionHistoryController(economyRepo: _Economy([raw]));
    await c.fetchTransactionHistory();
    return c.coinTransactions.single;
  }

  test('the caller sees what the call cost', () async {
    for (final amount in [1800, -1800]) {
      final tx = await row({
        'type': 'CALL',
        'title': 'Call Charge (-1,800)',
        'amount': amount,
        'formattedAmount': '-1800',
      });
      expect(tx['title'], 'Call Charge');
      expect(tx['amount'], '1,800');
      expect(tx['isAddition'], isFalse);
    }
  });

  test('the host sees what the call earned', () async {
    // The type alone reads as money spent.
    final tx = await row({
      'type': 'CALL',
      'title': 'Call Earned (+1,000)',
      'amount': 1000,
      'formattedAmount': '+1000',
    });
    expect(tx['title'], 'Call Earned');
    expect(tx['amount'], '1,000');
    expect(tx['isAddition'], isTrue);
    final titleOnly = await row({
      'type': 'CALLING_CHARGE',
      'title': 'Call Earned (+1,000)',
      'amount': 1800,
    });
    expect(titleOnly['amount'], '1,000');
    expect(titleOnly['isAddition'], isTrue);
  });

  test('the call page lists only calls, newest first', () async {
    final c = TransactionHistoryController(
      economyRepo: _Economy([
        {
          'type': 'GIFT_SEND',
          'amount': 300,
          'createdAt': '2026-12-29T09:00:00Z',
        },
        {
          'type': 'CALL',
          'title': 'Old',
          'amount': 120,
          'createdAt': '2026-12-01T09:00:00Z',
        },
        {
          'type': 'CALL',
          'title': 'New',
          'amount': 1800,
          'createdAt': '2026-12-29T10:00:00Z',
        },
      ]),
    )..scope.value = WalletHistoryScope.calls;
    await c.fetchTransactionHistory();
    expect(c.coinTransactions.map((t) => t['title']), ['New', 'Old']);
  });

  test('other rows are read as before', () async {
    final gift = await row({
      'type': 'GIFT_SEND',
      'title': 'Rose (+5)',
      'amount': 300,
      'formattedAmount': '+300',
    });
    expect(gift['title'], 'Rose (+5)');
    expect(gift['isAddition'], isFalse);
    final old = await row({'type': 'CALL', 'amount': 120});
    expect(old['isAddition'], isFalse);
    expect(old['amount'], '120');
  });
}
