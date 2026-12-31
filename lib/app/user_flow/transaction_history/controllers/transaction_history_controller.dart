import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:qobo_one_live/repo/economy/economy_api_utils.dart';
import 'package:qobo_one_live/repo/economy/economy_repo.dart';

/// Which wallet screen opened history. Full ledger stays available with no scope.
enum WalletHistoryScope { all, topUp, withdraw, calls }

class TransactionHistoryController extends GetxController {
  TransactionHistoryController({EconomyRepo? economyRepo})
    : _economyRepo = economyRepo ?? EconomyRepo();

  final EconomyRepo _economyRepo;

  final isLoading = false.obs;
  final loadError = ''.obs;
  final scope = WalletHistoryScope.all.obs;

  // Selected tab index: 0 = Coins, 1 = Diamonds
  final selectedTab = 0.obs;

  // List filter: 0 = All, 1 = Received, 2 = Spent
  final filter = 0.obs;

  final coinTransactions = <Map<String, dynamic>>[].obs;
  final diamondTransactions = <Map<String, dynamic>>[].obs;

  bool get showsFullLedger => scope.value == WalletHistoryScope.all;

  String get screenTitle {
    switch (scope.value) {
      case WalletHistoryScope.topUp:
        return 'Top Up History';
      case WalletHistoryScope.withdraw:
        return 'Withdraw History';
      case WalletHistoryScope.calls:
        return 'Call Coins';
      case WalletHistoryScope.all:
        return 'Transaction History';
    }
  }

  String get emptyMessage {
    switch (scope.value) {
      case WalletHistoryScope.topUp:
        return 'Your top ups will appear here.';
      case WalletHistoryScope.withdraw:
        return 'Your withdrawal requests will appear here.';
      case WalletHistoryScope.calls:
        return 'Coins you spend or earn on calls will appear here.';
      case WalletHistoryScope.all:
        return 'Your coin and diamond activity will appear here.';
    }
  }

  @override
  void onInit() {
    super.onInit();
    scope.value = _scopeFromArguments(Get.arguments);
    refreshHistory();
  }

  Future<void> refreshHistory() {
    if (scope.value == WalletHistoryScope.withdraw) {
      return fetchWithdrawHistory();
    }
    return fetchTransactionHistory();
  }

  Future<void> fetchWithdrawHistory() async {
    isLoading.value = true;
    loadError.value = '';
    try {
      final response = await _economyRepo.getWithdrawHistory(
        isShowLoader: false,
      );
      final data = response?['data'];
      if (!isEconomyApiSuccess(response) || data is! List) {
        coinTransactions.clear();
        diamondTransactions.clear();
        loadError.value = isEconomyApiSuccess(response)
            ? ''
            : response?['message']?.toString() ??
                  'Unable to load withdrawal history.';
        return;
      }
      final rows = data
          .whereType<Map>()
          .map((raw) => _mapWithdrawRequest(Map<String, dynamic>.from(raw)))
          .where((row) => (row['id']?.toString() ?? '').isNotEmpty)
          .toList();
      coinTransactions.assignAll(rows);
      diamondTransactions.clear();
    } catch (_) {
      coinTransactions.clear();
      diamondTransactions.clear();
      loadError.value = 'Network error. Please try again.';
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchTransactionHistory() async {
    isLoading.value = true;
    loadError.value = '';
    try {
      final response = await _economyRepo.getTransactionHistory(
        isShowLoader: false,
      );
      if (!isEconomyApiSuccess(response)) {
        coinTransactions.clear();
        diamondTransactions.clear();
        loadError.value =
            response?['message']?.toString() ?? 'Unable to load history.';
        return;
      }

      final parsed = _parseHistoryResponse(response?['data']);
      if (scope.value == WalletHistoryScope.topUp) {
        coinTransactions.assignAll(
          parsed.coins.where((tx) => _isTopUp(tx['type']?.toString() ?? '')),
        );
        diamondTransactions.clear();
        selectedTab.value = 0;
      } else if (scope.value == WalletHistoryScope.calls) {
        final epoch = DateTime.fromMillisecondsSinceEpoch(0);
        DateTime when(Map<String, dynamic> tx) =>
            tx['dateTime'] as DateTime? ?? epoch;
        // Either list may hold them: a call is paid in one, earned in the other.
        coinTransactions.assignAll(
          [...parsed.coins, ...parsed.diamonds]
              .where((tx) => tx['isCall'] == true)
              .toList()
            ..sort((a, b) => when(b).compareTo(when(a))),
        );
        diamondTransactions.clear();
        selectedTab.value = 0;
      } else {
        coinTransactions.assignAll(parsed.coins);
        diamondTransactions.assignAll(parsed.diamonds);
      }
    } catch (_) {
      coinTransactions.clear();
      diamondTransactions.clear();
      loadError.value = 'Network error. Please try again.';
    } finally {
      isLoading.value = false;
    }
  }

  ({List<Map<String, dynamic>> coins, List<Map<String, dynamic>> diamonds})
  _parseHistoryResponse(dynamic data) {
    final coins = <Map<String, dynamic>>[];
    final diamonds = <Map<String, dynamic>>[];

    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      _appendLedger(coins, map['coins'] ?? map['coinTransactions']);
      _appendLedger(diamonds, map['diamonds'] ?? map['diamondTransactions']);
      if (coins.isEmpty && diamonds.isEmpty) {
        _appendLedger(coins, map['transactions']);
      }
    } else if (data is List) {
      _appendLedger(coins, data);
    }

    if (coins.isEmpty && diamonds.isEmpty && data is List) {
      for (final raw in data.whereType<Map>()) {
        final tx = _mapTransaction(Map<String, dynamic>.from(raw));
        if (_isDiamondLedger(raw)) {
          diamonds.add(tx);
        } else {
          coins.add(tx);
        }
      }
    }

    return (coins: coins, diamonds: diamonds);
  }

  void _appendLedger(List<Map<String, dynamic>> target, dynamic raw) {
    if (raw is! List) return;
    for (final item in raw.whereType<Map>()) {
      target.add(_mapTransaction(Map<String, dynamic>.from(item)));
    }
  }

  WalletHistoryScope _scopeFromArguments(dynamic arguments) {
    final raw = arguments is Map ? arguments['scope']?.toString() : arguments;
    switch (raw?.toString()) {
      case 'topup':
        return WalletHistoryScope.topUp;
      case 'withdraw':
        return WalletHistoryScope.withdraw;
      case 'calls':
        return WalletHistoryScope.calls;
      default:
        return WalletHistoryScope.all;
    }
  }

  bool _isTopUp(String type) {
    final normalized = type.toUpperCase();
    return normalized.contains('RECHARGE') ||
        normalized.contains('TOP_UP') ||
        normalized.contains('TOPUP') ||
        normalized.contains('COIN_PURCHASE') ||
        normalized.contains('IN_APP');
  }

  Map<String, dynamic> _mapWithdrawRequest(Map<String, dynamic> raw) {
    final amountRaw = raw['amount'];
    final amount = amountRaw is num
        ? amountRaw
        : num.tryParse(amountRaw?.toString() ?? '') ?? 0;
    final status = (raw['status']?.toString() ?? 'PENDING').toUpperCase();
    final atRaw = raw['requestedAt'] ?? raw['requested_at'];
    final when = DateTime.tryParse('${atRaw ?? ''}')?.toLocal();
    final id =
        raw['transactionId']?.toString() ??
        raw['transaction_id']?.toString() ??
        '';
    return {
      'id': id,
      'title': 'Withdrawal',
      'subtitle': _withdrawStatusLabel(status),
      'amount': formatLedgerAmount(amount),
      'amountValue': amount.abs(),
      'amountUsd': '',
      'isAddition': false,
      'isMoney': true,
      'date': when == null ? '' : DateFormat('MMM d, yyyy • h:mm a').format(when),
      'dateTime': when,
      'type': 'WITHDRAW',
      'status': _withdrawStatusLabel(status),
      'unit': 'USD',
      'method': _firstText(raw, const [
        'method',
        'paymentMethod',
        'payment_method',
        'payoutMethod',
      ]),
      'party': '',
      'note': '',
      'balance': '',
      'coinsLabel': '',
    };
  }

  String _withdrawStatusLabel(String status) {
    switch (status) {
      case 'PENDING':
        return 'Pending';
      case 'APPROVED':
      case 'SUCCESS':
      case 'COMPLETED':
      case 'PAID':
        return 'Paid';
      case 'REJECTED':
      case 'FAILED':
      case 'CANCELLED':
        return 'Rejected';
      default:
        if (status.isEmpty) return 'Pending';
        return status[0] + status.substring(1).toLowerCase();
    }
  }

  bool _isDiamondLedger(Map<dynamic, dynamic> raw) {
    final currency =
        raw['currency']?.toString().toLowerCase() ??
        raw['walletType']?.toString().toLowerCase() ??
        raw['asset']?.toString().toLowerCase() ??
        '';
    if (currency.contains('diamond')) return true;
    final type = raw['type']?.toString().toLowerCase() ?? '';
    return type.contains('diamond');
  }

  static final _callType = RegExp(r'(^|_)CALL(ING|S)?(_|$)');
  static final _titleAmount = RegExp(r'\s*\(([+\-−][\d,]+(?:\.\d+)?)\)\s*$');

  static bool _isCall(Map<String, dynamic> raw, String type) =>
      _callType.hasMatch(type.toUpperCase().replaceAll(' ', '_')) ||
      RegExp(
        r'^call (charge|earned)',
        caseSensitive: false,
      ).hasMatch(raw['title']?.toString() ?? '');

  /// A call is money out for the caller and money in for the host, under the
  /// same type. The server says which in `formattedAmount`: "-1800", "+1000".
  static num? _signedCallAmount(Map<String, dynamic> raw, String type) {
    if (!_isCall(raw, type)) return null;
    final title = raw['title']?.toString() ?? '';
    for (final text in [
      (raw['formattedAmount'] ?? raw['formatted_amount'])?.toString().trim(),
      _titleAmount.firstMatch(title)?.group(1),
    ]) {
      if (text == null || !RegExp(r'^[+\-−]').hasMatch(text)) continue;
      final value = num.tryParse(text.substring(1).replaceAll(',', '').trim());
      if (value != null) return text.startsWith('+') ? value : -value;
    }
    return null;
  }

  Map<String, dynamic> _mapTransaction(Map<String, dynamic> raw) {
    final type =
        raw['type']?.toString() ??
        raw['category']?.toString() ??
        raw['transactionType']?.toString() ??
        'Transaction';
    final callAmount = _signedCallAmount(raw, type);
    final amountValue = callAmount ?? _readAmount(raw);
    final isAddition = callAmount != null
        ? callAmount > 0
        : _isCredit(raw, type, amountValue);

    final absAmount = formatLedgerAmount(amountValue.abs());
    final metadata = raw['metadata'];
    final metadataMap = metadata is Map
        ? Map<String, dynamic>.from(metadata)
        : null;
    final isRecruitmentBonus = _isRecruitmentBonus(type);
    final isTaskBonus = type.toUpperCase() == 'TASK_BONUS';
    final usdLabel = isRecruitmentBonus
        ? formatUsd(coinsToUsd(amountValue.abs()))
        : '';
    final title = _displayTitle(
      (isTaskBonus ? _metadataText(metadataMap, 'taskTitle') : null) ??
          // The amount is on the row already.
          (callAmount == null
              ? raw['title']?.toString()
              : raw['title']?.toString().replaceFirst(_titleAmount, '')) ??
          _taskBonusTitle(type) ??
          _recruitmentBonusTitle(type) ??
          raw['description']?.toString() ??
          raw['message']?.toString() ??
          _readableType(type),
    );
    final note = _firstText(raw, const ['note', 'message', 'description']);
    final unit = _unitFor(raw, type);
    final extraCoins = _readOptionalAmount(raw, const [
      'coins',
      'coinsAdded',
      'coinAmount',
      'totalCoins',
    ]);
    final balance = _readOptionalAmount(raw, const [
      'newBalance',
      'balanceAfter',
      'balance_after',
      'balance',
      'coinsAfter',
    ]);

    return {
      'id':
          raw['id']?.toString() ??
          raw['transactionId']?.toString() ??
          raw['transaction_id']?.toString() ??
          '',
      'title': title,
      'subtitle':
          raw['subtitle']?.toString() ??
          raw['note']?.toString() ??
          _taskBonusSubtitle(type, metadataMap) ??
          _recruitmentBonusSubtitle(type) ??
          raw['receiverName']?.toString() ??
          raw['hostName']?.toString() ??
          '',
      'amount': absAmount,
      'amountValue': amountValue.abs(),
      'amountUsd': usdLabel,
      'isAddition': isAddition,
      'isCall': _isCall(raw, type),
      'date': _formatDate(
        raw['createdAt'] ??
            raw['created_at'] ??
            raw['date'] ??
            raw['timestamp'],
      ),
      'dateTime': DateTime.tryParse(
        '${raw['createdAt'] ?? raw['created_at'] ?? raw['date'] ?? raw['timestamp'] ?? ''}',
      )?.toLocal(),
      'type': type,
      'status': _optionalStatus(raw['status']?.toString()),
      'unit': unit,
      'method': _optionalTitle(
        _firstText(raw, const [
          'method',
          'paymentMethod',
          'payment_method',
          'payoutMethod',
        ]),
      ),
      'party': _firstText(raw, const [
        'receiverName',
        'senderName',
        'hostName',
        'counterpartyName',
        'userName',
        'fromName',
        'toName',
      ]),
      'note': note.toLowerCase() == title.toLowerCase() ? '' : note,
      'balance': balance == null ? '' : formatLedgerAmount(balance),
      'coinsLabel': extraCoins == null || unit == 'Coins'
          ? ''
          : formatLedgerAmount(extraCoins.abs()),
    };
  }

  String _firstText(Map<String, dynamic> raw, List<String> keys) {
    for (final key in keys) {
      final value = raw[key]?.toString().trim() ?? '';
      if (value.isEmpty || value.toLowerCase() == 'null') continue;
      return value;
    }
    return '';
  }

  String _unitFor(Map<String, dynamic> raw, String type) {
    final currency =
        '${raw['currency'] ?? raw['walletType'] ?? raw['asset'] ?? ''}'
            .toLowerCase();
    if (currency.contains('diamond') || type.toLowerCase().contains('diamond')) {
      return 'Diamonds';
    }
    if (currency.contains('inr') || currency == 'rs') return 'INR';
    if (currency.contains('usd')) return 'USD';
    return 'Coins';
  }

  String _optionalStatus(String? raw) {
    final status = raw?.trim() ?? '';
    if (status.isEmpty || status.toLowerCase() == 'null') return '';
    final upper = status.toUpperCase();
    if (upper == 'SUCCESS' || upper == 'COMPLETED') return 'Success';
    return _withdrawStatusLabel(upper);
  }

  String _optionalTitle(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final shown = _displayTitle(trimmed);
    if (shown == shown.toLowerCase()) return _displayTitle(trimmed.toUpperCase());
    return shown;
  }

  /// Turns `USER P2P COIN PURCHASE` into a readable title.
  String _displayTitle(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'Transaction';
    final letters = trimmed.replaceAll(RegExp(r'[^A-Za-z]'), '');
    final isShouty = letters.isNotEmpty && letters == letters.toUpperCase();
    if (!isShouty && !trimmed.contains('_')) return trimmed;
    return _ledgerLabel(trimmed.replaceAll(' ', '_'))
        .replaceAll('P2p', 'P2P')
        .replaceAll('Upi', 'UPI')
        .replaceAll('Id', 'ID')
        .replaceAll('Vip', 'VIP')
        .replaceAll('Svip', 'SVIP');
  }

  num? _readOptionalAmount(Map<String, dynamic> raw, List<String> keys) {
    for (final key in keys) {
      final value = raw[key];
      if (value == null) continue;
      if (value is num) return value;
      final parsed = num.tryParse(value.toString().replaceAll(',', ''));
      if (parsed != null) return parsed;
    }
    return null;
  }

  /// The ledger API sends positive amounts for spends too, so the type decides
  /// when no explicit direction / negative amount is present.
  bool _isCredit(Map<String, dynamic> raw, String type, num amount) {
    if (raw['isAddition'] is bool) return raw['isAddition'] as bool;
    final direction =
        '${raw['direction'] ?? raw['transactionType'] ?? raw['flow'] ?? ''}'
            .toLowerCase();
    if (direction == 'credit' || direction == 'in') return true;
    if (direction == 'debit' || direction == 'out') return false;
    if (amount < 0) return false;

    final t = type.toUpperCase();
    const creditHints = [
      'EARNING',
      'RECEIVED',
      'RECEIVE',
      'BONUS',
      'RECHARGE',
      'TOPUP',
      'TOP_UP',
      'REFUND',
      'REWARD',
      'INCOME',
      'CREDIT',
      'COIN_SELLER',
    ];
    if (creditHints.any(t.contains)) return true;
    const debitHints = [
      'PURCHASE',
      'BUY',
      'GIFT',
      'SEND',
      'SENT',
      'WITHDRAW',
      'CHARGE',
      'SPEND',
      'DEDUCT',
      'FEE',
      'DEBIT',
      'CALL',
      'EXCHANGE',
    ];
    if (debitHints.any(t.contains)) return false;
    return amount > 0;
  }

  /// `FAMILY_GIFT_EARNING` → `Family Gift Earning`.
  String _readableType(String type) {
    if (!type.contains('_') && type != type.toUpperCase()) return type;
    return _ledgerLabel(
      type,
    ).replaceAll('Vip', 'VIP').replaceAll('Svip', 'SVIP');
  }

  bool _isRecruitmentBonus(String type) {
    final normalized = type.toUpperCase();
    return normalized == 'SUPER_ADMIN_AGENCY_BONUS' ||
        normalized == 'AGENCY_HOST_BONUS';
  }

  String? _recruitmentBonusTitle(String type) {
    switch (type.toUpperCase()) {
      case 'SUPER_ADMIN_AGENCY_BONUS':
        return 'Agency recruitment bonus';
      case 'AGENCY_HOST_BONUS':
        return 'Host recruitment bonus';
    }
    return null;
  }

  String? _recruitmentBonusSubtitle(String type) {
    switch (type.toUpperCase()) {
      case 'SUPER_ADMIN_AGENCY_BONUS':
        return 'Reward for approved agency';
      case 'AGENCY_HOST_BONUS':
        return 'Reward for approved host';
    }
    return null;
  }

  String? _taskBonusTitle(String type) {
    if (type.toUpperCase() == 'TASK_BONUS') {
      return 'Task Bonus Reward';
    }
    return null;
  }

  String? _metadataText(Map<String, dynamic>? metadata, String key) {
    final value = metadata?[key]?.toString();
    if (value == null || value.isEmpty) return null;
    return value;
  }

  String? _taskBonusSubtitle(String type, Map<String, dynamic>? metadata) {
    if (type.toUpperCase() != 'TASK_BONUS') return null;
    final frequency = metadata?['frequency']?.toString();
    final category = metadata?['targetCategory']?.toString();
    final parts = [
      if (frequency != null && frequency.isNotEmpty) _ledgerLabel(frequency),
      if (category != null && category.isNotEmpty) _ledgerLabel(category),
    ];
    if (parts.isEmpty) return 'Bonus earned from completed task';
    return '${parts.join(' • ')} target bonus';
  }

  String _ledgerLabel(String value) {
    return value
        .replaceAll('_', ' ')
        .toLowerCase()
        .split(' ')
        .where((part) => part.isNotEmpty)
        .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
        .join(' ');
  }

  num _readAmount(Map<String, dynamic> raw) {
    final value =
        raw['amount'] ??
        raw['coins'] ??
        raw['diamonds'] ??
        raw['value'] ??
        raw['totalCoinsDeducted'] ??
        raw['hostEarnedDiamonds'];
    if (value is num) return value;
    return num.tryParse(value?.toString().replaceAll(',', '') ?? '') ?? 0;
  }

  String _formatDate(dynamic raw) {
    if (raw == null) return '';
    DateTime? parsed;
    if (raw is DateTime) {
      parsed = raw;
    } else {
      parsed = DateTime.tryParse(raw.toString());
    }
    if (parsed == null) return raw.toString();
    final local = parsed.toLocal();
    return DateFormat('MMM d, yyyy • h:mm a').format(local);
  }
}
