import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../types/runtime_mode.dart';

/// Persistence layer: neutral SharedPreferences keys for flags, encrypted
/// secure storage for URLs. Key names are deliberately vague so a prefs dump
/// gives no clue about their meaning.
class StormLocker {
  StormLocker({FlutterSecureStorage? secure})
      : _secure = secure ?? const FlutterSecureStorage();

  static const String _kMode = 'sf_mode_r1';
  static const String _kCachedLink = 'sf_link_blob';
  static const String _kLinkExpires = 'sf_link_expires';
  static const String _kInviteHold = 'sf_invite_hold';
  static const String _kBellOn = 'sf_bell_on';
  static const String _kBellBlocked = 'sf_bell_blocked';
  static const String _kSpareLink = 'sf_spare_blob';

  late final SharedPreferences _prefs;
  final FlutterSecureStorage _secure;

  Future<void> warmUp() async {
    _prefs = await SharedPreferences.getInstance();
  }

  RuntimeMode readMode() => RuntimeMode.restore(_prefs.getString(_kMode));

  Future<void> writeMode(RuntimeMode mode) =>
      _prefs.setString(_kMode, mode.stash());

  Future<String?> readCachedLink() => _secure.read(key: _kCachedLink);

  Future<void> writeCachedLink(String link) =>
      _secure.write(key: _kCachedLink, value: link);

  int? readLinkTtl() => _prefs.getInt(_kLinkExpires);

  Future<void> writeLinkTtl(int unixSeconds) =>
      _prefs.setInt(_kLinkExpires, unixSeconds);

  bool isBellAllowed() => _prefs.getBool(_kBellOn) ?? false;

  Future<void> markBellAllowed(bool value) =>
      _prefs.setBool(_kBellOn, value);

  bool isBellBlockedByOs() => _prefs.getBool(_kBellBlocked) ?? false;

  Future<void> markBellBlockedByOs() =>
      _prefs.setBool(_kBellBlocked, true);

  int? readInviteHold() => _prefs.getInt(_kInviteHold);

  Future<void> writeInviteHold(int unixSeconds) =>
      _prefs.setInt(_kInviteHold, unixSeconds);

  /// Whether the bell-invite promo should still be offered before the WebView.
  bool shouldOfferInvite() {
    if (isBellAllowed()) return false;
    if (isBellBlockedByOs()) return false;
    final int? until = readInviteHold();
    if (until == null) return true;
    return _nowSeconds() >= until;
  }

  Future<void> stashSpareLink(String? link) async {
    if (link == null) {
      await _secure.delete(key: _kSpareLink);
    } else {
      await _secure.write(key: _kSpareLink, value: link);
    }
  }

  Future<String?> takeSpareLink() async {
    final String? link = await _secure.read(key: _kSpareLink);
    if (link != null) await _secure.delete(key: _kSpareLink);
    return link;
  }

  static int _nowSeconds() =>
      DateTime.now().millisecondsSinceEpoch ~/ 1000;
}
