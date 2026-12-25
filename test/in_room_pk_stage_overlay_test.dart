import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/models/v1/pk_v1_models.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/widgets/in_room_pk_stage_overlay.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/controllers/pk_v1_controller.dart';

void main() {
  // 280 is the shortest stage the audio room gives, 480 the live default.
  for (final (width, height) in [
    (320.0, 280.0),
    (360.0, 380.0),
    (390.0, 480.0),
  ]) {
    testWidgets('PK stage fits ${width.toInt()}x${height.toInt()} and the '
        'lead follows the score', (tester) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final pk = PkV1Controller()..loadUiPreview();

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, __) => GetMaterialApp(
            home: Scaffold(
              body: InRoomPkStageOverlay(
                controller: pk,
                maxHeight: height,
                compact: width < 390,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 700));
      expect(tester.takeException(), isNull);
      expect(find.text('Leading +23K'), findsOneWidget);
      expect(find.text('23K behind'), findsOneWidget);

      pk.scoreA.value = 250000;
      await tester.pump();
      expect(find.text('Leading +12K'), findsOneWidget);

      pk.scoreA.value = pk.scoreB.value;
      await tester.pump();
      expect(find.textContaining('Leading'), findsNothing);

      // The last seconds before the winner count down to that moment.
      pk.remainingSeconds.value = pk.winnerRevealLeadSec + 7;
      await tester.pump();
      expect(find.text('Winner in 7'), findsOneWidget);
      expect(tester.takeException(), isNull);

      pk.clearEmbeddedBattle();
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final (who, mine, other) in [
    ('host-a', 'Priya', 'Neha'),
    ('host-b', 'Neha', 'Priya'),
    ('viewer', null, null),
  ]) {
    testWidgets('$who: only a host opens earnings, from their own pill', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      PkSideInfo side(String id, String name) => PkSideInfo(
        hostId: id,
        displayName: name,
        avatarUrl: '',
        roomId: 'room-$id',
        score: 0,
      );
      final pk = PkV1Controller()..selfUserId = who;
      pk.applySessionForTest(
        PkSession(
          pkId: 'ui_preview_earn_$who',
          status: PkSessionStatus.live,
          mode: 'ONE_VS_ONE',
          durationSec: 120,
          remainingSec: 100,
          startsAt: null,
          endsAt: null,
          serverTime: null,
          currentUserSide: PkBattleSide.none,
          sideA: side('host-a', 'Priya'),
          sideB: side('host-b', 'Neha'),
        ),
      );
      var opened = 0;
      await tester.pumpWidget(
        GetMaterialApp(
          home: Scaffold(
            body: InRoomPkStageOverlay(
              controller: pk,
              maxHeight: 560,
              actions: PkStageActions(onEarnings: () => opened++),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text(other ?? 'Priya'), warnIfMissed: false);
      if (mine == null) {
        await tester.tap(find.text('Neha'), warnIfMissed: false);
      }
      expect(opened, 0);
      if (mine != null) {
        await tester.tap(find.text(mine));
        expect(opened, 1);
      }
      pk.clearEmbeddedBattle();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }
}
