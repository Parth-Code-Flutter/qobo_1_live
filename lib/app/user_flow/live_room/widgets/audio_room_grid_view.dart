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
import 'package:qobo_one_live/utils/text_utils/app_text.dart';
import 'package:qobo_one_live/utils/text_utils/text_styles.dart';

typedef _AudioRoomTileData = ({
  String title,
  String hostName,
  String category,
  String listenerCount,
  int speakerCount,
  int maxSeats,
  String avatar,
  String? frameUrl,
  Map<String, dynamic> room,
});

class AudioRoomGridView extends StatelessWidget {
  const AudioRoomGridView({
    super.key,
    this.rooms = const <Map<String, dynamic>>[],
    this.isLoading = false,
    this.onCreateAudioRoom,
    this.onJoinRoom,
    this.onRefresh,
    this.showCreatePanel = true,
  });

  final List<Map<String, dynamic>> rooms;
  final bool isLoading;
  final VoidCallback? onCreateAudioRoom;
  final ValueChanged<Map<String, dynamic>>? onJoinRoom;
  final Future<void> Function()? onRefresh;
  final bool showCreatePanel;

  static const String roomLabel = 'Audio Room';

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: kColorPrimary, strokeWidth: 2),
      );
    }

    final tiles = List<_AudioRoomTileData>.generate(
      rooms.length,
      (index) => _tileFromRoom(rooms[index], index),
    );

    return RefreshIndicator(
      color: kColorPrimary,
      backgroundColor: AppLightUi.card,
      onRefresh: onRefresh ?? () async {},
      child: tiles.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(14, 48, 14, 120),
              children: [_AudioRoomsEmptyState(onCreate: onCreateAudioRoom)],
            )
          : GridView.builder(
              padding: const EdgeInsets.fromLTRB(10, 18, 10, 104),
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              // Let ornate avatar frames paint past cell edges.
              clipBehavior: Clip.none,
              itemCount: tiles.length + (showCreatePanel ? 1 : 0),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: ListingPhotoCard.aspectRatio,
              ),
              itemBuilder: (context, index) {
                if (showCreatePanel && index == tiles.length) {
                  return _AudioRoomCreateTile(onTap: onCreateAudioRoom);
                }
                final data = tiles[index];
                return _AudioRoomGridTile(
                  data: data,
                  onTap: onJoinRoom == null
                      ? null
                      : () => onJoinRoom!(data.room),
                );
              },
            ),
    );
  }

  _AudioRoomTileData _tileFromRoom(Map<String, dynamic> room, int index) {
    const fallbackImages = [kImgTemp2, kImgTemp3, kImgTemp4, kImgTemp5];
    final host = room['host'];
    final hostMap = host is Map ? host : const <String, dynamic>{};
    final title = _text(room['name']) ?? _text(room['title']) ?? 'Audio Room';
    final hostName =
        _text(room['hostName']) ?? _text(hostMap['name']) ?? 'Host';
    final listenerCount =
        _text(room['listenerCount']) ??
        _text(room['audienceCount']) ??
        _text(room['viewerCount']) ??
        '0';
    final speakerCount =
        int.tryParse(
          '${room['speakerCount'] ?? room['activeSpeakers'] ?? 0}',
        ) ??
        0;
    final maxSeats = int.tryParse('${room['maxSeats'] ?? 8}') ?? 8;
    final avatar =
        ApiImageUtils.normalize(
          _text(room['hostAvatar']) ??
              _text(room['hostDisplayPicture']) ??
              _text(hostMap['displayPicture']) ??
              _text(hostMap['avatar']) ??
              _text(room['coverImage']),
        ) ??
        fallbackImages[index % fallbackImages.length];
    final frameUrl = readHostAvatarFrameUrl(room);

    return (
      title: title,
      hostName: hostName,
      category: _text(room['category']) ?? 'Live audio chat',
      listenerCount: listenerCount,
      speakerCount: speakerCount,
      maxSeats: maxSeats,
      avatar: avatar,
      frameUrl: frameUrl,
      room: room,
    );
  }

  String? _text(dynamic value) {
    final text = value?.toString().trim();
    if (text == null || text.isEmpty || text == 'null') return null;
    return text;
  }
}

class _AudioRoomGridTile extends StatelessWidget {
  const _AudioRoomGridTile({
    required this.data,
    this.onTap,
  });

  final _AudioRoomTileData data;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final roomTitle = data.title.isNotEmpty ? data.title : 'Audio Room';
    final hostName = data.hostName.isNotEmpty ? data.hostName : 'Host';
    final country = _countryOf(data.room);

    final photos = listingProfilePhotoUrls(data.room);
    return ListingPhotoCard(
      name: hostName,
      imageUrl: photos.isEmpty ? data.avatar : photos.first,
      photoUrls: photos,
      avatarUrl: photos.isEmpty ? data.avatar : photos.first,
      frameUrl: data.frameUrl,
      frameSeed: data.room['id']?.toString() ?? hostName,
      subtitle: roomTitle == hostName ? data.category : roomTitle,
      country: country,
      role: listingHostRole(data.room),
      statLabel: ListingPhotoCard.viewerStat(data.listenerCount),
      badge: const LiveSessionBadge(
        kind: LiveSessionKind.audio,
        compact: true,
      ),
      onTap: onTap,
    );
  }

  String? _countryOf(Map<String, dynamic> room) {
    final host = room['host'];
    final hostMap = host is Map ? host : const <String, dynamic>{};
    for (final value in [
      room['countryName'],
      room['country'],
      room['countryCode'],
      hostMap['country'],
      hostMap['countryCode'],
    ]) {
      final text = value?.toString().trim();
      if (text != null && text.isNotEmpty && text != 'null') return text;
    }
    return null;
  }
}

class _AudioRoomCreateTile extends StatelessWidget {
  const _AudioRoomCreateTile({this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: LayoutBuilder(
        builder: (context, constraints) {
          const textBlock = 34.0;
          final circle =
              (constraints.maxHeight - textBlock).clamp(56.0, 78.0);
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: circle,
                height: circle,
                decoration: BoxDecoration(
                  color: AppLightUi.card,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppLightUi.border),
                  boxShadow: AppLightUi.cardShadow,
                ),
                child: Icon(
                  Icons.add_rounded,
                  color: AppLightUi.pink,
                  size: (circle * 0.45).clamp(28.0, 36.0),
                ),
              ),
              Spacing.v4,
              const SemiBoldText(
                text: 'Create',
                fontSize: TextStyles.k12FontSize,
                color: AppLightUi.title,
                align: TextAlign.center,
              ),
              const AppText(
                text: 'Audio Room',
                fontSize: TextStyles.k10FontSize,
                color: AppLightUi.subtitle,
                align: TextAlign.center,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AudioRoomsEmptyState extends StatelessWidget {
  const _AudioRoomsEmptyState({this.onCreate});

  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    return RoomsEmptyState(
      heroStyle: DatingEmptyHeroStyle.audio,
      title: 'No audio rooms live',
      subtitle:
          'Start a cozy room and invite someone special to hang out.',
      accentColors: const [Color(0xFFFF5C9A), Color(0xFFB14DFF)],
      ctaLabel: onCreate == null ? null : 'Create audio room',
      onCta: onCreate,
    );
  }
}
