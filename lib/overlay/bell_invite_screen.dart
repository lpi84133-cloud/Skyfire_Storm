import 'package:flutter/material.dart';

import '../app_assets.dart';
import '../bridge/insight.dart';
import '../settings/skyfire_env.dart';
import '../wire/signal_scout.dart';
import '../wire/storm_locker.dart';
import '../wire/thunder_bell.dart';
import 'bolt_pill_button.dart';
import 'portal_screen.dart';

/// One-shot push opt-in shown before the WebView (gray mode). Accept triggers
/// the OS permission dialog; Skip arms a cooldown. Either way the user then
/// continues into the content.
///
/// No SafeArea in landscape — the notch offset would push the buttons off
/// horizontal centre. The bg artwork already reserves margin for cutouts.
class BellInviteScreen extends StatefulWidget {
  const BellInviteScreen({
    super.key,
    required this.locker,
    required this.bell,
    required this.scout,
    required this.portalLink,
  });

  final StormLocker locker;
  final ThunderBell bell;
  final SignalScout scout;
  final String portalLink;

  @override
  State<BellInviteScreen> createState() => _BellInviteScreenState();
}

class _BellInviteScreenState extends State<BellInviteScreen> {
  @override
  void initState() {
    super.initState();
    Insight.screen('push_invite');
  }

  Future<void> _accept(BuildContext context) async {
    Insight.event('push_invite_accept');
    final bool granted = await widget.bell.requestPermission();
    Insight.tag('notif_permission', granted ? 'granted' : 'denied');
    Insight.event(granted ? 'push_granted' : 'push_denied');
    if (!granted) {
      await widget.locker.writeInviteHold(_holdUntil());
    }
    if (context.mounted) _forward(context);
  }

  Future<void> _skip(BuildContext context) async {
    Insight.event('push_invite_skip');
    Insight.tag('notif_permission', 'skipped');
    await widget.locker.writeInviteHold(_holdUntil());
    if (context.mounted) _forward(context);
  }

  int _holdUntil() =>
      DateTime.now().millisecondsSinceEpoch ~/ 1000 +
      SkyfireEnv.pushInviteCooldown;

  void _forward(BuildContext context) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => PortalScreen(
          link: widget.portalLink,
          locker: widget.locker,
          bell: widget.bell,
          scout: widget.scout,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.of(context).size;
    final bool landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final String bg =
        landscape ? AppAssets.landscapeBell : AppAssets.portraitBell;

    // Portrait: buttons stacked vertically.
    // Landscape: buttons side by side — NO SafeArea so the notch doesn't
    // offset horizontal centering. Both buttons identical width.
    final Widget actions = landscape
        ? Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              BoltPillButton(
                label: 'Accept',
                compact: true,
                width: size.width * 0.28,
                onTap: () => _accept(context),
              ),
              const SizedBox(width: 14),
              MutedTextButton(
                label: 'Skip',
                compact: true,
                width: size.width * 0.28,
                onTap: () => _skip(context),
              ),
            ],
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              BoltPillButton(
                label: 'Accept',
                compact: false,
                width: size.width * 0.7,
                onTap: () => _accept(context),
              ),
              const SizedBox(height: 14),
              MutedTextButton(
                label: 'Skip',
                compact: false,
                width: size.width * 0.7,
                onTap: () => _skip(context),
              ),
            ],
          );

    return Scaffold(
      backgroundColor: const Color(AppColors.deepBlue),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(
            bg,
            fit: BoxFit.cover,
            width: size.width,
            height: size.height,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.center,
                end: Alignment.bottomCenter,
                colors: <Color>[Colors.transparent, Color(0x88000000)],
              ),
            ),
          ),
          // No MediaQuery.of(context).padding / SafeArea — intentional.
          // In landscape the notch safe-area would shift the horizontal
          // midpoint and push buttons off-centre. The artwork already
          // leaves enough margin around camera cutouts.
          Positioned(
            left: 0,
            right: 0,
            bottom: landscape ? size.height * 0.07 : size.height * 0.09,
            child: Center(child: actions),
          ),
        ],
      ),
    );
  }
}
