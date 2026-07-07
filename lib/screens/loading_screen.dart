import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_assets.dart';
import '../services/progress_service.dart';
import 'menu_screen.dart';

/// First screen shown on launch. Displays the branded splash (portrait or
/// landscape frame), a horizontal left-to-right progress bar with a synced
/// percentage, and an animated "Loading..." label. The bar always fills to
/// 100% right before the menu opens and never stalls partway.
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _navigated = false;
  bool _precached = false;

  @override
  void initState() {
    super.initState();
    ProgressService.instance.init();
    _controller = AnimationController(
      vsync: this,
      // Well under the 10s budget; guaranteed to finish at exactly 100%.
      duration: const Duration(milliseconds: 4500),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) _goToMenu();
      });
    _controller.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precached) {
      _precached = true;
      // Warm up game art so the first level renders instantly.
      for (final path in const [
        AppAssets.bgPortrait,
        AppAssets.cloud,
        AppAssets.bolt,
        AppAssets.zeus,
        AppAssets.logo,
      ]) {
        precacheImage(AssetImage(path), context);
      }
    }
  }

  Future<void> _goToMenu() async {
    if (_navigated) return;
    _navigated = true;
    // The game itself is strictly portrait.
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const MenuScreen()),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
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
                  controller: _controller,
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
    required this.controller,
    required this.barWidth,
    required this.compact,
  });

  final AnimationController controller;
  final double barWidth;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final progress = controller.value;
        final percent = (progress * 100).round();
        final dotCount = (progress * 16).floor() % 4;
        final dots = '.' * dotCount;

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Label above the bar.
            Text(
              'Loading$dots',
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
            // Percentage below the bar.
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
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xCC0B1636),
        borderRadius: BorderRadius.circular(height),
        border: Border.all(color: const Color(AppColors.gold), width: 2),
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
