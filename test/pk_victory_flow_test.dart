import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/controllers/pk_v1_controller.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/models/v1/pk_v1_models.dart';
import 'package:qobo_one_live/app/user_flow/pk_battle/widgets/pk_winner_celebration_overlay.dart';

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

Future<void> _pumpApp(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const GetMaterialApp(home: Scaffold()));
}

void main() {
  for (final (duration, lead) in [(60, 30), (120, 30), (300, 30)]) {
    testWidgets('a $duration s battle shows victory once, $lead s early', (
      tester,
    ) async {
      await _pumpApp(tester, const Size(390, 844));
      final pk = PkV1Controller();
      final battle = _battle(
        'once_$duration',
        duration: duration,
        remaining: lead + 3,
      );
      pk.applySessionForTest(battle);

      await tester.pump(const Duration(seconds: 1));
      expect(pk.remainingSeconds.value, greaterThan(lead));
      expect(PkWinnerCelebrationOverlay.isShowing, isFalse);

      for (var i = 0; i < 4 && !PkWinnerCelebrationOverlay.isShowing; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(PkWinnerCelebrationOverlay.isShowing, isTrue);
      expect(pk.remainingSeconds.value, lead);
      await tester.pump(); // the animation clock starts on this frame
      await tester.pump(const Duration(milliseconds: 3300));
      expect(find.text('Ananya'), findsOneWidget);
      expect(find.text('900'), findsOneWidget);

      // Stays until the battle clock would have run out.
      await tester.pump(const Duration(seconds: 25));
      expect(PkWinnerCelebrationOverlay.isShowing, isTrue);
      await tester.pump(const Duration(seconds: 2));
      expect(PkWinnerCelebrationOverlay.isShowing, isFalse);
      expect(pk.embeddedInLiveRoom.value, isFalse);

      // The server still reports the battle as running.
      expect(await pk.watchRoomBattle(battle.pkId), isFalse);
      pk.applySessionForTest(battle);
      await tester.pump(const Duration(seconds: 5));
      expect(pk.session.value, isNull);
      expect(PkWinnerCelebrationOverlay.isShowing, isFalse);

      // A rematch is a new battle and works as usual.
      pk.applySessionForTest(
        _battle('rematch_$duration', duration: duration, remaining: lead + 9),
      );
      expect(pk.session.value, isNotNull);
      pk.clearEmbeddedBattle();
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final side in [PkBattleSide.a, PkBattleSide.b, PkBattleSide.tie]) {
    for (final size in const [Size(320, 568), Size(390, 844), Size(844, 390)]) {
      testWidgets('the ${side.name} result fits $size', (tester) async {
        await _pumpApp(tester, size);
        final session = _battle('fit', duration: 60, remaining: 30);
        var finished = false;
        PkWinnerCelebrationOverlay.show(
          result: PkResult(
            pkId: 'fit',
            status: PkSessionStatus.ended,
            winnerSide: side,
            winnerId: '',
            scoreA: 12345678,
            scoreB: 12345000,
            durationSec: 60,
          ),
          session: session,
          topSupporters: const [
            PkAudienceMember(
              userId: '1',
              displayName: 'A supporter with a very long name',
              avatarUrl: '',
            ),
            PkAudienceMember(userId: '2', displayName: 'Meera', avatarUrl: ''),
            PkAudienceMember(userId: '3', displayName: 'Kabir', avatarUrl: ''),
          ],
          onFinished: () => finished = true,
        );
        for (var i = 0; i < 66; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull);
        }
        expect(
          find.text('Top supporters'),
          side == PkBattleSide.tie ? findsNothing : findsOneWidget,
        );
        expect(finished, isFalse);
        await tester.pump(PkWinnerCelebrationOverlay.minHold);
        await tester.pump(const Duration(seconds: 1));
        expect(finished, isTrue);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
