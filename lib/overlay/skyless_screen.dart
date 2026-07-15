import 'package:flutter/material.dart';

import '../app_assets.dart';
import '../bridge/insight.dart';
import 'bolt_pill_button.dart';

/// Shown when the device has no connection. Uses the project's dedicated
/// no-wifi artwork with a Retry pill. Retry rebuilds whatever screen the
/// caller supplies.
///
/// Landscape variant intentionally does NOT wrap in SafeArea — the artwork
/// already leaves room for camera cutouts and the Retry button must stay
/// horizontally centred no matter the notch position.
class SkylessScreen extends StatefulWidget {
  const SkylessScreen({super.key, required this.onRetryBuild});

  final WidgetBuilder onRetryBuild;

  @override
  State<SkylessScreen> createState() => _SkylessScreenState();
}

class _SkylessScreenState extends State<SkylessScreen> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Insight.screen('offline');
  }

  Future<void> _retry() async {
    if (_busy) return;
    Insight.event('offline_retry');
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: widget.onRetryBuild),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final String bg = landscape
        ? AppAssets.landscapeSkyless
        : AppAssets.portraitSkyless;
    final Size size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: const Color(AppColors.deepBlue),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(bg, fit: BoxFit.cover, width: size.width, height: size.height),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.center,
                end: Alignment.bottomCenter,
                colors: <Color>[Colors.transparent, Color(0x99000000)],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: size.height * (landscape ? 0.08 : 0.10),
            child: Center(
              child: _busy
                  ? const SizedBox(
                      width: 34,
                      height: 34,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Color(AppColors.gold),
                        ),
                      ),
                    )
                  : BoltPillButton(
                      label: 'Retry',
                      compact: landscape,
                      width: landscape ? size.width * 0.32 : size.width * 0.58,
                      onTap: _retry,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
