import 'package:flutter/material.dart';
import 'package:qobo_one_live/constants/app_light_theme.dart';
import 'package:qobo_one_live/constants/color_constants.dart';
import 'package:qobo_one_live/utils/app_widgets/app_user_avatar.dart';
import 'package:qobo_one_live/utils/app_widgets/role_badge.dart';
import 'package:qobo_one_live/utils/geo/country_flag_utils.dart';
import 'package:qobo_one_live/utils/text_utils/app_text.dart';
import 'package:qobo_one_live/utils/text_utils/text_styles.dart';

/// Discover-style photo card, kept a little shorter than the Discover grid.
///
/// Discover compact cards use aspect ratio 0.56. Room and live lists use
/// [aspectRatio] so the same photo, badge, and identity layout fits smaller.
class ListingPhotoCard extends StatelessWidget {
  const ListingPhotoCard({
    super.key,
    required this.name,
    required     this.imageUrl,
    this.photoUrls = const [],
    this.avatarUrl,
    this.frameUrl,
    this.frameSeed,
    this.subtitle,
    this.country,
    this.role,
    this.badge,
    this.statLabel,
    this.onTap,
  });

  static const radius = 18.0;

  /// Shared by Live, audio rooms, and video rooms. Higher means a shorter box.
  static const aspectRatio = 0.98;

  /// Hide a missing or zero audience count so the pill stays quiet.
  static String? viewerStat(String? raw) {
    final text = raw?.trim();
    if (text == null || text.isEmpty || text == 'null') return null;
    final n = int.tryParse(text.replaceAll(RegExp(r'[^0-9]'), ''));
    if (n == null) return text;
    if (n <= 0) return null;
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(n >= 10000 ? 0 : 1)}K';
    return '$n';
  }

  final String name;
  final String? imageUrl;

  /// Extra profile URLs tried in order when the first one does not load.
  final List<String> photoUrls;
  final String? avatarUrl;
  final String? frameUrl;
  final String? frameSeed;
  final String? subtitle;
  final String? country;
  final String? role;
  final Widget? badge;
  final String? statLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final photos = <String>[
      for (final url in [imageUrl, avatarUrl, ...photoUrls])
        if (_usable(url) != null && !url!.trim().startsWith('assets/'))
          url.trim(),
    ];
    final location = _usable(country) ?? '';

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      clipBehavior: Clip.hardEdge,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            color: AppLightUi.cardSoft,
            borderRadius: BorderRadius.all(Radius.circular(radius)),
            border: Border.fromBorderSide(
              BorderSide(color: AppLightUi.borderStrong),
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: _CoverPhoto(
                  urls: photos,
                  name: name,
                  frameUrl: frameUrl,
                  frameSeed: frameSeed,
                ),
              ),
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 96,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Color(0x381A0B2E),
                        Color(0xC712081F),
                      ],
                      stops: [0.0, 0.45, 1.0],
                    ),
                  ),
                ),
              ),
              if (badge != null)
                Positioned(top: 6, left: 6, child: badge!),
              if (_usable(statLabel) != null)
                Positioned(
                  top: 6,
                  right: 6,
                  child: _StatPill(label: statLabel!.trim()),
                ),
              Positioned(
                left: 8,
                right: 8,
                bottom: 8,
                child: _Identity(
                  name: name,
                  avatarUrl: avatarUrl ?? imageUrl,
                  frameUrl: frameUrl,
                  frameSeed: frameSeed,
                  subtitle: subtitle,
                  country: location,
                  role: role,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String? _usable(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty || text == 'null') return null;
    return text;
  }
}

class _CoverPhoto extends StatefulWidget {
  const _CoverPhoto({
    required this.urls,
    required this.name,
    required this.frameUrl,
    required this.frameSeed,
  });

  final List<String> urls;
  final String name;
  final String? frameUrl;
  final String? frameSeed;

  @override
  State<_CoverPhoto> createState() => _CoverPhotoState();
}

class _CoverPhotoState extends State<_CoverPhoto> {
  var _index = 0;

  @override
  void didUpdateWidget(covariant _CoverPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.urls.join('|') != widget.urls.join('|')) {
      _index = 0;
    }
  }

  void _tryNext() {
    if (!mounted || _index >= widget.urls.length - 1) return;
    setState(() => _index += 1);
  }

  @override
  Widget build(BuildContext context) {
    if (_index >= widget.urls.length) return _fallback();
    final url = widget.urls[_index];
    final image = url.startsWith('http')
        ? Image.network(
            url,
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
            width: double.infinity,
            height: double.infinity,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) {
              WidgetsBinding.instance.addPostFrameCallback((_) => _tryNext());
              return _index >= widget.urls.length - 1
                  ? _fallback()
                  : const SizedBox.shrink();
            },
          )
        : Image.asset(
            url,
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
            width: double.infinity,
            height: double.infinity,
            errorBuilder: (_, __, ___) {
              WidgetsBinding.instance.addPostFrameCallback((_) => _tryNext());
              return _index >= widget.urls.length - 1
                  ? _fallback()
                  : const SizedBox.shrink();
            },
          );
    return SizedBox.expand(child: image);
  }

  Widget _fallback() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 160.0;
        final avatar = (side * 0.78).clamp(88.0, 180.0);
        return DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF4A2C6A), Color(0xFF241433), Color(0xFF120B1C)],
            ),
          ),
          child: Align(
            alignment: const Alignment(0, -0.18),
            child: AppUserAvatar(
              name: widget.name,
              frameUrl: widget.frameUrl,
              frameSeed: widget.frameSeed,
              size: avatar,
              fontSize: TextStyles.k22FontSize,
              backgroundColor: AppLightUi.pink.withValues(alpha: 0.2),
              textColor: kColorWhite,
            ),
          ),
        );
      },
    );
  }
}

class _Identity extends StatelessWidget {
  const _Identity({
    required this.name,
    required this.avatarUrl,
    required this.frameUrl,
    required this.frameSeed,
    required this.subtitle,
    required this.country,
    required this.role,
  });

  final String name;
  final String? avatarUrl;
  final String? frameUrl;
  final String? frameSeed;
  final String? subtitle;
  final String country;
  final String? role;

  @override
  Widget build(BuildContext context) {
    final line = subtitle?.trim() ?? '';
    final showSubtitle = line.isNotEmpty && line.toLowerCase() != name.toLowerCase();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            FramedUserAvatar(
              name: name,
              imageUrl: avatarUrl,
              frameUrl: frameUrl,
              frameSeed: frameSeed ?? name,
              size: 26,
              fontSize: TextStyles.k10FontSize,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  SemiBoldText(
                    text: name,
                    fontSize: TextStyles.k12FontSize,
                    color: kColorWhite,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (role != null && role!.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: RoleBadge(role: role!, compact: true),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        if (country.isNotEmpty) ...[
          const SizedBox(height: 3),
          Row(
            children: [
              _Flag(country: country),
              const SizedBox(width: 4),
              Flexible(
                child: AppText(
                  text: country,
                  fontSize: TextStyles.k10FontSize,
                  color: kColorWhite.withValues(alpha: 0.92),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ] else if (showSubtitle) ...[
          const SizedBox(height: 3),
          AppText(
            text: line,
            fontSize: TextStyles.k10FontSize,
            color: kColorWhite.withValues(alpha: 0.88),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ],
    );
  }
}

class _Flag extends StatelessWidget {
  const _Flag({required this.country});

  final String country;

  @override
  Widget build(BuildContext context) {
    final flag = CountryFlagUtils.emojiFor(country);
    if (flag == null) {
      return Icon(
        Icons.public_rounded,
        size: 12,
        color: kColorWhite.withValues(alpha: 0.9),
      );
    }
    return Text(flag, style: const TextStyle(fontSize: 12, height: 1));
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: kColorWhite.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.people_alt_rounded,
            size: 11,
            color: kColorWhite.withValues(alpha: 0.92),
          ),
          const SizedBox(width: 3),
          SemiBoldText(
            text: label,
            fontSize: TextStyles.k10FontSize,
            color: kColorWhite,
          ),
        ],
      ),
    );
  }
}
