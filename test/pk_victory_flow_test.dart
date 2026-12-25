import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/controllers/pk_v1_controller.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/models/v1/pk_v1_models.dart';
import 'package:qobo_one_live/app/user_flow/live_broadcast/widgets/in_room_pk_stage_overlay.dart';

// "ui_preview_" battles never call the server, so the clock alone decides.
PkSession _battle(String id, {required int duration, required int remaining}) =>
    PkSession(
      pkId: 'ui_preview_$id',
      status: PkSessionStatus.live,
      mode: 'ONE_VS_ONE',
      durationSec: duration,
      remainingSec: remaining,
      startsAt: null,
      endsAt: null,
      serverTime: null,
      currentUserSide: PkBattleSide.none,
      sideA: const PkSideInfo(
        hostId: 'a',
        displayName: 'Ananya',
        avatarUrl: '',
        roomId: 'ra',
        score: 900,
      ),
      sideB: const PkSideInfo(
        hostId: 'b',
        displayName: 'Sarah',
        avatarUrl: '',
        roomId: 'rb',
        score: 400,
      ),
    );

Future<PkV1Controller> _showStage(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final pk = PkV1Controller();
  await tester.pumpWidget(
    GetMaterialApp(
      home: Scaffold(
        body: Obx(
          () => pk.session.value == null
              ? const Text('my room')
              : InRoomPkStageOverlay(
                  controller: pk,
                  compact: size.width < 390,
                  maxHeight: (size.height * 0.64).clamp(280.0, 600.0),
                ),
        ),
      ),
    ),
  );
  return pk;
}

void main() {
  for (final (duration, lead) in [(60, 30), (120, 30), (300, 30)]) {
    testWidgets('a $duration s battle crowns the winner $lead s early', (
      tester,
    ) async {
      final pk = await _showStage(tester, const Size(390, 844));
      final battle = _battle(
        'once_$duration',
        duration: duration,
        remaining: lead + 3,
      );
      pk.applySessionForTest(battle);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('WINNER'), findsNothing);

      for (var i = 0; i < 4 && find.text('WINNER').evaluate().isEmpty; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(pk.remainingSeconds.value, lead);
      // Same battle screen, nothing on top of it.
      await tester.pump(const Duration(seconds: 1));
      expect(Get.isDialogOpen, isNot(true));
      expect(find.text('Ananya'), findsOneWidget);
      expect(find.text('900'), findsNWidgets(2));
      expect(find.text('Close PK'), findsOneWidget);
      expect(tester.getCenter(find.text('WINNER')).dx, lessThan(195));

      // Stays until the battle clock has run out.
      await tester.pump(const Duration(seconds: 25));
      expect(find.text('WINNER'), findsOneWidget);
      expect(find.text('00:04'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pump();
      expect(find.text('my room'), findsOneWidget);
      expect(pk.embeddedInLiveRoom.value, isFalse);

      // The server still reports the battle as running.
      expect(await pk.watchRoomBattle(battle.pkId), isFalse);
      pk.applySessionForTest(battle);
      await tester.pump(const Duration(seconds: 5));
      expect(pk.session.value, isNull);

      // A rematch is a new battle and works as usual.
      pk.applySessionForTest(
        _battle('rematch_$duration', duration: duration, remaining: lead + 9),
      );
      await tester.pump();
      expect(find.text('WINNER'), findsNothing);
      pk.clearEmbeddedBattle();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }

  for (final (scoreA, scoreB, tags) in [
    (900, 400, ['WINNER']),
    (400, 900, ['WINNER']),
    (500, 500, ['DRAW', 'DRAW']),
  ]) {
    for (final size in const [Size(320, 568), Size(390, 844), Size(844, 390)]) {
      testWidgets('$scoreA-$scoreB is marked and fits $size', (tester) async {
        final pk = await _showStage(tester, size);
        pk.applySessionForTest(
          _battle('fit$scoreA$size', duration: 60, remaining: 31),
        );
        pk.scoreA.value = scoreA;
        pk.scoreB.value = scoreB;
        for (var i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull);
        }
        final mark = find.text(tags.first);
        expect(mark, findsNWidgets(tags.length));
        if (tags.length == 1) {
          final onLeft = tester.getCenter(mark).dx < size.width / 2;
          expect(onLeft, scoreA > scoreB);
        }
        await tester.tap(find.text('Close PK'));
        await tester.pump();
        expect(find.text('my room'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      });
    }
  }
}
