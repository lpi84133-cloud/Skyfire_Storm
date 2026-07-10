import 'dart:convert';

import '../settings/skyfire_env.dart';
import '../types/oracle_verdict.dart';
import 'masked_http.dart';
import 'storm_locker.dart';

/// Posts the attribution body to the config gate and reads the verdict.
/// On a granted reply the portal link + ttl are cached so returning launches
/// can fall back to it if the network later fails.
class OracleGate {
  OracleGate(this._locker);

  final StormLocker _locker;

  Future<OracleVerdict> consult(Map<String, dynamic> body) async {
    final String endpoint = SkyfireEnv.gateEndpoint;
    if (endpoint.isEmpty) {
      return OracleVerdict.reject('no-endpoint');
    }

    try {
      final dynamic response = await sharedNet
          .post(
            Uri.parse(endpoint),
            headers: <String, String>{'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        return OracleVerdict.reject('http-${response.statusCode}');
      }

      final Map<String, dynamic> map =
          jsonDecode(response.body) as Map<String, dynamic>;
      final OracleVerdict verdict = OracleVerdict.parse(map);

      if (verdict.granted && verdict.hasLink) {
        await _locker.writeCachedLink(verdict.portalLink!);
        if (verdict.livesUntil != null) {
          await _locker.writeLinkTtl(verdict.livesUntil!);
        }
      }
      return verdict;
    } catch (e) {
      return OracleVerdict.reject(e.toString());
    }
  }

  Future<String?> cachedLink() => _locker.readCachedLink();
}
