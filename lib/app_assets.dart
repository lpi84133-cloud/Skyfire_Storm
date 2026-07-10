/// Central place for all asset paths used across the game and the shell.
class AppAssets {
  static const bgPortrait = 'assets/bg.webp';
  static const bgLandscape = 'assets/bg21.webp';
  static const cloud = 'assets/cloud.webp';
  static const bolt = 'assets/light.webp';
  static const zeus = 'assets/zeusHero.webp';
  static const logo = 'assets/logo.webp';
  static const icon = 'assets/icon.png';
  static const framePortrait = 'assets/frame_portrait.webp';
  static const frameLandscape = 'assets/frame_landscape.webp';

  // Gray-flow overlay art (unique folder for fingerprint diversification).
  static const portraitBell = 'assets/skyfire_gray_kit/portrait_bell.webp';
  static const landscapeBell = 'assets/skyfire_gray_kit/landscape_bell.webp';
  static const portraitSkyless = 'assets/skyfire_gray_kit/portrait_skyless.webp';
  static const landscapeSkyless =
      'assets/skyfire_gray_kit/landscape_skyless.webp';
}

/// Shared palette so every screen keeps the same blue/gold Olympus look.
class AppColors {
  static const gold = 0xFFF6C445;
  static const deepGold = 0xFFB8801E;
  static const skyBlue = 0xFF3E63C4;
  static const deepBlue = 0xFF12224F;
  static const nightBlue = 0xFF0B1636;
}
