import 'package:flutter/material.dart';

import '../app_assets.dart';
import '../bridge/insight.dart';
import '../game/game_screen.dart';
import '../services/progress_service.dart';
import 'levels_screen.dart';
import 'webview_screen.dart';

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  @override
  void initState() {
    super.initState();
    Insight.screen('menu');
  }

  Future<void> _openLevels() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const LevelsScreen()),
    );
    if (mounted) setState(() {});
  }

  Future<void> _play() async {
    final level = ProgressService.instance.unlockedLevel;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => GameScreen(level: level)),
    );
    if (mounted) setState(() {});
  }

  void _openWeb(String title, String url) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => WebViewScreen(title: title, url: url)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = ProgressService.instance;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(AppAssets.bgPortrait, fit: BoxFit.cover),
          Container(color: Colors.black.withValues(alpha: 0.12)),
          SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 8),
                _starsBadge(progress.totalStars),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Image.asset(AppAssets.logo, fit: BoxFit.contain),
                ),
                const Spacer(),
                _MenuButton(label: 'PLAY', icon: Icons.play_arrow_rounded, onTap: _play),
                const SizedBox(height: 16),
                _MenuButton(
                    label: 'LEVELS',
                    icon: Icons.grid_view_rounded,
                    primary: false,
                    onTap: _openLevels),
                const Spacer(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _linkButton('Privacy Policy', () {
                      _openWeb('Privacy Policy',
                          'https://skyfirestorm.com/privacy-policy.html');
                    }),
                    const SizedBox(width: 12),
                    _linkButton('Support', () {
                      _openWeb(
                          'Support', 'https://skyfirestorm.com/support.html');
                    }),
                  ],
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _starsBadge(int stars) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xAA0B1636),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(AppColors.gold), width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.star_rounded,
              color: Color(AppColors.gold), size: 24),
          const SizedBox(width: 6),
          Text('$stars / ${ProgressService.totalLevels * 3}',
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16)),
        ],
      ),
    );
  }

  Widget _linkButton(String label, VoidCallback onTap) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        backgroundColor: const Color(0x660B1636),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      child: Text(label,
          style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w600)),
    );
  }
}

class _MenuButton extends StatelessWidget {
  const _MenuButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.primary = true,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 240,
      child: ElevatedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 26),
        label: Text(label,
            style: const TextStyle(
                fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
        style: ElevatedButton.styleFrom(
          backgroundColor:
              primary ? const Color(AppColors.gold) : const Color(0xFF20356E),
          foregroundColor:
              primary ? const Color(AppColors.nightBlue) : Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 6,
          side: primary
              ? null
              : const BorderSide(color: Color(AppColors.gold), width: 1.5),
        ),
      ),
    );
  }
}
