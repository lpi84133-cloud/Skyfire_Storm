import 'dart:typed_data';

// ─────────────────────────────────────────────────────────────
// StormCipher — keystream obfuscator for sensitive strings
// ─────────────────────────────────────────────────────────────
// Sensitive strings live as encoded byte lists (see settings/wrapped_strings.dart)
// so a plain `strings` dump of the APK never reveals endpoints or dev keys.
//
// Scheme:
//   * FNV-1a 32-bit hash over a project-unique seed phrase.
//   * The hash drives an xorshift32 PRNG producing `_ribbonSpan` keystream bytes.
//   * Each output byte = source ^ ribbon[i % span] ^ (i & 0xFF).
// Symmetric — the same routine encodes (in tool/secret_forge.dart) and decodes.
//
// Fingerprint isolation (mandatory per project):
//   * `_lightningSeed` must differ from every prior project.
//   * `_ribbonSpan` must differ from every prior project (16..48).
// ─────────────────────────────────────────────────────────────

const String _lightningSeed = 'Zg7R2mVpn_StormB0lt_x14';
const int _ribbonSpan = 29;

Uint8List _weaveRibbon() {
  int hash = 0x811C9DC5;
  for (final int c in _lightningSeed.codeUnits) {
    hash = (hash ^ c) & 0xFFFFFFFF;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  int state = hash == 0 ? 0x9E3779B9 : hash;
  final Uint8List ribbon = Uint8List(_ribbonSpan);
  for (int i = 0; i < _ribbonSpan; i++) {
    state ^= (state << 13) & 0xFFFFFFFF;
    state ^= state >> 17;
    state ^= (state << 5) & 0xFFFFFFFF;
    state &= 0xFFFFFFFF;
    ribbon[i] = (state >> 16) & 0xFF;
  }
  return ribbon;
}

final Uint8List _ribbon = _weaveRibbon();

/// Decodes a byte list produced by `tool/secret_forge.dart` back into a string.
/// An empty input yields "" — the graceful path when credentials are not yet
/// packed (config gate then silently falls back to the native experience).
String unwrap(List<int> packed) {
  if (packed.isEmpty) return '';
  final Uint8List out = Uint8List(packed.length);
  for (int i = 0; i < packed.length; i++) {
    out[i] = (packed[i] ^ _ribbon[i % _ribbonSpan] ^ (i & 0xFF)) & 0xFF;
  }
  return String.fromCharCodes(out);
}
