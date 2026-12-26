import 'dart:async';
import 'dart:math';

/// One chat line from the other host's room. [gift] is set when it is a gift.
typedef PkPeerChatLine = ({String name, String text, PkPeerGift? gift});

/// A gift sent in the other room. Its host is named by id: which one is "Team
/// A" can differ between the two rooms.
typedef PkPeerGift = ({
  String hostId,
  String hostRoomId,
  String giftId,
  String animationUrl,
  String soundUrl,
  int quantity,
  int points,
  String senderId,
  String senderAvatar,
});

/// Carries room chat and gifts between the two rooms of a PK battle.
///
/// Zego chat stays inside one room and each host has their own, so the other
/// team never saw a message. Everyone in both rooms plays both hosts' streams,
/// so each host attaches their room's lines to their own stream.
class PkChatRelay {
  PkChatRelay(this._send);

  /// Attaches one packet to the stream this phone publishes.
  final Future<void> Function(Map<String, dynamic> packet) _send;

  static const _chat = 'pk_chat';

  /// Its own kind: app versions without it skip the packet.
  static const _gift = 'pk_gift';

  /// A packet can be lost with its video frame, so each one goes out 3 times.
  static const _copies = 3;

  /// A gift must arrive, so it survives a longer hiccup.
  static const _giftCopies = 6;
  static const _gap = Duration(milliseconds: 120);

  /// Zego takes 4096 bytes. A letter can need 4, plus the packet itself.
  static const _maxChars = 800;
  static const _maxWaiting = 60;
  static const _maxUrl = 500;

  final _waiting = <(Map<String, dynamic>, int)>[];
  final _seen = <String>{};
  final _random = Random();
  Timer? _timer;

  void relay({
    required String pkId,
    required String roomId,
    required String name,
    required String text,
    PkPeerGift? gift,
  }) {
    if (pkId.isEmpty || roomId.isEmpty || text.trim().isEmpty) return;
    // A very busy chat drops its oldest lines instead of falling behind.
    if (_waiting.length >= _maxWaiting) {
      final line = _waiting.indexWhere((w) => w.$1['kind'] == _chat);
      _waiting.removeAt(line < 0 ? 0 : line);
    }
    // A long link is left out; the other phone has it in its gift list.
    String url(String value) => value.length > _maxUrl ? '' : value;
    // Gifts go ahead of waiting chat.
    final firstChat = _waiting.indexWhere((w) => w.$1['kind'] == _chat);
    final at = gift == null || firstChat < 0 ? _waiting.length : firstChat;
    _waiting.insert(at, (
      {
        'kind': gift == null ? _chat : _gift,
        'pk': pkId,
        'room': roomId,
        'id':
            '${DateTime.now().microsecondsSinceEpoch}'
            '${_random.nextInt(1 << 20)}',
        'name': String.fromCharCodes(name.trim().runes.take(60)),
        'text': String.fromCharCodes(
          text.runes.take(gift == null ? _maxChars : 200),
        ),
        if (gift != null) ...{
          'host': gift.hostId,
          'host_room': gift.hostRoomId,
          'gift': gift.giftId,
          'anim': url(gift.animationUrl),
          'sound': url(gift.soundUrl),
          'qty': gift.quantity,
          'pts': gift.points,
          'from': gift.senderId,
          'avatar': url(gift.senderAvatar),
        },
      },
      gift == null ? _copies : _giftCopies,
    ));
    _timer ??= Timer.periodic(_gap, (_) => _sendNext());
    if (_waiting.length == 1) _sendNext();
  }

  void _sendNext() {
    if (_waiting.isEmpty) {
      _timer?.cancel();
      _timer = null;
      return;
    }
    final (packet, left) = _waiting.removeAt(0);
    if (left > 1) _waiting.add((packet, left - 1));
    unawaited(_send(packet).catchError((_) {}));
  }

  /// The line in [packet], or null when it is not for this phone: another
  /// battle, this room's own chat, or a copy already shown.
  PkPeerChatLine? receive(
    Map<String, dynamic> packet, {
    required String pkId,
    required String roomId,
  }) {
    final isGift = packet['kind'] == _gift;
    if ((!isGift && packet['kind'] != _chat) || pkId.isEmpty) return null;
    if (packet['pk'] != pkId || packet['room'] == roomId) return null;
    final text = packet['text']?.toString() ?? '';
    if (text.trim().isEmpty || !_seen.add('${packet['id']}')) return null;
    if (_seen.length > 500) _seen.remove(_seen.first);
    final name = packet['name']?.toString().trim() ?? '';
    String read(String key) => packet[key]?.toString() ?? '';
    return (
      name: name.isEmpty ? 'Viewer' : name,
      text: text,
      gift: !isGift
          ? null
          : (
              hostId: read('host'),
              hostRoomId: read('host_room'),
              giftId: read('gift'),
              animationUrl: read('anim'),
              soundUrl: read('sound'),
              quantity: int.tryParse(read('qty')) ?? 1,
              points: int.tryParse(read('pts')) ?? 0,
              senderId: read('from'),
              senderAvatar: read('avatar'),
            ),
    );
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _waiting.clear();
  }
}
