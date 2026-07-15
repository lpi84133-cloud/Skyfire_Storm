import 'package:clarity_flutter/clarity_flutter.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_assets.dart';
import 'bridge/insight.dart';
import 'launch_dispatcher.dart';
import 'wire/herald_relay.dart';
import 'wire/masked_http.dart';
import 'wire/oracle_gate.dart';
import 'wire/signal_scout.dart';
import 'wire/storm_locker.dart';
import 'wire/thunder_bell.dart';

// ─────────────────────────────────────────────────────────────
// main.dart — bootstrap for the Skyfire Storm shell + game
// ─────────────────────────────────────────────────────────────
// Wiring order:
//   1. WidgetsFlutterBinding — required before any plugin call.
//   2. Firebase + AppCheck   — wrapped in try/catch. Failure here must
//      never block startup — the shell simply routes to the native game.
//   3. Orientation whitelist — all four so the loading + WebView rotate
//      freely. The native arena re-locks to portrait inside the
//      LaunchDispatcher after picking arena mode.
//   4. Status bar transparent + light icons — loading art is edge-to-edge.
//   5. sharedNet.awaken() — builds the forged device UA used by both the
//      HTTP wire components and the WebView.
//   6. StormLocker.warmUp() — loads SharedPreferences into memory so the
//      first frame of the dispatcher can decide the route synchronously.
// ─────────────────────────────────────────────────────────────

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp();
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
    );
  } catch (_) {}

  await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));

  await sharedNet.awaken();

  final StormLocker locker = StormLocker();
  await locker.warmUp();

  final SignalScout scout = SignalScout();
  final HeraldRelay herald = HeraldRelay();
  final OracleGate oracle = OracleGate(locker);
  final ThunderBell bell = ThunderBell(locker);

  runApp(ClarityWidget(
    clarityConfig: Insight.config,
    app: SkyfireStormApp(
      locker: locker,
      scout: scout,
      herald: herald,
      oracle: oracle,
      bell: bell,
    ),
  ));
}

class SkyfireStormApp extends StatelessWidget {
  const SkyfireStormApp({
    super.key,
    required this.locker,
    required this.scout,
    required this.herald,
    required this.oracle,
    required this.bell,
  });

  final StormLocker locker;
  final SignalScout scout;
  final HeraldRelay herald;
  final OracleGate oracle;
  final ThunderBell bell;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Skyfire Storm',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'sans-serif',
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(AppColors.skyBlue),
          brightness: Brightness.dark,
        ),
      ),
      home: LaunchDispatcher(
        locker: locker,
        scout: scout,
        herald: herald,
        oracle: oracle,
        bell: bell,
      ),
    );
  }
}
