import 'legal_map.dart';
import 'wrapped_strings.dart';

/// Single access point for app-wide constants used across the shell.
///
/// Identity values are plain; endpoints/credentials resolve lazily
/// through the cipher so plaintext never lands in the binary.
class SkyfireEnv {
  SkyfireEnv._();

  // Identity — must match android/app/build.gradle.kts + google-services.json.
  static const String packageId = 'com.zeus.skyfirestorm';
  static const String marketId = 'com.zeus.skyfirestorm';
  static const String displayName = 'Skyfire Storm';

  // iOS App Store numeric id (unused on Android).
  static const String storeNumericId = '';

  // Resolved endpoints / credentials (empty → app degrades to native game).
  static String get gateEndpoint => openConfigEndpoint();
  static String get attributionKey => openAttributionKey();
  static String get messagingProject => openMessagingProject();

  // Public links.
  static const String privacyUrl = privacyBook;
  static const String helpUrl = helpDesk;
  static const String homeUrl = siteHome;

  // Re-prompt the push invite this many seconds after a Skip (3 days).
  static const int pushInviteCooldown = 3 * 24 * 60 * 60;

  // Delay before retrying AppsFlyer attribution via GCD when the first
  // callback reports a possibly-false Organic status.
  static const int organicRecheckDelay = 5;
}
