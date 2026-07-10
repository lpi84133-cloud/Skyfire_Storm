import '../cipher/storm_cipher.dart';

// ─────────────────────────────────────────────────────────────
// Wrapped strings — endpoints & credentials at rest
// ─────────────────────────────────────────────────────────────
// Values below are produced by `dart run tool/secret_forge.dart` and
// unwrapped lazily by the cipher on first read. Plaintext must NEVER
// appear as a string literal in this file — that would defeat the entire
// point of the obfuscator.
// ─────────────────────────────────────────────────────────────

/// Config gate endpoint. Decides web (gray) vs native (game).
const List<int> _configEndpoint = <int>[213, 53, 89, 130, 192, 22, 82, 168, 66, 183, 112, 126, 98, 102, 104, 236, 175, 166, 152, 122, 213, 155, 225, 158, 144, 110, 145, 91, 64, 201, 57, 30, 161, 254, 123];

/// GCD base URL for the AppsFlyer organic-retry attribution refresh.
const List<int> _gcdBase = <int>[213, 53, 89, 130, 192, 22, 82, 168, 86, 191, 109, 107, 111, 127, 35, 254, 171, 185, 153, 113, 151, 129, 235, 129, 145, 110, 145, 88, 9, 201, 48, 67, 165, 247, 103, 52, 251, 120, 146, 80, 90, 1, 69, 28, 146, 214, 217];

/// Chrome build fragment for the forged device UA.
const List<int> _chromeVersion = <int>[140, 117, 20, 220, 131, 2, 74, 191, 1, 237, 39, 41, 51, 32];

/// WebKit fragment for the forged device UA.
const List<int> _webkitVersion = <int>[136, 114, 26, 220, 128, 26];

/// AppsFlyer Dev Key.
const List<int> _attributionKey = <int>[239, 7, 26, 128, 228, 20, 30, 225, 115, 172, 109, 66, 124, 87, 58, 229, 139, 186, 190, 89, 141, 162];

/// Firebase project number / sender id.
const List<int> _messagingProject = <int>[132, 121, 28, 199, 138, 20, 72, 182, 5, 232, 56, 33];

String openConfigEndpoint() => unwrap(_configEndpoint);
String openAttributionKey() => unwrap(_attributionKey);
String openMessagingProject() => unwrap(_messagingProject);
String openChromeVersion() => unwrap(_chromeVersion);
String openWebkitVersion() => unwrap(_webkitVersion);

/// Builds the GCD retry URL for the given identifiers, or "" when the base is
/// not yet packed (in which case callers must treat GCD retry as unavailable).
String openGcdUrl(String appId, String deviceId) {
  final String base = unwrap(_gcdBase);
  if (base.isEmpty) return '';
  return '$base$appId?devkey=${openAttributionKey()}&device_id=$deviceId';
}
