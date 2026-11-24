import 'dart:io';

import 'package:flutter_svga/flutter_svga.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qobo_one_live/services/games/sud_game_catalog.dart';
import 'package:qobo_one_live/utils/app_widgets/dock_svga_icon.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('lucky and emoji dock clips decode and loop', () async {
    for (final path in [
      DockSvgaIcon.lucky,
      DockSvgaIcon.emoji,
      DockSvgaIcon.games,
      ...sudGames
          .where((game) => game.hasAnimation)
          .map((game) => game.svgaAsset),
    ]) {
      final bytes = File(path).readAsBytesSync();
      final movie = await SVGAParser.shared.decodeFromBuffer(bytes);

      expect(movie.params.frames, greaterThan(8));
      expect(movie.sprites, isNotEmpty);
      for (final sprite in movie.sprites) {
        expect(sprite.frames.length, movie.params.frames);
        expect(movie.bitmapCache.containsKey(sprite.imageKey), isTrue);
      }
      movie.dispose();
    }
  });
}
