import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:appsflyer_sdk/appsflyer_sdk.dart';
import 'package:flutter/foundation.dart';

import '../settings/skyfire_env.dart';
import '../settings/wrapped_strings.dart';
import 'masked_http.dart';

/// AppsFlyer attribution bridge — install conversion + deep-link click +
/// app-open, all folded into the gate request body.
///
/// Organic false-positive guard: AppsFlyer sometimes reports "Organic" on the
/// first callback for a genuinely paid install. We wait a few seconds and
/// re-query the GCD endpoint to obtain the real attribution.
class HeraldRelay {
  AppsflyerSdk? _sdk;

  Map<String, dynamic>? _installData;
  Map<String, dynamic>? _deepLinkData;
  Map<String, dynamic>? _appOpenData;

  final Completer<Map<String, dynamic>> _installReady =
      Completer<Map<String, dynamic>>();
  final Completer<void> _deepLinkReady = Completer<void>();

  bool _kindled = false;

  /// Initializes the SDK. Safe to call once.
  Future<void> kindle() async {
    if (_kindled) return;
    _kindled = true;

    final String devKey = SkyfireEnv.attributionKey;
    if (devKey.isEmpty) {
      _finalizeInstall(<String, dynamic>{});
      _finalizeDeepLink();
      return;
    }

    final AppsFlyerOptions options = AppsFlyerOptions(
      afDevKey: devKey,
      appId: SkyfireEnv.storeNumericId,
      showDebug: kDebugMode,
      timeToWaitForATTUserAuthorization: 10,
    );

    final AppsflyerSdk sdk = AppsflyerSdk(options);
    _sdk = sdk;

    sdk.onInstallConversionData((dynamic res) async {
      final Map<String, dynamic> payload = _flatten(res);
      final String? status = payload['af_status']?.toString();
      if (status == 'Organic') {
        await Future<void>.delayed(
          Duration(seconds: SkyfireEnv.organicRecheckDelay),
        );
        final Map<String, dynamic>? recheck = await _gcdRefresh();
        _installData = recheck ?? payload;
      } else {
        _installData = payload;
      }
      _finalizeInstall(_installData ?? <String, dynamic>{});
    });

    sdk.onAppOpenAttribution((dynamic res) {
      _appOpenData = _flatten(res);
    });

    sdk.onDeepLinking((DeepLinkResult result) {
      final Map<String, dynamic>? click = result.deepLink?.clickEvent;
      if (click != null) {
        _deepLinkData = Map<String, dynamic>.from(click);
      }
      _finalizeDeepLink();
    });

    try {
      await sdk.initSdk(
        registerConversionDataCallback: true,
        registerOnAppOpenAttributionCallback: true,
        registerOnDeepLinkingCallback: true,
      );
    } catch (_) {
      _finalizeInstall(<String, dynamic>{});
      _finalizeDeepLink();
    }
  }

  Future<Map<String, dynamic>> awaitInstallData({int seconds = 30}) {
    return _installReady.future.timeout(
      Duration(seconds: seconds),
      onTimeout: () => <String, dynamic>{},
    );
  }

  Future<void> awaitDeepLink() {
    return _deepLinkReady.future
        .timeout(const Duration(seconds: 5), onTimeout: () {});
  }

  Future<String?> identifier() async {
    if (_sdk == null) return null;
    try {
      return await _sdk!.getAppsFlyerUID();
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> composeGateBody({
    required String locale,
    String? pushToken,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{};

    if (_installData != null) body.addAll(_installData!);
    _deepLinkData?.forEach((String k, dynamic v) => body.putIfAbsent(k, () => v));
    _appOpenData?.forEach((String k, dynamic v) => body.putIfAbsent(k, () => v));

    body['af_id'] = await identifier() ?? '';
    body['bundle_id'] = SkyfireEnv.packageId;
    body['os'] = Platform.isAndroid ? 'Android' : 'iOS';
    body['store_id'] = SkyfireEnv.marketId;
    body['locale'] = locale;

    if (pushToken != null && pushToken.isNotEmpty) {
      body['push_token'] = pushToken;
    }
    final String project = SkyfireEnv.messagingProject;
    if (project.isNotEmpty) {
      body['firebase_project_id'] = project;
    }

    if (kDebugMode) {
      debugPrint('[HeraldRelay] gate body: ${jsonEncode(body)}');
    }
    return body;
  }

  Future<Map<String, dynamic>?> _gcdRefresh() async {
    try {
      final String? deviceId = await identifier();
      if (deviceId == null) return null;
      final String appId =
          Platform.isIOS ? SkyfireEnv.storeNumericId : SkyfireEnv.packageId;
      final String url = openGcdUrl(appId, deviceId);
      if (url.isEmpty) return null;

      final dynamic response = await sharedNet.get(
        Uri.parse(url),
        headers: <String, String>{
          'authorization': 'Bearer ${SkyfireEnv.attributionKey}',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  void _finalizeInstall(Map<String, dynamic> data) {
    if (!_installReady.isCompleted) _installReady.complete(data);
  }

  void _finalizeDeepLink() {
    if (!_deepLinkReady.isCompleted) _deepLinkReady.complete();
  }

  static Map<String, dynamic> _flatten(dynamic res) {
    if (res is! Map) return <String, dynamic>{};
    final dynamic inner = res['payload'] ?? res['data'] ?? res;
    if (inner is Map) {
      return inner.map((dynamic k, dynamic v) => MapEntry<String, dynamic>(
            k.toString(),
            v,
          ));
    }
    return <String, dynamic>{};
  }
}
