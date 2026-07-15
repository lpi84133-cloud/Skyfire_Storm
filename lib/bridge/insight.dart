import 'package:clarity_flutter/clarity_flutter.dart';
import '../env/insight_env.dart';

/// Crash-safe facade over Microsoft Clarity. Session replay captures the
/// native Flutter surface; these calls add funnel signals that answer
/// "where did the user drop off?". A Clarity failure must never bubble
/// into the gray flow or crash the white (game) part.
class Insight {
  const Insight._();

  static ClarityConfig get config => ClarityConfig(
        projectId: kClarityProjectId,
        logLevel: LogLevel.None,
      );

  /// Group the session by AppsFlyer id + attach attribution tags.
  /// No-op on empty/null id so a missing af_id never wipes a good user id.
  static void identify(String? aid, {Map<String, String> tags = const {}}) {
    if (aid != null && aid.isNotEmpty) {
      _guard(() => Clarity.setCustomUserId(_clip(aid, 255)));
      tag('aid', aid);
    }
    tags.forEach(tag);
  }

  /// Sets current screen label + emits a stable per-screen event.
  /// Mirrors the name into `last_screen` tag so the dashboard can slice
  /// sessions by the screen where the user dropped off.
  static void screen(String name) {
    _guard(() {
      Clarity.setCurrentScreenName(_clip(name, 255));
      Clarity.setCustomTag('last_screen', _clip(name, 255));
    });
    event('screen_$name');
  }

  /// Sets the current screen label + last_screen tag (no event).
  static void screenName(String name) => _guard(() {
        Clarity.setCurrentScreenName(_clip(name, 255));
        Clarity.setCustomTag('last_screen', _clip(name, 255));
      });

  static void event(String name) =>
      _guard(() => Clarity.sendCustomEvent(_clip(name, 254)));

  static void tag(String key, String value) {
    if (value.isEmpty) return;
    _guard(() => Clarity.setCustomTag(key, _clip(value, 255)));
  }

  static String _clip(String v, int max) =>
      v.length <= max ? v : v.substring(0, max);

  static void _guard(void Function() body) {
    try {
      body();
    } catch (_) {}
  }
}
