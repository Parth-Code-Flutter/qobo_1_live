import 'package:get/get.dart';
import 'package:qobo_one_live/constants/local_storage_constants.dart';
import 'package:qobo_one_live/constants/status_code_constants.dart';
import 'package:qobo_one_live/repo/auth/auth_repo.dart';
import 'package:qobo_one_live/repo/background/background_repo.dart';
import 'package:qobo_one_live/repo/frame/frame_urls.dart';
import 'package:qobo_one_live/services/api_constants.dart';
import 'package:qobo_one_live/utils/api_image_utils.dart';
import 'package:qobo_one_live/utils/app_widgets/profile_background_media.dart';
import 'package:qobo_one_live/utils/local_storage/controllers/local_storage_controller.dart';

/// Centralized, app-wide user session store.
///
/// Keeps profile data in memory for fast access and syncs it with local storage
/// so any screen can read user info without repeating storage/API parsing logic.
class UserSessionController extends GetxController {
  UserSessionController({AuthRepo? authRepo, BackgroundRepo? backgroundRepo})
    : _authRepo = authRepo ?? AuthRepo(),
      _backgroundRepo = backgroundRepo ?? BackgroundRepo();

  final AuthRepo _authRepo;
  final BackgroundRepo _backgroundRepo;
  Map<String, dynamic>? _profileData;
  bool _syncingEquippedBackground = false;

  Map<String, dynamic>? get profileData => _profileData;
  String get userId => _stringValue('id');
  String get userName => _stringValue('name');
  String get email => _stringValue('email');
  String get phone => _stringValue('phone');
  String get role => _stringValueFromProfile(const ['role', 'userRole']);
  String get agencyCode =>
      _stringValueFromProfile(const ['agencyCode', 'agency_code']);
  String get displayPicturePath => _stringValue('displayPicture');

  /// Entry-frame SVGA played when this user joins a room or live stream.
  String get entryFrameUrl {
    final direct = readEntryFrameUrl(_profileData);
    if (direct != null && direct.isNotEmpty) return direct;
    final nested = _profileData?['user'];
    if (nested is Map) {
      return readEntryFrameUrl(Map<String, dynamic>.from(nested)) ?? '';
    }
    return '';
  }

  /// Entrance sound played with [entryFrameUrl]. Empty when the frame has none.
  String get entrySoundUrl {
    final direct = readEntrySoundUrl(_profileData);
    if (direct != null && direct.isNotEmpty) return direct;
    final nested = _profileData?['user'];
    if (nested is Map) {
      return readEntrySoundUrl(Map<String, dynamic>.from(nested)) ?? '';
    }
    return '';
  }

  /// Avatar border only. An equipped entry frame is not drawn around the photo.
  String get profileFrameUrl {
    final direct = readAvatarFrameUrl(_profileData);
    if (direct != null && direct.isNotEmpty) return direct;
    final nested = _profileData?['user'];
    if (nested is Map) {
      return readAvatarFrameUrl(Map<String, dynamic>.from(nested)) ?? '';
    }
    return '';
  }
  String get profileBackgroundUrl {
    final saved = _stringValueFromProfile(const [
      'profileBackgroundUrl',
      'profile_background_url',
    ]);
    final fromProfile = _stringValueFromProfile(const [
      'profileBackground.previewUrl',
      'profileBackground.thumbnail',
      'profileBackground.thumbnailUrl',
      'profileBackground.coverImage',
      'profileBackground.image',
      'profileBackground.imageUrl',
      'profile_background.previewUrl',
      'profile_background.image',
      'profile_background.imageUrl',
      'profileBackground.animationUrl',
      'profileBackground.svgaUrl',
      'profile_background.animationUrl',
      'backgroundUrl',
      'background_url',
      'profileBackground',
      'profile_background',
    ]);
    // A previously saved animation must not hide the new still preview.
    return ProfileBackgroundMedia.preferredDisplayUrl([
      if (!ProfileBackgroundMedia.isSvgaUrl(saved)) saved,
      fromProfile,
      saved,
    ]);
  }

  /// Static thumbnail for the equipped cover when the animated `.svga` 404s.
  String get profileBackgroundPreviewUrl => _stringValueFromProfile(const [
    'profileBackgroundPreviewUrl',
    'profile_background_preview_url',
  ]);

  /// Entrance nameplate style from `GET /api/user/profile` (defaults to classic).
  String get pattiStyle {
    final value = _stringValueFromProfile(const ['pattiStyle', 'patti_style']);
    return value.isNotEmpty ? value : 'classic';
  }

  /// An explicit privileged role takes precedence over stale compatibility flags.
  String get effectiveRole {
    final normalized = role.trim().toLowerCase().replaceAll(' ', '_');
    if (normalized == 'super_admin') return 'super_admin';
    if (['agency', 'agency_owner', 'agencyowner'].contains(normalized)) {
      return 'agency';
    }
    if (normalized == 'host') return 'host';
    if ([
      'coin_seller',
      'coins_seller',
      'seller',
      'seller_admin',
    ].contains(normalized)) {
      return 'coins_seller';
    }
    for (final entry in const {
      'super_admin': ['roleFlags.isSuperAdmin'],
      'agency': ['roleFlags.isAgency'],
      'host': ['roleFlags.isHost'],
      'coins_seller': [
        'roleFlags.isCoinsSeller',
        'isCoinsSeller',
        'isCoinSeller',
        'is_coins_seller',
        'is_coin_seller',
        'coinsSeller',
        'coins_seller',
      ],
    }.entries) {
      if (_boolValueFromProfile(entry.value)) return entry.key;
    }
    final sellerStatus = _stringValueFromProfile(const [
      'coinsSellerStatus',
      'coinSellerStatus',
      'coins_seller_status',
      'sellerStatus',
      'seller_status',
    ]).toLowerCase();
    if (sellerStatus == 'approved' || sellerStatus == 'active') {
      return 'coins_seller';
    }
    return 'user';
  }

  bool get isSuperAdmin => effectiveRole == 'super_admin';
  bool get isAgency => effectiveRole == 'agency';
  bool get isHost => effectiveRole == 'host';
  bool get isCoinSeller => effectiveRole == 'coins_seller';

  /// Real SVIP expiry. `isVip` on the profile is not this membership.
  DateTime? _svipExpiresAt;

  bool get isSvipMember {
    final expires = _svipExpiresAt;
    if (expires != null && expires.isAfter(DateTime.now())) return true;
    // Profile `isVip` is a frame/seat flag, so it does not unlock SVIP perks.
    if (_boolValueFromProfile(const [
      'isSvip',
      'isSVIP',
      'is_svip',
      'svipActive',
      'isSvipActive',
    ])) {
      return true;
    }
    final level = int.tryParse(
      _stringValueFromProfile(const ['vipLevel', 'vip_level']),
    );
    return (level ?? 0) >= 5;
  }

  String get _svipCacheKey => 'svip_expires_at_${userId.trim()}';

  /// Server visibility flags control application shortcuts; an approved role
  /// always has exactly its own dashboard shortcut even with stale icon flags.
  bool _showRoleIcon(String icon, String targetRole) {
    if (effectiveRole != 'user') return effectiveRole == targetRole;
    final nested = _profileData?['user'];
    final raw =
        _readProfileValue(_profileData, 'roleIcons.$icon') ??
        (nested is Map ? _readProfileValue(nested, 'roleIcons.$icon') : null);
    if (raw == null) return true;
    return raw == true || raw == 1 || raw.toString().toLowerCase() == 'true';
  }

  bool get showSuperAdminIcon => _showRoleIcon('showSuperAdmin', 'super_admin');
  bool get showAgencyIcon => _showRoleIcon('showAgency', 'agency');
  bool get showHostIcon => _showRoleIcon('showHost', 'host');
  bool get showCoinsSellerIcon =>
      _showRoleIcon('showCoinsSeller', 'coins_seller');

  /// Merchant Hub entry for staff. Coin sellers keep their own tile.
  /// A normal user never sees this.
  bool get showCoinTransfer {
    switch (effectiveRole) {
      case 'super_admin':
      case 'agency':
      case 'host':
        return true;
      default:
        return false;
    }
  }

  /// Profile header counters — prefer backend `formatted*` strings (e.g. "2K").
  String get formattedVisitors => _formattedSocialStat(
    formattedKeys: const ['formattedVisitors', 'stats.formattedVisitors'],
    countKeys: const ['visitorsCount', 'stats.visitors'],
  );

  String get formattedFriends => _formattedSocialStat(
    formattedKeys: const ['formattedFriends', 'stats.formattedFriends'],
    countKeys: const ['friendsCount', 'stats.friends'],
  );

  String get formattedFollowing => _formattedSocialStat(
    formattedKeys: const ['formattedFollowing', 'stats.formattedFollowing'],
    countKeys: const ['followingCount', 'stats.following'],
  );

  String get formattedFollowers => _formattedSocialStat(
    formattedKeys: const ['formattedFollowers', 'stats.formattedFollowers'],
    countKeys: const ['followersCount', 'stats.followers'],
  );

  String get levelBadge {
    final badge = _stringValueFromProfile(const ['levelBadge', 'level_badge']);
    if (badge.isNotEmpty) return badge;
    final level = _intFromProfile(const ['level']);
    return 'LV.$level';
  }

  /// Profile country name. Accepts a string, a `{name}` object, or the
  /// country saved at the start of `currentLocation`.
  String get country {
    final direct = _countryLabelFrom(_profileData);
    if (direct.isNotEmpty) return direct;
    final nested = _profileData?['user'];
    if (nested is Map) {
      final fromUser = _countryLabelFrom(Map<String, dynamic>.from(nested));
      if (fromUser.isNotEmpty) return fromUser;
    }
    final location = _stringValueFromProfile(const [
      'currentLocation',
      'current_location',
    ]);
    if (location.isEmpty || location.toLowerCase() == 'null') return '';
    final first = location.split(',').first.trim();
    return first.toLowerCase() == 'null' ? '' : first;
  }

  String _countryLabelFrom(Map<dynamic, dynamic>? source) {
    if (source == null) return '';
    for (final key in const ['country', 'countryName', 'country_name']) {
      final value = source[key];
      if (value is Map) {
        for (final nameKey in const ['name', 'countryName', 'label']) {
          final text = value[nameKey]?.toString().trim() ?? '';
          if (text.isNotEmpty && text.toLowerCase() != 'null') return text;
        }
        continue;
      }
      final text = value?.toString().trim() ?? '';
      if (text.isNotEmpty &&
          text.toLowerCase() != 'null' &&
          !text.startsWith('{')) {
        return text;
      }
    }
    return '';
  }

  String get displayName {
    if (userName.isNotEmpty) return userName;
    if (email.isNotEmpty) return email;
    if (phone.isNotEmpty) return phone;
    return 'User';
  }

  /// Builds final avatar URL from relative path when needed.
  String? get displayPictureUrl {
    final path = displayPicturePath;
    if (path.isEmpty) return null;
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    return '${ApiConstants.baseUrl}$path';
  }

  /// Initials fallback used when profile image is missing.
  String get initials {
    final source = displayName.trim();
    if (source.isEmpty) return 'U';
    final parts = source
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return source.substring(0, source.length >= 2 ? 2 : 1).toUpperCase();
  }

  Future<void> loadFromStorage() async {
    final storage = _storage;
    _profileData = await storage.getJsonFromStorage(kStorageUserData);
    await refreshSvipMembership();
  }

  /// Reads the expiry saved when SVIP is purchased.
  Future<void> refreshSvipMembership() async {
    if (userId.trim().isEmpty) {
      _svipExpiresAt = null;
      update();
      return;
    }
    final raw = await _storage.getStringFromStorage(_svipCacheKey);
    _svipExpiresAt = DateTime.tryParse(raw)?.toLocal();
    update();
  }

  /// Keeps profile and live chat in sync with the SVIP screen.
  Future<void> setSvipExpiry(DateTime? expiresAt) async {
    final active = expiresAt != null && expiresAt.isAfter(DateTime.now());
    _svipExpiresAt = active ? expiresAt : null;
    if (userId.trim().isNotEmpty) {
      await _storage.writeStringStorage(
        _svipCacheKey,
        active ? expiresAt.toUtc().toIso8601String() : '',
      );
    }
    update();
  }

  Future<void> saveProfile(Map<String, dynamic> data) async {
    _profileData = Map<String, dynamic>.from(data);
    try {
      await _storage.writeJsonStorage(kStorageUserData, _profileData!);
    } catch (_) {
      // Keep the in-memory profile even if secure storage is unavailable.
    }
    update();
  }

  Future<bool> refreshProfileFromApi({bool isShowLoader = false}) async {
    final response = await _authRepo.getProfile(isShowLoader: isShowLoader);
    if (response == null) return false;

    final rawCode = response['statusCode'];
    final statusCode = rawCode is int
        ? rawCode
        : int.tryParse(rawCode?.toString() ?? '') ?? 0;
    if (statusCode != 1 && statusCode != StatusCodeConstants.success) {
      return false;
    }

    final rawData = response['data'];
    final data = rawData is Map<String, dynamic>
        ? rawData
        : rawData is Map
        ? Map<String, dynamic>.from(rawData)
        : null;
    if (data == null) return false;

    await saveProfile(data);
    // getProfile often omits cover media — merge equipped backpack URL + preview.
    await syncEquippedProfileBackgroundFromBackpack();
    await refreshSvipMembership();
    return true;
  }

  /// Reads `GET /api/background/my-backpack` and stores the equipped cover URL
  /// (plus a static preview when available) so Profile tab / Basic Profile can
  /// still show distinct art when Render 404s the `.svga` upload.
  Future<void> syncEquippedProfileBackgroundFromBackpack() async {
    if (_syncingEquippedBackground) return;
    _syncingEquippedBackground = true;
    try {
      final response = await _backgroundRepo.getMyBackpack(isShowLoader: false);
      final rawData = response?['data'];
      final items = rawData is List
          ? rawData
          : (rawData is Map && rawData['items'] is List)
          ? rawData['items'] as List
          : const [];

      for (final raw in items.whereType<Map>()) {
        if (raw['isEquipped'] != true) continue;
        final details = raw['backgroundDetails'] ?? raw['background_details'];
        final background = details is Map
            ? Map<String, dynamic>.from(details)
            : const <String, dynamic>{};
        final url = ApiImageUtils.normalize(
          ProfileBackgroundMedia.preferredDisplayUrl([
            background['previewUrl'],
            background['thumbnail'],
            background['thumbnailUrl'],
            background['coverImage'],
            background['image'],
            background['imageUrl'],
            raw['previewUrl'],
            raw['thumbnail'],
            raw['thumbnailUrl'],
            raw['image'],
            raw['imageUrl'],
            background['animationUrl'],
            background['svgaUrl'],
            background['svga'],
          ]),
        );
        if (url == null || url.isEmpty) break;

        final preview = ApiImageUtils.normalize(
          _firstNonSvga([
            background['previewUrl'],
            background['thumbnail'],
            background['thumbnailUrl'],
            background['coverImage'],
            background['image'],
            background['imageUrl'],
            raw['previewUrl'],
            raw['thumbnail'],
            raw['thumbnailUrl'],
            raw['image'],
            raw['imageUrl'],
          ]),
        );

        final updated = Map<String, dynamic>.from(_profileData ?? {});
        updated['profileBackgroundUrl'] = url;
        updated['poster'] = url;
        if (preview != null && preview.isNotEmpty) {
          updated['profileBackgroundPreviewUrl'] = preview;
        } else {
          updated.remove('profileBackgroundPreviewUrl');
        }
        await saveProfile(updated);
        break;
      }
    } catch (_) {
      // Cover sync is best-effort; keep existing session values.
    } finally {
      _syncingEquippedBackground = false;
    }
  }

  String? _firstNonSvga(List<dynamic> values) {
    for (final value in values) {
      final text = value?.toString().trim() ?? '';
      if (text.isEmpty || text == 'null') continue;
      if (ProfileBackgroundMedia.isSvgaUrl(text)) continue;
      return text;
    }
    return null;
  }

  Future<void> clearSession() async {
    _profileData = null;
    update();
  }

  String _stringValue(String key) {
    return _stringValueFromProfile([key]);
  }

  String _stringValueFromProfile(List<String> keys) {
    for (final key in keys) {
      final direct = _readProfileValue(_profileData, key);
      final directValue = _cleanString(direct);
      if (directValue.isNotEmpty) return directValue;

      // Auth responses can be cached as `{ user: {...}, token: ... }`, while
      // `getProfile` stores a flat user row. Support both shapes here.
      final nested = _profileData?['user'];
      if (nested is Map) {
        final nestedValue = _cleanString(_readProfileValue(nested, key));
        if (nestedValue.isNotEmpty) return nestedValue;
      }
    }
    return '';
  }

  dynamic _readProfileValue(Map<dynamic, dynamic>? source, String key) {
    if (source == null) return null;
    if (key.contains('.')) {
      dynamic cursor = source;
      for (final part in key.split('.')) {
        if (cursor is! Map) return null;
        cursor = cursor[part];
      }
      return cursor;
    }
    final value = source[key];
    if (value is Map) {
      return value['animationUrl'] ??
          value['svgaUrl'] ??
          value['svga'] ??
          value['image'] ??
          value['imageUrl'] ??
          value['url'] ??
          value['frameUrl'] ??
          value['frame_url'];
    }
    return value;
  }

  String _cleanString(dynamic value) {
    if (value == null) return '';
    return value.toString().trim();
  }

  bool _boolValueFromProfile(List<String> keys) {
    for (final key in keys) {
      final raw = _readProfileValue(_profileData, key);
      if (raw == true || raw == 1) return true;
      final text = raw.toString().trim().toLowerCase();
      if (text == 'true' || text == '1' || text == 'yes') return true;
      final nested = _profileData?['user'];
      if (nested is Map) {
        final nestedRaw = _readProfileValue(nested, key);
        if (nestedRaw == true || nestedRaw == 1) return true;
        final nestedText = nestedRaw?.toString().trim().toLowerCase() ?? '';
        if (nestedText == 'true' || nestedText == '1' || nestedText == 'yes') {
          return true;
        }
      }
    }
    return false;
  }

  /// Reads a formatted social counter, falling back to a compact count string.
  String _formattedSocialStat({
    required List<String> formattedKeys,
    required List<String> countKeys,
  }) {
    final formatted = _stringValueFromProfile(formattedKeys);
    if (formatted.isNotEmpty && formatted.toLowerCase() != 'null') {
      return formatted;
    }
    return _compactCount(_intFromProfile(countKeys));
  }

  int _intFromProfile(List<String> keys) {
    for (final key in keys) {
      final raw = _readProfileValue(_profileData, key);
      if (raw is int) return raw;
      if (raw is num) return raw.toInt();
      final nested = _profileData?['user'];
      if (nested is Map) {
        final nestedRaw = _readProfileValue(nested, key);
        if (nestedRaw is int) return nestedRaw;
        if (nestedRaw is num) return nestedRaw.toInt();
        final nestedParsed = int.tryParse(nestedRaw?.toString() ?? '');
        if (nestedParsed != null) return nestedParsed;
      }
      final parsed = int.tryParse(raw?.toString() ?? '');
      if (parsed != null) return parsed;
    }
    return 0;
  }

  /// Compact display when the API omits `formatted*` (e.g. 10400 → 10.4K).
  String _compactCount(int value) {
    if (value < 1000) return '$value';
    if (value < 1000000) {
      return _formatWithSuffix(value / 1000, 'K');
    }
    return _formatWithSuffix(value / 1000000, 'M');
  }

  String _formatWithSuffix(double value, String suffix) {
    final oneDecimal = (value * 10).round() / 10;
    if (oneDecimal == oneDecimal.roundToDouble()) {
      return '${oneDecimal.toInt()}$suffix';
    }
    return '${oneDecimal.toStringAsFixed(1)}$suffix';
  }

  LocalStorage get _storage => LocalStorage.shared;
}
