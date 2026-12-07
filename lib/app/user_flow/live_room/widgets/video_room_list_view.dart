import 'package:flutter/material.dart';
import 'package:qobo_one_live/constants/app_light_theme.dart';
import 'package:qobo_one_live/constants/color_constants.dart';
import 'package:qobo_one_live/constants/image_constants.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/utils/live_room_profile_utils.dart';
import 'package:qobo_one_live/repo/frame/frame_urls.dart';
import 'package:qobo_one_live/utils/api_image_utils.dart';
import 'package:qobo_one_live/utils/app_widgets/app_spaces.dart';
import 'package:qobo_one_live/utils/app_widgets/listing_photo_card.dart';
import 'package:qobo_one_live/utils/app_widgets/live_session_badge.dart';
import 'package:qobo_one_live/utils/app_widgets/rooms_empty_state.dart';
import 'package:qobo_one_live/utils/user_role.dart';
import 'package:qobo_one_live/utils/app_widgets/dating_empty_hero.dart';
import 'package:qobo_one_live/utils/geo/country_flag_utils.dart';
import 'package:qobo_one_live/utils/text_utils/app_text.dart';
import 'package:qobo_one_live/utils/text_utils/text_styles.dart';

/// Parsed card model for the video-room browse grid.
typedef _VideoRoomTileData = ({
  String title,
  String hostName,
  String viewerCountShort,
  String image,
  String avatar,
  String? frameUrl,
  String? countryFlag,
  String? countryLabel,
  Map<String, dynamic> room,
});

/// Video rooms listing — clean Bigo / party-room style 2-column grid.
///
/// Cover-first cards, small framed host avatars at the bottom, and a simple
/// people-count pill (no overlapping chips or giant center crowns).
class VideoRoomListView extends StatefulWidget {
  const VideoRoomListView({
    super.key,
    this.rooms = const <Map<String, dynamic>>[],
    this.isLoading = false,
    this.onJoinLive,
    this.onCreateVideoRoom,
    this.onRefresh,
    this.showCreatePanel = true,
  });

  final List<Map<String, dynamic>> rooms;
  final bool isLoading;
  final ValueChanged<Map<String, dynamic>>? onJoinLive;
  final VoidCallback? onCreateVideoRoom;
  final Future<void> Function()? onRefresh;
  final bool showCreatePanel;

  static const String roomLabel = 'Video Room';

  @override
  State<VideoRoomListView> createState() => _VideoRoomListViewState();
}

class _VideoRoomListViewState extends State<VideoRoomListView> {
  @override
  Widget build(BuildContext context) {
    final tiles = List<_VideoRoomTileData>.generate(
      widget.rooms.length,
      (index) => _tileFromRoom(widget.rooms[index], index),
    );

    if (widget.isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: kColorPrimary, strokeWidth: 2),
      );
    }

    return RefreshIndicator(
      color: kColorPrimary,
      backgroundColor: AppLightUi.card,
      onRefresh: widget.onRefresh ?? () async {},
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          if (widget.showCreatePanel)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
              sliver: SliverToBoxAdapter(
                child: _CreateVideoRoomPanel(
                  liveCount: tiles.length,
                  onTap: widget.onCreateVideoRoom,
                ),
              ),
            ),
          if (tiles.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _VideoRoomsEmptyState(
                onCreate: widget.onCreateVideoRoom,
              ),
            )
          else ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    const Expanded(
                      child: SemiBoldText(
                        text: 'Live now',
                        fontSize: TextStyles.k16FontSize,
                        color: AppLightUi.title,
                      ),
                    ),
                    AppText(
                      text:
                          '${tiles.length} ${tiles.length == 1 ? 'room' : 'rooms'}',
                      fontSize: TextStyles.k12FontSize,
                      color: AppLightUi.subtitle,
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 28),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: ListingPhotoCard.aspectRatio,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final data = tiles[index];
                    final country = data.countryLabel ?? '';
                    final photos = listingProfilePhotoUrls(data.room);
                    final profile = photos.isEmpty ? data.avatar : photos.first;
                    return ListingPhotoCard(
                      name: data.hostName,
                      imageUrl: profile,
                      photoUrls: photos,
                      avatarUrl: profile,
                      frameUrl: data.frameUrl,
                      frameSeed: data.room['id']?.toString() ?? data.hostName,
                      subtitle: data.title == data.hostName ? null : data.title,
                      country: country.isEmpty ? null : country,
                      role: listingHostRole(data.room),
                      statLabel: ListingPhotoCard.viewerStat(
                        data.viewerCountShort,
                      ),
                      badge: const LiveSessionBadge(
                        kind: LiveSessionKind.video,
                        compact: true,
                      ),
                      onTap: widget.onJoinLive == null
                          ? null
                          : () => widget.onJoinLive!(data.room),
                    );
                  },
                  childCount: tiles.length,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  _VideoRoomTileData _tileFromRoom(Map<String, dynamic> room, int index) {
    const fallbackImages = [kImgTemp2, kImgTemp3, kImgTemp4, kImgTemp5];
    final host = room['host'];
    final hostMap = host is Map ? host : const <String, dynamic>{};
    final nestedRoom = room['roomData'];
    final nestedMap = nestedRoom is Map
        ? Map<String, dynamic>.from(nestedRoom)
        : const <String, dynamic>{};

    final title =
        _text(room['name']) ??
        _text(room['title']) ??
        _text(nestedMap['name']) ??
        _text(room['hostName']) ??
        'Video Room';
    final hostName =
        _text(room['hostName']) ??
        _text(hostMap['name']) ??
        _text(nestedMap['hostName']) ??
        'Host';
    final viewers =
        _formatViewers(
          _text(room['viewerCount']) ??
              _text(room['onlineCount']) ??
              _text(room['heatScore']) ??
              _text(room['audienceCount']) ??
              _text(nestedMap['viewerCount']) ??
              '0',
        );

    final image =
        ApiImageUtils.normalize(
          _firstNonEmpty([
            room['backgroundImage'],
            room['background_image'],
            room['backgroundUrl'],
            room['background_url'],
            room['background'],
            nestedMap['backgroundImage'],
            nestedMap['backgroundUrl'],
            nestedMap['background_url'],
            room['coverImage'],
            room['image'],
            room['thumbnail'],
            room['poster'],
            nestedMap['coverImage'],
          ]),
        ) ??
        fallbackImages[index % fallbackImages.length];

    final avatar =
        ApiImageUtils.normalize(
          _firstNonEmpty([
            room['hostDisplayPicture'],
            room['hostAvatar'],
            hostMap['displayPicture'],
            hostMap['avatar'],
            nestedMap['hostDisplayPicture'],
            nestedMap['hostAvatar'],
          ]),
        ) ??
        fallbackImages[(index + 1) % fallbackImages.length];

    final frameUrl = readHostAvatarFrameUrl(room);

    final countryRaw = _firstNonEmpty([
      room['countryCode'],
      room['country'],
      room['countryName'],
      hostMap['countryCode'],
      hostMap['country'],
      nestedMap['countryCode'],
      nestedMap['country'],
      nestedMap['countryName'],
    ]);
    final country = CountryFlagUtils.resolve(countryRaw);

    return (
      title: title,
      hostName: hostName,
      viewerCountShort: viewers,
      image: image,
      avatar: avatar,
      frameUrl: frameUrl,
      countryFlag: country?.emoji,
      countryLabel: countryRaw,
      room: room,
    );
  }

  String _formatViewers(String raw) {
    final n = int.tryParse(raw.replaceAll(RegExp(r'[^0-9]'), ''));
    if (n == null) return raw;
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(n >= 10000 ? 0 : 1)}K';
    return '$n';
  }

  String? _firstNonEmpty(List<dynamic> values) {
    for (final value in values) {
      final text = _text(value);
      if (text != null) return text;
    }
    return null;
  }

  String? _text(dynamic value) {
    final text = value?.toString().trim();
    if (text == null || text.isEmpty || text == 'null') return null;
    return text;
  }
}

class _CreateVideoRoomPanel extends StatelessWidget {
  const _CreateVideoRoomPanel({required this.liveCount, this.onTap});

  final int liveCount;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(
              colors: [AppLightUi.pink, AppLightUi.violet],
            ),
            border: Border.all(
              color: AppLightUi.pinkSoft.withValues(alpha: 0.45),
            ),
            boxShadow: [
              BoxShadow(
                color: AppLightUi.title.withValues(alpha: 0.08),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              const Icon(Icons.videocam_rounded, color: kColorWhite, size: 22),
              Spacing.h10,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SemiBoldText(
                      text: 'Start video room',
                      fontSize: TextStyles.k14FontSize,
                      color: kColorWhite,
                    ),
                    AppText(
                      text: '$liveCount live now',
                      fontSize: TextStyles.k10FontSize,
                      color: kColorWhite.withValues(alpha: 0.72),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: kColorWhite,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const SemiBoldText(
                  text: 'Create',
                  fontSize: TextStyles.k12FontSize,
                  color: kColorPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VideoRoomsEmptyState extends StatelessWidget {
  const _VideoRoomsEmptyState({this.onCreate});

  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    return RoomsEmptyState(
      heroStyle: DatingEmptyHeroStyle.video,
      title: 'No video rooms yet',
      subtitle:
          'Go live on camera — someone special might join tonight.',
      accentColors: const [Color(0xFFFF5C9A), Color(0xFFB14DFF)],
      ctaLabel: onCreate == null ? null : 'Start video room',
      onCta: onCreate,
    );
  }
}
