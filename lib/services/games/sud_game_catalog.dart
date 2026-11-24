import 'dart:ui';

/// Games already purchased for this app. New console games use the same open path.
class SudGame {
  const SudGame({
    required this.id,
    required this.name,
    required this.subtitle,
    this.iconAsset = '',
    this.svgaAsset = '',
    this.mark = '',
  });

  final String id;
  final String name;
  final String subtitle;
  final String iconAsset;
  final String svgaAsset;

  /// Shown when the game has no looping animation yet.
  final String mark;

  bool get hasAnimation => svgaAsset.isNotEmpty;
}

const sudGames = <SudGame>[
  // Speed Skating and Bumper stay off the sheet until we turn them back on.
  // SudGame(
  //   id: '1468090257126719572',
  //   name: 'Speed Skating',
  //   subtitle: 'Race with everyone in this room',
  //   iconAsset: 'assets/icons/games/speed_skating.png',
  //   svgaAsset: 'assets/icons/games/speed_skating.svga',
  // ),
  // SudGame(
  //   id: '1461227817776713818',
  //   name: 'Bumper',
  //   subtitle: 'Bumper battle with this room',
  //   iconAsset: 'assets/icons/games/bumper_blaster.png',
  //   svgaAsset: 'assets/icons/games/bumper_blaster.svga',
  // ),
  SudGame(
    id: '1900379203401408513',
    name: 'Pirate Fishing',
    subtitle: 'Cast with everyone in this room',
    iconAsset: 'assets/icons/games/pirate_fishing.png',
    svgaAsset: 'assets/icons/games/pirate_fishing.svga',
  ),
  SudGame(
    id: '1900380052055908354',
    name: 'Fruit Party',
    subtitle: 'Spin with everyone in this room',
    iconAsset: 'assets/icons/games/fruit_party.png',
    svgaAsset: 'assets/icons/games/fruit_party.svga',
  ),
  SudGame(
    id: '1900379352064319489',
    name: 'Teen Patti Pro',
    subtitle: 'Play cards with this room',
    iconAsset: 'assets/icons/games/teen_patti_pro.png',
    svgaAsset: 'assets/icons/games/teen_patti_pro.svga',
  ),
];

/// SUD language tag. Hindi rooms use hi-IN. Everything else stays English.
String sudGameLanguage() {
  final locale = PlatformDispatcher.instance.locale;
  if (locale.languageCode.toLowerCase() == 'hi') return 'hi-IN';
  return 'en-US';
}
