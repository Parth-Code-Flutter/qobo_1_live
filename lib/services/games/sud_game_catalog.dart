import 'dart:ui';

/// Games already purchased for this app. New console games use the same open path.
class SudGame {
  const SudGame({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.iconAsset,
    required this.svgaAsset,
  });

  final String id;
  final String name;
  final String subtitle;
  final String iconAsset;
  final String svgaAsset;
}

const sudGames = <SudGame>[
  SudGame(
    id: '1468090257126719572',
    name: 'Speed Skating',
    subtitle: 'Race with everyone in this room',
    iconAsset: 'assets/icons/games/speed_skating.png',
    svgaAsset: 'assets/icons/games/speed_skating.svga',
  ),
  SudGame(
    id: '1461227817776713818',
    name: 'Bumper',
    subtitle: 'Bumper battle with this room',
    iconAsset: 'assets/icons/games/bumper_blaster.png',
    svgaAsset: 'assets/icons/games/bumper_blaster.svga',
  ),
];

/// SUD language tag. Hindi rooms use hi-IN. Everything else stays English.
String sudGameLanguage() {
  final locale = PlatformDispatcher.instance.locale;
  if (locale.languageCode.toLowerCase() == 'hi') return 'hi-IN';
  return 'en-US';
}
