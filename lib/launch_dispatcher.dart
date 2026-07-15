import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_assets.dart';
import 'bridge/insight.dart';
import 'overlay/bell_invite_screen.dart';
import 'overlay/portal_screen.dart';
import 'overlay/skyless_screen.dart';
import 'screens/menu_screen.dart';
import 'services/progress_service.dart';
import 'types/oracle_verdict.dart';
import 'types/runtime_mode.dart';
import 'wire/herald_relay.dart';
import 'wire/oracle_gate.dart';
import 'wire/signal_scout.dart';
import 'wire/storm_locker.dart';
import 'wire/thunder_bell.dart';

// ─────────────────────────────────────────────────────────────
// LaunchDispatcher — loading screen + gray/native decision engine
// ─────────────────────────────────────────────────────────────
// The single startup screen. Shows the branded Skyfire loading art
// (portrait or landscape) with a synced progress bar + animated
// "Loading..." caption while it resolves attribution and queries the
// gate, then routes to either the WebView (gray portal) or the native
// Zeus sky-runner game (arena / white part).
//
// First-launch UX invariant: if the device is offline on the very first
// launch, the router short-circuits into the No-Wi-Fi screen BEFORE the
// AppsFlyer SDK is initialized, so the user always sees a meaningful
// screen on frame 1.
// ─────────────────────────────────────────────────────────────

class LaunchDispatcher extends StatefulWidget {
  const LaunchDispatcher({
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
  State<LaunchDispatcher> createState() => _LaunchDispatcherState();
}

class _LaunchDispatcherState extends State<LaunchDispatcher>
    with SingleTickerProviderStateMixin {
  double _progress = 0.05;
  bool _routed = false;
  late final AnimationController _dots;
  Timer? _uxTicker;

  @override
  void initState() {
    super.initState();
    _dots = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
    Insight.screen('loading');
    widget.bell.onTokenRotated = _repostToken;
    // Gentle UX progress creep so the bar never looks frozen even if a stage
    // waits on network. Real stage-boundary bumps override the value.
    _uxTicker = Timer.periodic(const Duration(milliseconds: 220), (_) {
      if (!mounted) return;
      if (_progress < 0.95) {
        setState(() => _progress = (_progress + 0.008).clamp(0.0, 0.95));
      }
    });
    _drive();
  }

  @override
  void dispose() {
    widget.bell.onTokenRotated = null;
    _uxTicker?.cancel();
    _dots.dispose();
    super.dispose();
  }

  void _lift(double value) {
    if (!mounted) return;
    setState(() => _progress = value.clamp(_progress, 1.0));
  }

  Future<void> _drive() async {
    await widget.bell.arm();
    _lift(0.2);

    switch (widget.locker.readMode()) {
      case RuntimeMode.arena:
        await _goArena(initialLift: 0.4);
        break;
      case RuntimeMode.portal:
        await _resumePortal();
        break;
      case RuntimeMode.fresh:
        await _firstRun();
        break;
    }
  }

  Future<void> _firstRun() async {
    if (!await widget.scout.canReach()) {
      // No network on first launch — always show No-Wi-Fi so the user can
      // retry once connectivity returns.
      _toSkyless();
      return;
    }
    _lift(0.4);

    await widget.herald.kindle();
    await Future.wait<void>(<Future<void>>[
      widget.herald.awaitInstallData(),
      widget.herald.awaitDeepLink(),
    ]);
    _lift(0.7);

    final OracleVerdict verdict = await _ask();
    if (verdict.granted && verdict.hasLink) {
      await widget.locker.writeMode(RuntimeMode.portal);
      _lift(1.0);
      await _settle();
      _toPortal(verdict.portalLink!);
    } else {
      await widget.locker.writeMode(RuntimeMode.arena);
      await _goArena(initialLift: 0.85);
    }
  }

  Future<void> _resumePortal() async {
    if (!await widget.scout.canReach()) {
      _lift(1.0);
      _toSkyless();
      return;
    }
    _lift(0.4);

    // Cold-start path: the bell already captured the notification link in
    // memory (synchronously) inside arm(). Check it first — SecureStorage
    // may still be writing at this point, so we cannot rely on takeSpareLink
    // alone for the cold-start case.
    final String? coldLink = widget.bell.takeColdStartLink();
    if (coldLink != null) {
      Insight.event('route_push_link');
      _lift(1.0);
      await _settle();
      _toPortal(coldLink);
      return;
    }

    // Warm-tap / persisted link from a previous session.
    final String? pending = await widget.locker.takeSpareLink();
    if (pending != null) {
      Insight.event('route_push_link');
      _lift(1.0);
      await _settle();
      _toPortal(pending);
      return;
    }

    final String? cached = await widget.locker.readCachedLink();

    await widget.herald.kindle();
    await Future.wait<void>(<Future<void>>[
      widget.herald.awaitInstallData(seconds: 10),
      widget.herald.awaitDeepLink(),
    ]);
    _lift(0.7);

    final OracleVerdict verdict = await _ask();
    _lift(1.0);
    await _settle();

    if (verdict.granted && verdict.hasLink) {
      _toPortal(verdict.portalLink!);
    } else if (cached != null) {
      Insight.event('route_cached_link');
      _toPortal(cached);
    } else {
      _toSkyless();
    }
  }

  Future<OracleVerdict> _ask() async {
    final String locale = Platform.localeName.replaceAll('-', '_');
    final Map<String, dynamic> body = await widget.herald.composeGateBody(
      locale: locale,
      pushToken: widget.bell.token,
    );
    Insight.identify(
      body['af_id']?.toString(),
      tags: {
        'af_status': body['af_status']?.toString() ?? '',
        'media_source': body['media_source']?.toString() ?? '',
        'campaign': body['campaign']?.toString() ?? '',
        'os': body['os']?.toString() ?? '',
        'locale': body['locale']?.toString() ?? '',
      },
    );
    return widget.oracle.consult(body);
  }

  void _repostToken(String token) async {
    final String locale = Platform.localeName.replaceAll('-', '_');
    final Map<String, dynamic> body = await widget.herald.composeGateBody(
      locale: locale,
      pushToken: token,
    );
    widget.oracle.consult(body);
  }

  Future<void> _settle() =>
      Future<void>.delayed(const Duration(milliseconds: 350));

  Future<void> _goArena({required double initialLift}) async {
    Insight.tag('run_mode', 'native');
    Insight.event('route_native');
    _lift(initialLift);
    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    await ProgressService.instance.init();
    await _warmGameArt();
    _lift(1.0);
    await _settle();
    if (_routed || !mounted) return;
    _routed = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const MenuScreen()),
    );
  }

  Future<void> _warmGameArt() async {
    for (final String path in const <String>[
      AppAssets.bgPortrait,
      AppAssets.cloud,
      AppAssets.bolt,
      AppAssets.zeus,
      AppAssets.logo,
    ]) {
      if (!mounted) return;
      try {
        await precacheImage(AssetImage(path), context);
      } catch (_) {}
    }
  }

  void _toPortal(String link) {
    if (_routed || !mounted) return;
    _routed = true;
    Insight.tag('run_mode', 'web');
    Insight.event('route_web');
    if (widget.locker.shouldOfferInvite()) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => BellInviteScreen(
            locker: widget.locker,
            bell: widget.bell,
            scout: widget.scout,
            portalLink: link,
          ),
        ),
      );
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => PortalScreen(
            link: link,
            locker: widget.locker,
            bell: widget.bell,
            scout: widget.scout,
          ),
        ),
      );
    }
  }

  void _toSkyless() {
    if (_routed || !mounted) return;
    _routed = true;
    Insight.event('route_offline');
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => SkylessScreen(
          onRetryBuild: (_) => LaunchDispatcher(
            locker: widget.locker,
            scout: widget.scout,
            herald: widget.herald,
            oracle: widget.oracle,
            bell: widget.bell,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(AppColors.deepBlue),
      body: OrientationBuilder(
        builder: (context, orientation) {
          final isPortrait = orientation == Orientation.portrait;
          final frame =
              isPortrait ? AppAssets.framePortrait : AppAssets.frameLandscape;
          final size = MediaQuery.of(context).size;
          final barWidth =
              isPortrait ? size.width * 0.82 : size.width * 0.50;

          return Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(frame, fit: BoxFit.cover),
              Align(
                alignment: isPortrait
                    ? const Alignment(0, 0.72)
                    : const Alignment(0, 0.62),
                child: _LoadingContent(
                  progress: _progress,
                  dots: _dots,
                  barWidth: barWidth,
                  compact: !isPortrait,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LoadingContent extends StatelessWidget {
  const _LoadingContent({
    required this.progress,
    required this.dots,
    required this.barWidth,
    required this.compact,
  });

  final double progress;
  final AnimationController dots;
  final double barWidth;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: dots,
      builder: (context, _) {
        final percent = (progress * 100).round();
        final dotCount = (dots.value * 4).floor() % 4;
        final dotText = '.' * dotCount;

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Loading$dotText',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: compact ? 24 : 30,
                fontWeight: FontWeight.w800,
                letterSpacing: 2,
                shadows: const [
                  Shadow(color: Colors.black87, blurRadius: 6),
                ],
              ),
            ),
            SizedBox(height: compact ? 12 : 16),
            _ProgressBar(width: barWidth, progress: progress, compact: compact),
            SizedBox(height: compact ? 10 : 14),
            Text(
              '$percent%',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: const Color(AppColors.gold),
                fontSize: compact ? 22 : 26,
                fontWeight: FontWeight.w900,
                letterSpacing: 1,
                shadows: const [
                  Shadow(color: Colors.black87, blurRadius: 6),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({
    required this.width,
    required this.progress,
    required this.compact,
  });

  final double width;
  final double progress;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final height = compact ? 18.0 : 24.0;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: width,
      height: height,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xCC0B1636),
        borderRadius: BorderRadius.circular(height),
        border: Border.all(
          color: const Color(AppColors.gold),
          width: 2,
        ),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: progress.clamp(0.0, 1.0),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(height),
              gradient: const LinearGradient(
                colors: [Color(AppColors.deepGold), Color(AppColors.gold)],
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(AppColors.gold).withValues(alpha: 0.7),
                  blurRadius: 8,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
