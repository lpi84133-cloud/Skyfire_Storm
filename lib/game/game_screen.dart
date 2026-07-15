import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../app_assets.dart';
import '../bridge/insight.dart';
import '../services/progress_service.dart';
import 'level_data.dart';

enum _Status { playing, paused, won, lost }

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.level});

  final int level;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;

  bool _initialized = false;
  late Size _size;
  late LevelLayout _level;

  // World / physics state.
  double _cameraX = 0; // world X of the left screen edge
  double _feetY = 0; // screen Y of Zeus' feet
  double _velY = 0;
  bool _grounded = true;
  Cloud? _ground;
  int _jumpsUsed = 0;
  int _collected = 0;

  _Status _status = _Status.playing;

  // Derived layout constants (set in _init).
  late double _zeusScreenX;
  late double _zeusH;
  late double _collectR;

  static const _maxJumps = 2;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    Insight.screen('game');
    Insight.tag('level', '${widget.level}');
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final media = MediaQuery.of(context);
      _init(media.size);
    }
  }

  void _init(Size size) {
    _size = size;
    _level = generateLevel(widget.level, size.width, size.height);
    _zeusScreenX = size.width * 0.28;
    _zeusH = size.height * 0.11;
    _collectR = size.height * 0.06;

    _cameraX = 0;
    _ground = _level.clouds.first;
    _feetY = _ground!.y;
    _velY = 0;
    _grounded = true;
    _jumpsUsed = 0;
    _collected = 0;
    _status = _Status.playing;
    _initialized = true;
    _lastTick = Duration.zero;
    if (!_ticker.isActive) _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    if (_lastTick == Duration.zero) {
      _lastTick = elapsed;
      return;
    }
    var dt = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    if (_status != _Status.playing) return;
    // Clamp dt so a stutter never teleports Zeus through the world.
    dt = dt.clamp(0.0, 0.04);

    final tune = _level.tuning;
    _cameraX += tune.runSpeed * dt;
    final zeusWorldX = _cameraX + _zeusScreenX;

    if (_grounded && _ground != null) {
      // Stay glued to the cloud until we run past its right edge.
      if (zeusWorldX > _ground!.right) {
        _grounded = false;
      } else {
        _feetY = _ground!.y;
      }
    }

    if (!_grounded) {
      _velY += tune.gravity * dt;
      final prevFeet = _feetY;
      _feetY += _velY * dt;

      // Landing: only when moving down and crossing a cloud surface.
      if (_velY >= 0) {
        final footHalf = _size.width * 0.06;
        for (final c in _level.clouds) {
          final overX =
              zeusWorldX + footHalf > c.x && zeusWorldX - footHalf < c.right;
          if (!overX) continue;
          if (prevFeet <= c.y + 4 && _feetY >= c.y) {
            _feetY = c.y;
            _velY = 0;
            _grounded = true;
            _ground = c;
            _jumpsUsed = 0;
            break;
          }
        }
      }
    }

    // Collect bolts.
    final zeusCX = zeusWorldX;
    final zeusCY = _feetY - _zeusH * 0.5;
    for (final b in _level.bolts) {
      if (b.collected) continue;
      final dx = b.x - zeusCX;
      final dy = b.y - zeusCY;
      if (dx * dx + dy * dy < _collectR * _collectR) {
        b.collected = true;
        _collected++;
      }
    }

    // Win / lose checks.
    // Collecting every lightning bolt instantly clears the level.
    if (_level.totalBolts > 0 && _collected >= _level.totalBolts) {
      _finish(won: true);
      return;
    }
    if (zeusWorldX >= _level.finishX) {
      _finish(won: true);
      return;
    }
    if (_feetY > _size.height + _zeusH) {
      _finish(won: false);
      return;
    }

    setState(() {});
  }

  void _jump() {
    if (_status != _Status.playing) return;
    final tune = _level.tuning;
    if (_grounded) {
      _velY = -tune.jumpVelocity;
      _grounded = false;
      _jumpsUsed = 1;
    } else if (_jumpsUsed < _maxJumps) {
      _velY = -tune.jumpVelocity * 0.92;
      _jumpsUsed++;
    }
  }

  int _computeStars() {
    final total = _level.totalBolts;
    if (total == 0) return 3;
    final ratio = _collected / total;
    if (ratio >= 0.99) return 3;
    if (ratio >= 0.6) return 2;
    return 1;
  }

  Future<void> _finish({required bool won}) async {
    setState(() => _status = won ? _Status.won : _Status.lost);
    if (won) {
      await ProgressService.instance
          .completeLevel(widget.level, _computeStars());
    }
  }

  void _pause() {
    if (_status == _Status.playing) setState(() => _status = _Status.paused);
  }

  void _resume() {
    if (_status == _Status.paused) {
      _lastTick = Duration.zero;
      setState(() => _status = _Status.playing);
    }
  }

  void _restart() => setState(() => _init(_size));

  void _next() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => GameScreen(level: widget.level + 1)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_initialized) {
      return const Scaffold(
        backgroundColor: Color(AppColors.deepBlue),
        body: SizedBox.shrink(),
      );
    }
    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _jump(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: Image.asset(AppAssets.bgPortrait, fit: BoxFit.cover),
            ),
            ..._buildClouds(),
            ..._buildBolts(),
            _buildFinish(),
            _buildZeus(),
            _buildHud(),
            if (_status == _Status.paused) _buildPauseOverlay(),
            if (_status == _Status.won) _buildWinOverlay(),
            if (_status == _Status.lost) _buildLoseOverlay(),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildClouds() {
    final widgets = <Widget>[];
    for (final c in _level.clouds) {
      final boxW = c.width * 1.2;
      final boxH = boxW * 0.55;
      final left = c.centerX - boxW / 2 - _cameraX;
      if (left > _size.width || left + boxW < 0) continue; // cull off-screen
      widgets.add(Positioned(
        left: left,
        top: c.y - boxH * 0.28,
        width: boxW,
        height: boxH,
        child: Image.asset(AppAssets.cloud, fit: BoxFit.fill),
      ));
    }
    return widgets;
  }

  List<Widget> _buildBolts() {
    final widgets = <Widget>[];
    final s = _size.height * 0.075;
    for (final b in _level.bolts) {
      if (b.collected) continue;
      final left = b.x - _cameraX - s / 2;
      if (left > _size.width || left + s < 0) continue;
      widgets.add(Positioned(
        left: left,
        top: b.y - s / 2,
        width: s,
        height: s,
        child: Image.asset(AppAssets.bolt, fit: BoxFit.contain),
      ));
    }
    return widgets;
  }

  Widget _buildFinish() {
    final left = _level.finishX - _cameraX;
    return Positioned(
      left: left,
      top: 0,
      bottom: 0,
      width: 8,
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x00F6C445), Color(0xCCF6C445), Color(0x00F6C445)],
          ),
          boxShadow: [
            BoxShadow(
                color: const Color(AppColors.gold).withValues(alpha: 0.6),
                blurRadius: 18),
          ],
        ),
      ),
    );
  }

  Widget _buildZeus() {
    final boxW = _zeusH * (1584 / 672);
    final tilt = _grounded ? 0.0 : (_velY / _size.height) * 0.15;
    return Positioned(
      left: _zeusScreenX - boxW / 2,
      top: _feetY - _zeusH,
      width: boxW,
      height: _zeusH,
      child: Transform.rotate(
        angle: tilt.clamp(-0.25, 0.25),
        child: Image.asset(AppAssets.zeus, fit: BoxFit.contain),
      ),
    );
  }

  Widget _buildHud() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              _circleButton(Icons.pause, _pause),
              const Spacer(),
              _pill('LEVEL ${widget.level}'),
              const Spacer(),
              _boltCounter(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _boltCounter() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xAA0B1636),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(AppColors.gold), width: 1.5),
      ),
      child: Row(children: [
        Image.asset(AppAssets.bolt, width: 22, height: 22),
        const SizedBox(width: 4),
        Text('$_collected/${_level.totalBolts}',
            style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16)),
      ]),
    );
  }

  Widget _pill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xAA0B1636),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(AppColors.gold), width: 1.5),
      ),
      child: Text(text,
          style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              letterSpacing: 1)),
    );
  }

  Widget _circleButton(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: const Color(0xAA0B1636),
          shape: BoxShape.circle,
          border: Border.all(color: const Color(AppColors.gold), width: 1.5),
        ),
        child: Icon(icon, color: Colors.white, size: 24),
      ),
    );
  }

  // ---- Overlays -----------------------------------------------------------

  Widget _dimmed(Widget child) {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.6),
        child: Center(child: child),
      ),
    );
  }

  Widget _panel({required List<Widget> children}) {
    return Container(
      margin: const EdgeInsets.all(28),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xF23E63C4), Color(0xF212224F)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(AppColors.gold), width: 2.5),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 20, offset: Offset(0, 8))
        ],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    );
  }

  Widget _title(String text) => Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Color(AppColors.gold),
          fontSize: 28,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.5,
        ),
      );

  Widget _menuButton(String label, VoidCallback onTap,
      {bool primary = true}) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: onTap,
          style: ElevatedButton.styleFrom(
            backgroundColor: primary
                ? const Color(AppColors.gold)
                : const Color(0xFF20356E),
            foregroundColor:
                primary ? const Color(AppColors.nightBlue) : Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
          ),
          child: Text(label,
              style: const TextStyle(
                  fontSize: 17, fontWeight: FontWeight.bold, letterSpacing: 1)),
        ),
      ),
    );
  }

  Widget _stars(int count) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(3, (i) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Icon(
            i < count ? Icons.star_rounded : Icons.star_outline_rounded,
            color: const Color(AppColors.gold),
            size: 44,
          ),
        );
      }),
    );
  }

  Widget _buildPauseOverlay() {
    return _dimmed(_panel(children: [
      _title('PAUSED'),
      const SizedBox(height: 12),
      _menuButton('RESUME', _resume),
      _menuButton('RESTART', _restart, primary: false),
      _menuButton('MENU', () => Navigator.of(context).pop(), primary: false),
    ]));
  }

  Widget _buildWinOverlay() {
    final stars = _computeStars();
    final isLast = widget.level >= ProgressService.totalLevels;
    return _dimmed(_panel(children: [
      _title('LEVEL COMPLETE'),
      const SizedBox(height: 16),
      _stars(stars),
      const SizedBox(height: 12),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Image.asset(AppAssets.bolt, width: 26, height: 26),
        const SizedBox(width: 6),
        Text('$_collected / ${_level.totalBolts}',
            style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold)),
      ]),
      const SizedBox(height: 8),
      if (!isLast) _menuButton('NEXT LEVEL', _next),
      _menuButton('REPLAY', _restart, primary: isLast),
      _menuButton('MENU', () => Navigator.of(context).pop(), primary: false),
    ]));
  }

  Widget _buildLoseOverlay() {
    return _dimmed(_panel(children: [
      _title('YOU FELL!'),
      const SizedBox(height: 8),
      const Text('Zeus tumbled from the clouds.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white70, fontSize: 15)),
      const SizedBox(height: 12),
      _menuButton('RETRY', _restart),
      _menuButton('MENU', () => Navigator.of(context).pop(), primary: false),
    ]));
  }
}
