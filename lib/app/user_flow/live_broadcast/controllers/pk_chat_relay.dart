import 'dart:async';
import 'dart:math';

/// One chat line from the other host's room.
typedef PkPeerChatLine = ({String name, String text});

/// Carries room chat between the two rooms of a PK battle.
///
/// Zego chat stays inside one room and each host has their own, so the other
/// team never saw a message. Everyone in both rooms plays both hosts' streams,
/// so each host attaches their room's lines to their own stream.
class PkChatRelay {
  PkChatRelay(this._send);

  /// Attaches one packet to the stream this phone publishes.
  final Future<void> Function(Map<String, dynamic> packet) _send;

  static const _kind = 'pk_chat';

  /// A packet can be lost with its video frame, so each one goes out 3 times.
  static const _copies = 3;
  static const _gap = Duration(milliseconds: 120);

  /// Zego takes 4096 bytes. A letter can need 4, plus the packet itself.
  static const _maxChars = 800;
  static const _maxWaiting = 60;

  final _waiting = <(Map<String, dynamic>, int)>[];
  final _seen = <String>{};
  final _random = Random();
  Timer? _timer;

  void relay({
    required String pkId,
    required String roomId,
    required String name,
    required String text,
  }) {
    if (pkId.isEmpty || roomId.isEmpty || text.trim().isEmpty) return;
    // A very busy chat drops its oldest lines instead of falling behind.
    if (_waiting.length >= _maxWaiting) _waiting.removeAt(0);
    _waiting.add((
      {
        'kind': _kind,
        'pk': pkId,
        'room': roomId,
        'id':
            '${DateTime.now().microsecondsSinceEpoch}'
            '${_random.nextInt(1 << 20)}',
        'name': String.fromCharCodes(name.trim().runes.take(60)),
        'text': String.fromCharCodes(text.runes.take(_maxChars)),
      },
      _copies,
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
    if (packet['kind'] != _kind || pkId.isEmpty) return null;
    if (packet['pk'] != pkId || packet['room'] == roomId) return null;
    final text = packet['text']?.toString() ?? '';
    if (text.trim().isEmpty || !_seen.add('${packet['id']}')) return null;
    if (_seen.length > 500) _seen.remove(_seen.first);
    final name = packet['name']?.toString().trim() ?? '';
    return (name: name.isEmpty ? 'Viewer' : name, text: text);
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _waiting.clear();
  }
}
