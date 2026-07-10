import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;

import '../settings/wrapped_strings.dart';

/// HTTP client that dresses every request (and the shared WebView) in a
/// realistic device user-agent. A default Dart UA would be an instant scan
/// signal.
class MaskedHttpClient extends http.BaseClient {
  final http.Client _delegate = http.Client();
  String _uaBanner = 'Mozilla/5.0';

  String get banner => _uaBanner;

  /// Reads device info and assembles the UA. Call once in main().
  Future<void> awaken() async {
    final String chrome = _fallback(openChromeVersion(), '149.0.7801.184');
    final String webkit = _fallback(openWebkitVersion(), '537.36');
    // App identity suffix — used by the backend to segment traffic by bundle.
    const String appSuffix =
        ' appid/com.zeus.skyfirestorm appname/SkyfireStorm';

    try {
      final DeviceInfoPlugin plugin = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final AndroidDeviceInfo a = await plugin.androidInfo;
        final String tag = a.display.isNotEmpty ? a.display : a.id;
        _uaBanner = 'Mozilla/5.0 (Linux; Android ${a.version.release}; '
            '${a.brand} ${a.model} Build/$tag) '
            'AppleWebKit/$webkit (KHTML, like Gecko) '
            'Chrome/$chrome Mobile Safari/$webkit$appSuffix';
      } else if (Platform.isIOS) {
        final IosDeviceInfo i = await plugin.iosInfo;
        final String os = i.systemVersion.replaceAll('.', '_');
        _uaBanner = 'Mozilla/5.0 (iPhone; CPU iPhone OS $os like Mac OS X) '
            'AppleWebKit/$webkit (KHTML, like Gecko) '
            'Version/${i.systemVersion} Mobile/15E148 Safari/$webkit$appSuffix';
      }
    } catch (_) {
      _uaBanner = 'Mozilla/5.0 (Linux; Android 13; Pixel 7 Build/TQ3A) '
          'AppleWebKit/$webkit (KHTML, like Gecko) '
          'Chrome/$chrome Mobile Safari/$webkit$appSuffix';
    }
  }

  static String _fallback(String value, String fallback) =>
      value.isNotEmpty ? value : fallback;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.putIfAbsent('User-Agent', () => _uaBanner);
    return _delegate.send(request);
  }

  @override
  void close() => _delegate.close();
}

/// Process-wide client shared by every wire component.
final MaskedHttpClient sharedNet = MaskedHttpClient();
