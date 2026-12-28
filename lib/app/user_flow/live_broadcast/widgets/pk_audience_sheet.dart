import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/controllers/pk_v1_controller.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/models/v1/pk_v1_models.dart';
import 'package:qobo_one_live/utils/app_widgets/app_user_avatar.dart';
import 'package:qobo_one_live/utils/zego_live_id_utils.dart';

import '../controllers/live_broadcast_controller.dart';
import 'pk_arena_effects.dart';

typedef PkPerson = ({PkAudienceMember member, PkBattleSide side});

/// Everyone watching both teams: gifters first, biggest first, nobody twice.
List<PkPerson> pkAudienceOf(PkV1Controller pk) {
  final seen = <String>{};
  // A gifter who left is no viewer any more. Only known with both lists.
  final watching = {
    for (final m in pk.sideAAudience.followedBy(pk.sideBAudience))
      ZegoLiveIdUtils.sanitizeUserId(m.userId),
  };
  final known = pk.sideAAudience.isNotEmpty && pk.sideBAudience.isNotEmpty;
  final fans = <PkPerson>[
    for (final m in pk.sideATopContributors) (member: m, side: PkBattleSide.a),
    for (final m in pk.sideBTopContributors) (member: m, side: PkBattleSide.b),
  ]..sort((x, y) => y.member.points.compareTo(x.member.points));
  if (known) {
    fans.removeWhere(
      (p) => !watching.contains(ZegoLiveIdUtils.sanitizeUserId(p.member.userId)),
    );
  }
  return [
    for (final p in [
      ...fans,
      for (final m in pk.sideAAudience) (member: m, side: PkBattleSide.a),
      for (final m in pk.sideBAudience) (member: m, side: PkBattleSide.b),
    ])
      if (seen.add(ZegoLiveIdUtils.sanitizeUserId(p.member.userId))) p,
  ];
}

/// The full audience behind the strip's "More" button.
class PkAudienceSheet extends StatelessWidget {
  const PkAudienceSheet({super.key, required this.controller});

  final PkV1Controller controller;

  static void open(PkV1Controller controller) {
    if (Get.isBottomSheetOpen == true) return;
    Get.bottomSheet<void>(
      PkAudienceSheet(controller: controller),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.6),
    );
  }

  void _openProfile(PkAudienceMember m) {
    if (!Get.isRegistered<LiveBroadcastController>()) return;
    final live = Get.find<LiveBroadcastController>();
    live.openViewerProfile({
      'id': m.userId,
      'targetId': ZegoLiveIdUtils.toApiUserId(m.userId),
      'name': m.displayName,
      'avatarUrl': m.avatarUrl,
      if (m.frameUrl.isNotEmpty) 'avatarFrameUrl': m.frameUrl,
      'isHost': false,
      'isCurrentUser': m.userId == controller.selfUserId,
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.6,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2B0F52), Color(0xFF140728)],
        ),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Obx(() {
          final people = pkAudienceOf(controller);
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Live audience (${people.length})',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 8),
              if (people.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(28),
                  child: Text(
                    'No one is watching yet.',
                    style: TextStyle(color: Colors.white70),
                  ),
                )
              else
                Flexible(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final side in [PkBattleSide.a, PkBattleSide.b])
                        Expanded(
                          child: _team(side, [
                            for (final p in people)
                              if (p.side == side) p.member,
                          ]),
                        ),
                    ],
                  ),
                ),
            ],
          );
        }),
      ),
    );
  }

  /// Team A on the left, Team B on the right, each scrolling on its own.
  Widget _team(PkBattleSide side, List<PkAudienceMember> members) {
    final isB = side == PkBattleSide.b;
    final color = isB ? PkArenaColors.sideB : PkArenaColors.sideA;
    return Padding(
      padding: EdgeInsets.fromLTRB(isB ? 4 : 12, 0, isB ? 12 : 4, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: double.infinity,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color),
            ),
            child: Text(
              '${isB ? 'Team B' : 'Team A'} · ${members.length}',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
          if (members.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'No viewers yet',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(vertical: 6),
                itemCount: members.length,
                itemBuilder: (_, i) => _row(members[i]),
              ),
            ),
        ],
      ),
    );
  }

  Widget _row(PkAudienceMember m) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openProfile(m),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
          child: Row(
            children: [
              AppUserAvatar(
                name: m.displayName,
                imageUrl: m.avatarUrl,
                size: 38,
                showFrame: false,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                      ),
                    ),
                    if (m.points > 0)
                      Text(
                        '${m.points} coins sent',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: PkArenaColors.gold,
                          fontSize: 11.5,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
