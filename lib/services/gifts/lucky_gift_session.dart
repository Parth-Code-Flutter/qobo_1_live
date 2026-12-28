import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:qobo_one_live/services/api_service.dart';
import 'package:qobo_one_live/services/gifts/lucky_gift_reward.dart';
import 'package:qobo_one_live/repo/economy/economy_api_utils.dart';
import 'package:qobo_one_live/utils/api_image_utils.dart';
import 'package:qobo_one_live/utils/ui_utils/gift_media_utils.dart';

String? _firstText(Map json, List<String> keys) {
  for (final key in keys) {
    final value = json[key]?.toString().trim() ?? '';
    if (value.isNotEmpty && value.toLowerCase() != 'null') return value;
  }
  return null;
}

bool _hasText(dynamic value) => (value?.toString().trim() ?? '').isNotEmpty;

const _iconKeys = [
  'thumbnail',
  'thumbnailUrl',
  'thumbnail_url',
  'iconUrl',
  'icon',
  'imageUrl',
  'image',
];

class LuckyGift {
  LuckyGift.fromJson(Map json)
    : id = (json['giftId'] ?? json['id'] ?? '').toString(),
      name = (json['name'] ?? 'Lucky Gift').toString(),
      price = parseWalletAmount(
        json['price'] ?? json['coinCost'] ?? json['coins'],
      ),
      threshold = parseWalletAmount(json['luckyThreshold']),
      rate = (json['luckyRewardRate'] ?? 0).toString(),
      icon =
          ApiImageUtils.normalize(
            _firstText(json, _iconKeys),
          ) ??
          '🎁',
      animation =
          ApiImageUtils.normalize(
            GiftMediaUtils.playableAnimation(
              (json['animationUrl'] ?? json['animation_url'] ?? json['svgaUrl'])
                  ?.toString(),
              // Only for the server's missing file; no clip stays no clip.
              _hasText(
                    json['animationUrl'] ??
                        json['animation_url'] ??
                        json['svgaUrl'],
                  )
                  ? ApiImageUtils.normalize(_firstText(json, _iconKeys))
                  : null,
            ),
          ) ??
          '',
      sound = ApiImageUtils.normalize(
        (json['soundUrl'] ?? json['sound_url'] ?? json['audioUrl'])?.toString(),
      );
  final String id, name, icon, rate, animation;
  final String? sound;
  final int price, threshold;
  int get estimatedBase => price * threshold;
  int get estimatedBonus =>
      (estimatedBase * (double.tryParse(rate) ?? 0) / 100).floor();
  int get estimatedReward => estimatedBase + estimatedBonus;
  int remaining(int combo) => threshold > 0 ? threshold - combo % threshold : 0;
  String guidance(int combo) => threshold > 0
      ? '${remaining(combo)} more sends • Est. $estimatedReward coins (+$rate%)'
      : 'Tap to send this gift';
}

class LuckyGiftRepo {
  LuckyGiftRepo({ApiService? api}) : api = api ?? ApiService();
  final ApiService api;
  Future<Map<String, dynamic>?> catalog() async {
    final r = await api.getRequest(
      endPoint: '/api/gifts/lucky',
      isShowLoader: false,
    );
    return r == null ? null : Map<String, dynamic>.from(jsonDecode(r.body));
  }

  Future<Map<String, dynamic>?> send(
    Map<String, dynamic> body,
    String token,
  ) async {
    final r = await api.postRequest(
      endPoint: '/api/gifts/lucky/send',
      requestModel: body,
      bearerToken: token,
      skipUnauthorizedHandling: true,
      isShowLoader: false,
    );
    // Ambiguous outcome: retry identical ID.
    if (r == null || r.statusCode >= 500) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(r.body));
    } catch (_) {
      // A page instead of an answer. A 4xx one took no money.
      if (r.statusCode < 400) return null;
      return {
        'success': false,
        'message': 'Lucky gifts are not available right now.',
      };
    }
  }
}

class _LuckyTap {
  _LuckyTap(this.gift, this.host, this.channel, this.combo, this.continued);
  final LuckyGift gift;
  final String host, channel;
  final int combo;
  final bool continued;
  Map<String, dynamic>? body;
}

/// Serializes paid taps. Failed/uncertain sends block later taps until retried.
/// A retry preserves clientGiftId and combo; the server owns reward/balance math.
class LuckyGiftSession extends ChangeNotifier {
  LuckyGiftSession({
    required this.repo,
    required this.token,
    required this.isOwner,
    required this.onSuccess,
    this.onProblem,
    DateTime Function()? clock,
  }) : clock = clock ?? DateTime.now;

  /// Taps this close together stay on the same combo. A longer gap starts over.
  static const continueTapWindow = Duration(seconds: 2);

  final LuckyGiftRepo repo;
  final String token;
  final bool Function() isOwner;
  final void Function(LuckyGift gift, Map data, String host) onSuccess;

  /// Why a send did not go through.
  final void Function(String message)? onProblem;
  final DateTime Function() clock;
  List<LuckyGift> gifts = [];
  bool loading = false, busy = false, _disposed = false;
  String message = '';
  int? balance;
  final Map<String, int> combos = {};
  final Map<String, int> _nextCombo = {};
  final Map<String, DateTime> _lastTapAt = {};
  String? _previewGift;
  int _previewCount = 0;
  bool previewing = false;

  /// True when this gift was tapped inside [continueTapWindow]. Does not record the tap.
  bool continuesFromLastTap(String giftId) {
    final last = _lastTapAt[giftId];
    if (last == null) return false;
    return clock().difference(last) <= continueTapWindow;
  }

  int displayedCombo(String id) =>
      previewing ? (_previewGift == id ? _previewCount : 0) : (combos[id] ?? 0);
  bool previewTap(LuckyGift gift) {
    previewing = true;
    final continued = _previewGift == gift.id && continuesFromLastTap(gift.id);
    _lastTapAt[gift.id] = clock();
    if (!continued) {
      _previewGift = gift.id;
      _previewCount = 0;
    }
    _previewCount++;
    message = 'Preview only • No coins charged. Select a recipient to send.';
    _notify();
    return gift.threshold > 0 && _previewCount % gift.threshold == 0;
  }

  void resetPreview() {
    previewing = false;
    _previewGift = null;
    _previewCount = 0;
  }

  final List<_LuckyTap> _queue = [];
  _LuckyTap? _pending;
  bool get needsRetry => _pending != null && !busy;
  int get queued => _queue.length;
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    loading = true;
    message = '';
    _notify();
    try {
      final r = await repo.catalog();
      if (!isEconomyApiSuccess(r) || r?['data'] is! List) {
        throw StateError('catalog unavailable');
      }
      gifts = (r!['data'] as List)
          .whereType<Map>()
          .where((j) => j['status'] == null || j['status'] == 'active')
          .map(LuckyGift.fromJson)
          .where((g) => g.id.isNotEmpty && g.price > 0)
          .toList();
      if (gifts.isEmpty) message = 'No Lucky gifts available yet.';
    } catch (_) {
      message = 'Unable to load Lucky gifts. Please retry.';
    } finally {
      loading = false;
      _notify();
    }
  }

  void tap(LuckyGift gift, {String host = '', String channel = ''}) {
    if (_disposed || !isOwner()) return;
    // Settle the uncertain send first. Later taps used to do nothing at all.
    if (needsRetry) {
      unawaited(retry());
      return;
    }
    if (_queue.length >= 20) {
      message = 'Please wait for your queued gifts.';
      _notify();
      return;
    }
    resetPreview();
    final continued = continuesFromLastTap(gift.id);
    final combo = continued ? (_nextCombo[gift.id] ?? 0) + 1 : 1;
    _lastTapAt[gift.id] = clock();
    _nextCombo[gift.id] = combo;
    _queue.add(_LuckyTap(gift, host, channel, combo, continued));
    unawaited(_drain());
  }

  Future<void> retry() => _drain();
  void updateBalance(int value) {
    balance = value;
    _notify();
  }

  void showMessage(String value) {
    message = value;
    _notify();
  }

  void cancelQueued() {
    _queue.clear();
  }

  void _rewindCombo(_LuckyTap tap) {
    if (_nextCombo[tap.gift.id] != tap.combo) return;
    _nextCombo[tap.gift.id] = tap.combo - 1;
  }

  static String newId() {
    final r = Random.secure();
    final bytes = List.generate(16, (_) => r.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final h = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  Future<Map<String, dynamic>?> _send(Map<String, dynamic> body) async {
    try {
      return await repo.send(body, token).timeout(const Duration(seconds: 30));
    } catch (_) {
      return null;
    }
  }

  bool _failedOnRoom(Map<String, dynamic>? r) {
    if (r == null) return true;
    if (isEconomyApiSuccess(r)) return false;
    final message = (r['message'] ?? '').toString().toLowerCase();
    return const [
      'channel',
      'room',
      'stream',
      'cannot read',
    ].any(message.contains);
  }

  Future<void> _drain() async {
    if (busy || _disposed || !isOwner()) return;
    busy = true;
    _notify();
    try {
      while (!_disposed &&
          isOwner() &&
          (_pending != null || _queue.isNotEmpty)) {
        final tap = _pending ?? _queue.removeAt(0);
        _pending = tap;
        tap.body ??= {
          'gift_id': tap.gift.id,
          'quantity': 1,
          'combo': tap.combo,
          'comboCount': tap.combo,
          'continueTap': tap.continued,
          'clientGiftId': newId(),
          if (tap.host.isNotEmpty) 'host_id': tap.host,
          if (tap.channel.isNotEmpty) 'channel_id': tap.channel,
        };
        var r = await _send(tap.body!);
        if (_disposed || !isOwner()) return;
        // The same send without the room, for a server that fails on it. The
        // same clientGiftId is never charged twice.
        if (tap.body!.containsKey('channel_id') && _failedOnRoom(r)) {
          tap.body!.remove('channel_id');
          r = await _send(tap.body!);
          if (_disposed || !isOwner()) return;
        }
        if (r == null) {
          message =
              'Confirmation pending. Retry this send before sending more.';
          _queue.clear();
          onProblem?.call(message);
          break;
        }
        if (!isEconomyApiSuccess(r) || r['data'] is! Map) {
          message = r['message']?.toString() ?? 'Lucky gift could not be sent.';
          _rewindCombo(tap);
          _queue.clear();
          _pending = null;
          onProblem?.call(message);
          break;
        }
        final data = Map<String, dynamic>.from(r['data']);
        final reward = data['luckyReward'] is Map
            ? data['luckyReward'] as Map
            : {};
        combos[tap.gift.id] = parseWalletAmount(
          data['combo'] ?? reward['currentCombo'] ?? tap.body!['combo'],
        );
        if ((_nextCombo[tap.gift.id] ?? 0) <= tap.combo) {
          _nextCombo[tap.gift.id] = combos[tap.gift.id]!;
        }
        final coins = readLuckyDiamondBalance(data);
        if (coins != null) balance = coins;
        final won = luckyRewardWasWon(data);
        message = data['idempotent'] == true
            ? 'Previous send confirmed. Refreshing balance…'
            : won
            ? 'You won ${data['luckyRewardCoins'] ?? reward['rewardCoins'] ?? 0} Coins (includes ${data['luckyRewardBonus'] ?? reward['rewardBonus'] ?? 0} bonus)!'
            : 'Combo ${combos[tap.gift.id]} • ${reward['comboRemaining'] ?? tap.gift.remaining(combos[tap.gift.id] ?? 0)} more for a Lucky win';
        _pending = null;
        onSuccess(tap.gift, data, tap.host);
        _notify();
      }
    } finally {
      busy = false;
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _queue.clear();
    super.dispose();
  }
}
