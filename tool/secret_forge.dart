// ignore_for_file: avoid_print
// Mirrors lib/cipher/storm_cipher.dart exactly. Run once with:
//   dart run tool/secret_forge.dart
// then paste the printed arrays into lib/settings/wrapped_strings.dart.

const String seed = 'Zg7R2mVpn_StormB0lt_x14';
const int span = 29;

List<int> weave() {
  int hash = 0x811C9DC5;
  for (final int c in seed.codeUnits) {
    hash = (hash ^ c) & 0xFFFFFFFF;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  int state = hash == 0 ? 0x9E3779B9 : hash;
  final List<int> ribbon = List<int>.filled(span, 0);
  for (int i = 0; i < span; i++) {
    state ^= (state << 13) & 0xFFFFFFFF;
    state ^= state >> 17;
    state ^= (state << 5) & 0xFFFFFFFF;
    state &= 0xFFFFFFFF;
    ribbon[i] = (state >> 16) & 0xFF;
  }
  return ribbon;
}

final List<int> ribbon = weave();

List<int> pack(String plain) {
  final List<int> bytes = plain.codeUnits;
  final List<int> out = List<int>.filled(bytes.length, 0);
  for (int i = 0; i < bytes.length; i++) {
    out[i] = (bytes[i] ^ ribbon[i % span] ^ (i & 0xFF)) & 0xFF;
  }
  return out;
}

void emit(String label, String plain) {
  if (plain.isEmpty) {
    print('// $label — (empty)');
    print('const <int>[];\n');
    return;
  }
  final List<int> packed = pack(plain);
  print('// $label  <= "$plain"');
  print('const <int>[${packed.join(', ')}],\n');
}

void main() {
  const String configEndpoint = 'https://skyfirestorm.com/config.php';
  const String gcdBase = 'https://gcdsdk.appsflyer.com/install_data/v4.0/';
  const String chromeVersion = '149.0.7801.184';
  const String webkitVersion = '537.36';
  const String attributionKey = 'RF7rW8cfBpdZwC7zPsTNvZ';
  const String messagingProject = '981598514419';

  print('=== Skyfire Storm secret_forge ===\n');
  emit('configEndpoint', configEndpoint);
  emit('gcdBase', gcdBase);
  emit('chromeVersion', chromeVersion);
  emit('webkitVersion', webkitVersion);
  emit('attributionKey', attributionKey);
  emit('messagingProject', messagingProject);
}
