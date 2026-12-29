import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:qobo_one_live/constants/image_constants.dart';
import 'package:qobo_one_live/utils/ui_utils/gift_celebration_overlay.dart';
import 'package:qobo_one_live/utils/ui_utils/gift_media_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(Get.reset);

  test('love_gif.gif asset exists and is a real GIF', () {
    final file = File('assets/gif/love_gif.gif');
    expect(file.existsSync(), isTrue, reason: 'assets/gif/love_gif.gif missing');

    final header = file.openSync().readSync(6);
    final signature = String.fromCharCodes(header);
    expect(
      signature == 'GIF89a' || signature == 'GIF87a',
      isTrue,
      reason: 'love_gif.gif must be a GIF file, got header: $signature',
    );
  });

  test('image constant points at love_gif.gif', () {
    expect(kGifLoveGift, 'assets/gif/love_gif.gif');
    expect(GiftCelebrationOverlay.loveGiftAsset, kGifLoveGift);
  });

  testWidgets(
    'GiftCelebrationOverlay shows celebration without success label',
    (tester) async {
      await tester.pumpWidget(
        GetMaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () {
                    GiftCelebrationOverlay.show(
                      giftName: 'Fireworks',
                      gifAsset: GiftCelebrationOverlay.loveGiftAsset,
                    );
                  },
                  child: const Text('Send'),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Send'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.textContaining('sent successfully'), findsNothing);
      // Dialog route may host Image or a loading/fallback celebration card.
      expect(find.byType(Image).evaluate().isNotEmpty || find.text('Fireworks').evaluate().isNotEmpty, isTrue);

      // Celebration auto-dismisses after duration (~5.2s).
      await tester.pump(const Duration(milliseconds: 5600));
      await tester.pump();
      expect(find.textContaining('sent successfully'), findsNothing);
    },
  );

  testWidgets('fast Lucky taps do not restart the clip for viewers', (
    tester,
  ) async {
    String label(String clip, {bool lucky = true}) =>
        GiftMediaUtils.buildChatLabel(
          giftName: 'Hookah',
          giftIcon: '🎁',
          animationUrl: 'https://x.test/$clip.svga',
          soundUrl: '',
          displayOnly: lucky,
        );
    final view = find.byWidgetPredicate(
      (w) => w.runtimeType.toString() == '_GiftCelebrationView',
    );
    Future<State> play(String message) async {
      GiftMediaUtils.showCelebrationFromChatLabel(message);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      return tester.state(view);
    }

    await tester.pumpWidget(const GetMaterialApp(home: Scaffold()));
    final first = await play(label('a'));
    expect(await play(label('a')), same(first));
    // Another Lucky gift still takes over at once.
    final second = await play(label('b'));
    expect(second, isNot(same(first)));
    // Ordinary gifts replay as before.
    final normal = await play(label('b', lucky: false));
    expect(normal, isNot(same(second)));

    GiftCelebrationOverlay.dismiss();
    await tester.pumpAndSettle();
    expect(GiftCelebrationOverlay.isPlaying('https://x.test/b.svga'), isFalse);
    // After it ended, the same clip plays again.
    await play(label('b'));
    expect(view, findsOneWidget);
    GiftCelebrationOverlay.dismiss();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 70));
  });
}
