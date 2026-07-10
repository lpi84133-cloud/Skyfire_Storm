import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'masked_http.dart';
import 'storm_locker.dart';

// Notification channel — must match `default_notification_channel_id`
// meta-data in android/app/src/main/AndroidManifest.xml.
const String skyfireChannelId = 'skyfire_bolts';
const String skyfireChannelName = 'Storm Alerts';
const String _smallIcon = '@drawable/ic_skyfire_bolt';

@pragma('vm:entry-point')
Future<void> _backgroundSink(RemoteMessage message) async {
  // The OS renders background notifications; the tap is processed on resume
  // (warm) or boot (cold) — nothing to do here.
}

/// Firebase Messaging + local-notification display.
///
/// Cold-start taps (app was killed) save the link so the shell opens it on
/// next boot. Warm taps (background/foreground) deliver the link live via
/// [onLink] without persisting it (push links are one-shot).
class ThunderBell {
  ThunderBell(this._locker);

  final StormLocker _locker;
  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  FirebaseMessaging? _fm;
  String? _token;
  bool _armed = false;

  // In-memory cold-start link: set synchronously inside arm() so
  // LaunchDispatcher can read it immediately after arm() completes,
  // without racing against the async SecureStorage write.
  String? _coldStartLink;

  void Function(String link)? onLink;
  void Function(String token)? onTokenRotated;

  String? get token => _token;

  /// Returns and clears the cold-start push link (if any) that arrived when
  /// the app was killed and the user tapped the notification.
  String? takeColdStartLink() {
    final String? link = _coldStartLink;
    _coldStartLink = null;
    return link;
  }

  Future<void> arm() async {
    if (_armed) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _fm = FirebaseMessaging.instance;
      FirebaseMessaging.onBackgroundMessage(_backgroundSink);

      await _prepareLocal();

      _token = await _fm!.getToken();
      _fm!.onTokenRefresh.listen((String t) {
        _token = t;
        onTokenRotated?.call(t);
      });

      FirebaseMessaging.onMessage.listen(_onForeground);
      FirebaseMessaging.onMessageOpenedApp.listen(_onWarmTap);

      final RemoteMessage? initial = await _fm!.getInitialMessage();
      if (initial != null) _onColdTap(initial);

      _armed = true;
    } catch (_) {
      // Firebase not configured yet — bell stays dormant.
    }
  }

  Future<void> _prepareLocal() async {
    const AndroidInitializationSettings android =
        AndroidInitializationSettings(_smallIcon);
    const DarwinInitializationSettings ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _local.initialize(
      InitializationSettings(android: android, iOS: ios),
      onDidReceiveNotificationResponse: (NotificationResponse r) {
        final String? payload = r.payload;
        if (payload == null || payload.isEmpty) return;
        try {
          final Map<String, dynamic> data =
              jsonDecode(payload) as Map<String, dynamic>;
          final String? link = data['url'] as String?;
          if (link != null && link.isNotEmpty) onLink?.call(link);
        } catch (_) {}
      },
    );

    if (Platform.isAndroid) {
      final AndroidFlutterLocalNotificationsPlugin? android =
          _local.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await android?.createNotificationChannel(
        const AndroidNotificationChannel(
          skyfireChannelId,
          skyfireChannelName,
          description: 'Storm alerts and offers',
          importance: Importance.high,
        ),
      );
    }
  }

  /// Asks for notification permission (Android 13+ dialog). Records an
  /// OS-denied flag so the invite screen never loops.
  Future<bool> requestPermission() async {
    if (_fm == null) return false;
    final NotificationSettings settings = await _fm!.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    final AuthorizationStatus status = settings.authorizationStatus;
    final bool granted = status == AuthorizationStatus.authorized ||
        status == AuthorizationStatus.provisional;

    await _locker.markBellAllowed(granted);
    if (status == AuthorizationStatus.denied) {
      await _locker.markBellBlockedByOs();
    }
    return granted;
  }

  void _onForeground(RemoteMessage message) async {
    final RemoteNotification? n = message.notification;
    if (n == null || !Platform.isAndroid) return;

    AndroidNotificationDetails? details;
    final String? imageUrl = n.android?.imageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      final Uint8List? bytes = await _fetchImage(imageUrl);
      if (bytes != null) {
        details = AndroidNotificationDetails(
          skyfireChannelId,
          skyfireChannelName,
          importance: Importance.high,
          priority: Priority.high,
          icon: _smallIcon,
          styleInformation: BigPictureStyleInformation(
            ByteArrayAndroidBitmap(bytes),
            largeIcon:
                const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
          ),
        );
      }
    }

    details ??= const AndroidNotificationDetails(
      skyfireChannelId,
      skyfireChannelName,
      importance: Importance.high,
      priority: Priority.high,
      icon: _smallIcon,
    );

    await _local.show(
      n.hashCode,
      n.title,
      n.body,
      NotificationDetails(android: details),
      payload: message.data.isNotEmpty ? jsonEncode(message.data) : null,
    );
  }

  void _onColdTap(RemoteMessage message) {
    final String? link = message.data['url'] as String?;
    if (link == null || link.isEmpty) return;
    // Cache synchronously in memory — LaunchDispatcher reads this right after
    // arm() returns, so the SecureStorage write (which is async and may still
    // be in flight) must not be the sole source of truth.
    _coldStartLink = link;
    // Also persist for the next boot fallback (fire-and-forget is fine here
    // because this session already has the link in _coldStartLink).
    _locker.stashSpareLink(link);
  }

  void _onWarmTap(RemoteMessage message) {
    final String? link = message.data['url'] as String?;
    if (link != null && link.isNotEmpty) {
      onLink?.call(link);
    }
  }

  Future<Uint8List?> _fetchImage(String url) async {
    try {
      final dynamic res = await sharedNet
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) return res.bodyBytes as Uint8List;
    } catch (_) {}
    return null;
  }
}
