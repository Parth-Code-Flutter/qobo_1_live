import 'package:qobo_one_live/utils/api_image_utils.dart';

/// Filters of the Calls tab. [roomType] is the server's name for the kind.
enum CallCategory {
  all('All'),
  audio('Audio Room', 'audio'),
  video('Video Room', 'video'),
  pk('PK Battle'),
  live('Live Streaming', 'live_stream');

  const CallCategory(this.label, [this.roomType = '']);

  final String label;
  final String roomType;

  /// Fits under a filter icon.
  String get shortLabel => switch (this) {
    audio => 'Audio',
    video => 'Video',
    live => 'Live',
    _ => label,
  };
}

/// A host who is live now, from the room and live-stream lists.
class CallHost {
  const CallHost({
    required this.roomId,
    required this.userId,
    required this.name,
    required this.avatar,
    required this.category,
    required this.viewers,
    required this.room,
  });

  factory CallHost.fromRoom(Map<String, dynamic> room) {
    final rawHost =
        room['host'] ?? room['owner'] ?? room['user'] ?? room['hostUser'];
    final host = rawHost is Map ? rawHost : const {};
    return CallHost(
      roomId: _text([room['_id'], room['id'], room['roomId'], room['room_id']]),
      userId: _text([
        host['_id'],
        host['id'],
        host['userId'],
        room['hostUserId'],
        room['hostId'],
        room['createdBy'],
        room['userId'],
      ]),
      name: _text([
        host['name'],
        host['displayName'],
        room['hostName'],
        room['name'],
        room['title'],
        'Host',
      ]),
      avatar: ApiImageUtils.normalize(
        _text([
          host['displayPicture'],
          host['avatar'],
          host['avatarUrl'],
          room['hostDisplayPicture'],
          room['hostAvatar'],
          room['displayPicture'],
          room['coverImage'],
        ]),
      ),
      category: categoryOf(room['type'], orElse: CallCategory.video),
      // Not the heat score, which also counts gifts.
      viewers:
          const ['viewerCount', 'onlineCount', 'listenerCount', 'audienceCount']
              .map((k) => int.tryParse('${room[k]}') ?? 0)
              .firstWhere((n) => n > 0, orElse: () => 0),
      room: room,
    );
  }

  final String roomId;
  final String userId;
  final String name;
  final String? avatar;
  final CallCategory category;
  final int viewers;

  /// As the server sent it, for joining.
  final Map<String, dynamic> room;

  /// Only when the server says so.
  bool get isVerified {
    final host = room['host'];
    return room['isVerified'] == true ||
        host is Map && host['isVerified'] == true;
  }

  bool get acceptsVoice => room['acceptsVoiceCall'] != false;
  bool get acceptsVideo => room['acceptsVideoCall'] != false;

  /// What the caller pays; null when the server did not say.
  double? get voiceRate => _rate(room['voiceCoinsPerSecond']);
  double? get videoRate => _rate(room['videoCoinsPerSecond']);

  static double? _rate(dynamic value) {
    final rate = double.tryParse('$value');
    return rate != null && rate > 0 ? rate : null;
  }

  static CallCategory categoryOf(
    dynamic type, {
    required CallCategory orElse,
  }) => switch ('$type'.trim().toLowerCase().replaceAll('-', '_')) {
    'audio' || 'audio_room' => CallCategory.audio,
    'video' || 'video_room' => CallCategory.video,
    'live_stream' || 'livestream' || 'live' => CallCategory.live,
    _ => orElse,
  };

  String get _streamId => _text([
    room['liveStreamingId'],
    room['zegoLiveId'],
    if (category == CallCategory.live) room['channelName'],
  ]);

  Set<String> get ids => {roomId, if (_streamId.isNotEmpty) _streamId};

  /// The PK lookup knows live streams by their stream id.
  String get pkLookupId => category == CallCategory.live && _streamId.isNotEmpty
      ? _streamId
      : roomId;

  /// "Live Audio Room | 450 listening"
  String get status {
    final kind = switch (category) {
      CallCategory.audio => 'Live Audio Room',
      CallCategory.live => 'Live Stream',
      _ => 'Live Video Room',
    };
    if (viewers == 0) return kind;
    final verb = category == CallCategory.audio ? 'listening' : 'watching';
    return '$kind | ${_short(viewers)} $verb';
  }

  static String _short(int n) {
    if (n < 1000) return '$n';
    final (value, unit) = n < 999950 ? (n / 1000, 'k') : (n / 1000000, 'M');
    return '${value.toStringAsFixed(1).replaceAll('.0', '')}$unit';
  }

  static String _text(List<dynamic> values) {
    for (final value in values) {
      final text = value?.toString().trim() ?? '';
      if (text.isNotEmpty && text != 'null') return text;
    }
    return '';
  }
}
