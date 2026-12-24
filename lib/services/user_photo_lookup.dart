import 'package:qobo_one_live/app/user_flow/live_broadcast/utils/live_room_profile_utils.dart';
import 'package:qobo_one_live/repo/frame/frame_urls.dart';
import 'package:qobo_one_live/repo/user/user_repo.dart';
import 'package:qobo_one_live/utils/api_image_utils.dart';
import 'package:qobo_one_live/utils/zego_live_id_utils.dart';

typedef UserPhoto = ({String name, String avatarUrl, String frameUrl});

/// Names and photos for people Zego only gives an id for.
///
/// Zego's user list has no picture, so viewers showed as initials. Each person
/// is asked for once and then remembered.
class UserPhotoLookup {
  UserPhotoLookup({Future<Map<String, dynamic>?> Function(String id)? fetch})
    : _fetch =
          fetch ??
          ((id) =>
              UserRepo().getPublicProfile(userId: id, isShowLoader: false));

  static UserPhotoLookup instance = UserPhotoLookup();

  static const _atOnce = 3;
  static const _maxTries = 2;

  final Future<Map<String, dynamic>?> Function(String id) _fetch;
  final _known = <String, UserPhoto>{};
  final _tries = <String, int>{};
  final _running = <String, Future<void>>{};

  String _key(String id) =>
      id.trim().isEmpty ? '' : ZegoLiveIdUtils.sanitizeUserId(id.trim());

  UserPhoto? cached(String id) => _known[_key(id)];

  /// Looks up everyone in [ids] not known yet. True when anyone new was found.
  Future<bool> load(Iterable<String> ids) async {
    final waiting = <String, String>{
      for (final id in ids)
        if (_key(id).isNotEmpty &&
            !_known.containsKey(_key(id)) &&
            (_running.containsKey(_key(id)) ||
                (_tries[_key(id)] ?? 0) < _maxTries))
          _key(id): ZegoLiveIdUtils.toApiUserId(id),
    };
    if (waiting.isEmpty) return false;
    final queue = waiting.entries.toList();
    Future<void> worker() async {
      while (queue.isNotEmpty) {
        final next = queue.removeAt(0);
        await (_running[next.key] ??= _load(next.key, next.value).whenComplete(
          () {
            // A block: returning the removed future would wait on itself.
            _running.remove(next.key);
          },
        ));
      }
    }

    await Future.wait([for (var i = 0; i < _atOnce; i++) worker()]);
    return waiting.keys.any(_known.containsKey);
  }

  Future<void> _load(String key, String id) async {
    _tries[key] = (_tries[key] ?? 0) + 1;
    try {
      final data = (await _fetch(id))?['data'];
      if (data is! Map) return;
      final outer = Map<String, dynamic>.from(data);
      final nested = outer['user'];
      final user = nested is Map ? Map<String, dynamic>.from(nested) : outer;
      _known[key] = (
        name:
            readRoomField(user, const [
              'name',
              'displayName',
              'display_name',
              'username',
            ]) ??
            '',
        avatarUrl:
            ApiImageUtils.normalize(
              readRoomField(user, const [
                'displayPicture',
                'display_picture',
                'avatarUrl',
                'avatar_url',
                'avatar',
                'profileImage',
              ]),
            ) ??
            '',
        frameUrl: ApiImageUtils.normalize(readAvatarFrameUrl(user)) ?? '',
      );
    } catch (_) {
      // Initials stay; the next change in the room tries once more.
    }
  }
}
