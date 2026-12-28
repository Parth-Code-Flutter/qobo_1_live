import 'package:qobo_one_live/app/user_flow/pk_battle/models/v1/pk_v1_models.dart';

/// Where a PK gift reached this phone from.
enum PkGiftSource { ownSend, giftEvent, scoreUpdate, roomChat }

/// Shows each PK gift once.
///
/// The same gift can arrive several times: from our own send, the sender's line
/// in the room chat, the `PK_GIFT_RECEIVED` event and `lastGift` on a score
/// update. The old check
/// blocked the same gift from the same person for 20 seconds, so sending a
/// Rose twice showed only the first.
class PkGiftDeduper {
  PkGiftDeduper({DateTime Function()? now}) : _now = now ?? DateTime.now;

  static const _ownEchoWindow = Duration(seconds: 15);
  static const _otherSourceWindow = Duration(seconds: 4);

  final DateTime Function() _now;
  final Set<String> _eventIds = {};

  /// Own sends still waiting for their copy back, per source.
  final Map<String, List<DateTime>> _ownEchoes = {};
  final Map<String, ({PkGiftSource source, DateTime at, String id})> _last = {};
  bool _hasGiftEvents = false;

  void reset() {
    _eventIds.clear();
    _ownEchoes.clear();
    _last.clear();
    _hasGiftEvents = false;
  }

  bool accept(
    PkGiftEvent event, {
    required PkGiftSource source,
    required String selfUserId,
  }) {
    final now = _now();
    final key =
        '${event.giftId}|${event.senderId}|${event.quantity}|'
        '${event.targetSide.name}';

    if (source == PkGiftSource.ownSend) {
      for (final echo in [PkGiftSource.giftEvent, PkGiftSource.scoreUpdate]) {
        _ownEchoes.putIfAbsent('${echo.name}|$key', () => []).add(now);
      }
      // The reply names the same id as both events.
      if (event.eventId.isNotEmpty) _eventIds.add(event.eventId);
      return true;
    }

    if (source == PkGiftSource.giftEvent) _hasGiftEvents = true;

    if (event.senderId.isNotEmpty && event.senderId == selfUserId) {
      final echoes = _ownEchoes['${source.name}|$key'];
      echoes?.removeWhere((at) => now.difference(at) > _ownEchoWindow);
      if (echoes != null && echoes.isNotEmpty) {
        echoes.removeAt(0);
        if (event.eventId.isNotEmpty) _eventIds.add(event.eventId);
        return false;
      }
    }

    if (_eventIds.contains(event.eventId)) return false;

    // Score updates repeat the last gift; the gift event is the better source.
    // Its id is not marked as seen: the gift event has the same one and may
    // still be on its way.
    if (source == PkGiftSource.scoreUpdate && _hasGiftEvents) return false;
    if (event.eventId.isNotEmpty) _eventIds.add(event.eventId);

    // Not every source sends the quantity, so it is left out here.
    final seenKey =
        '${event.giftId}|${event.senderId.replaceAll('-', '')}|'
        '${event.targetSide.name}';
    final last = _last[seenKey];
    // The server numbers its gifts: another number is another gift.
    final isOther =
        last != null &&
        last.source != PkGiftSource.roomChat &&
        source != PkGiftSource.roomChat &&
        last.id.isNotEmpty &&
        event.eventId.isNotEmpty;
    if (last != null && !isOther) {
      final age = now.difference(last.at);
      if (last.source != source && age < _otherSourceWindow) return false;
      if (source == PkGiftSource.scoreUpdate && age < _otherSourceWindow) {
        return false;
      }
    }
    _last[seenKey] = (source: source, at: now, id: event.eventId);
    return true;
  }
}

/// Whether the PK gift endpoint refused because it does not know this battle,
/// this gift, or does not take gifts from a viewer, so the gift should go
/// through the normal room gift API instead.
///
/// A missing reply returns false: that gift may have been taken, and sending it
/// again would charge the viewer twice.
bool pkGiftNeedsRoomSend(Map<String, dynamic>? body) {
  if (body == null || body['success'] == true || body['statusCode'] == 1) {
    return false;
  }
  final message = (body['message'] ?? '').toString().toLowerCase();
  // Not enough money, or the battle is over: never charge for a room gift then.
  for (final stop in const [
    'insufficient',
    'not enough',
    'balance',
    'ended',
    'finished',
    'completed',
    'not active',
    'token',
  ]) {
    if (message.contains(stop)) return false;
  }
  // The guide: these two are sent before anything is charged.
  if (body['httpStatus'] == 400 || body['httpStatus'] == 404) return true;
  if (message.contains('cannot post') ||
      message.contains('participant') ||
      message.contains('forbidden') ||
      message.contains('not allowed') ||
      message.contains('not authorized') ||
      message.contains('permission') ||
      message.contains('gift not found') ||
      message.contains('invalid gift')) {
    return true;
  }
  final aboutBattle =
      message.contains('pk') ||
      message.contains('battle') ||
      message.contains('session') ||
      message.contains('route');
  return aboutBattle &&
      (message.contains('not found') || message.contains('does not exist'));
}
