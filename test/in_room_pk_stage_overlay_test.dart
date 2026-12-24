import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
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
}
