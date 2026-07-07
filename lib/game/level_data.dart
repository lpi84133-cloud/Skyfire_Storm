import 'dart:math';

/// Time (seconds) from take-off to the top of a single jump.
const double kJumpApexTime = 0.42;

/// A cloud platform Zeus can stand on. Coordinates are in world space.
class Cloud {
  Cloud({required this.x, required this.y, required this.width});

  /// Left edge of the walkable surface (world X).
  final double x;

  /// Y of the walkable surface (top of the cloud).
  final double y;

  /// Width of the walkable surface.
  final double width;

  double get right => x + width;
  double get centerX => x + width / 2;
}

/// A collectible golden lightning bolt.
class Bolt {
  Bolt({required this.x, required this.y});
  final double x;
  final double y;
  bool collected = false;
}

/// Per-level tuning derived from the level index and screen size.
class LevelTuning {
  LevelTuning({
    required this.runSpeed,
    required this.gravity,
    required this.jumpVelocity,
  });

  final double runSpeed; // px/s horizontal world scroll
  final double gravity; // px/s^2
  final double jumpVelocity; // px/s (magnitude, upward)
}

/// Everything the game engine needs to play one level.
class LevelLayout {
  LevelLayout({
    required this.index,
    required this.clouds,
    required this.bolts,
    required this.finishX,
    required this.tuning,
  });

  final int index;
  final List<Cloud> clouds;
  final List<Bolt> bolts;
  final double finishX;
  final LevelTuning tuning;

  int get totalBolts => bolts.length;
}

/// Builds a deterministic level layout for [level] (1..40) sized to the
/// current screen. Difficulty ramps smoothly: faster running, wider gaps,
/// narrower clouds, more vertical variation and more bolts to chase.
LevelLayout generateLevel(int level, double screenW, double screenH) {
  final t = ((level - 1) / 39).clamp(0.0, 1.0); // 0 at lvl1, 1 at lvl40
  final rnd = Random(level * 7919 + 13);

  double lerp(double a, double b) => a + (b - a) * t;

  // Physics.
  final gravity = 3.17 * screenH;
  final jumpVelocity = 1.33 * screenH;
  final runSpeed = screenW * lerp(0.55, 1.32);
  final tuning = LevelTuning(
    runSpeed: runSpeed,
    gravity: gravity,
    jumpVelocity: jumpVelocity,
  );

  // How far Zeus can travel horizontally during a single jump arc.
  final airTime = 2 * jumpVelocity / gravity;
  final maxJumpDist = runSpeed * airTime;

  // Layout metrics.
  final cloudWidth0 = screenW * lerp(0.34, 0.20);
  final gapFactor = lerp(0.36, 0.72); // fraction of max jump distance
  final yCenter = screenH * 0.60;
  final yVar = screenH * lerp(0.03, 0.12);

  final cloudCount = 14 + level; // lvl1 -> 15, lvl40 -> 54
  final clouds = <Cloud>[];

  // First cloud: a wide, safe starting platform.
  double cursor = 0;
  final startWidth = screenW * 0.44;
  clouds.add(Cloud(x: cursor, y: yCenter, width: startWidth));
  cursor += startWidth;

  double prevY = yCenter;
  for (var i = 1; i < cloudCount; i++) {
    final gap = maxJumpDist *
        (gapFactor * (0.75 + rnd.nextDouble() * 0.5)).clamp(0.15, 0.8);
    cursor += gap;

    var width = cloudWidth0 * (0.8 + rnd.nextDouble() * 0.5);
    width = width.clamp(screenW * 0.15, screenW * 0.46);

    final isLast = i == cloudCount - 1;
    if (isLast) width = screenW * 0.42; // safe, wide finishing platform

    // Vertical offset from the previous cloud, kept reachable.
    var y = prevY + (rnd.nextDouble() * 2 - 1) * yVar;
    y = y.clamp(screenH * 0.42, screenH * 0.74);
    prevY = y;

    clouds.add(Cloud(x: cursor, y: y, width: width));
    cursor += width;
  }

  // Finish line sits on top of the last (wide) cloud, so reaching it is safe.
  final lastCloud = clouds.last;
  final finishX = lastCloud.centerX;

  // Bolts: spread evenly across the whole level so collecting them feels
  // steady and measured. Count grows a little with the level.
  final bolts = <Bolt>[];
  final boltTarget = 6 + (level * 0.55).round(); // lvl1 ~7, lvl40 ~28
  final boltHover = screenH * 0.10;
  final lastIdx = clouds.length - 1;

  for (var k = 0; k < boltTarget; k++) {
    // Even fractional position along the cloud chain (skips the start cloud).
    final frac = (k + 0.5) / boltTarget;
    final idx = (1 + frac * (lastIdx - 1)).round().clamp(1, lastIdx);
    final c = clouds[idx];

    if (k.isEven) {
      // Reward hovering above a cloud.
      bolts.add(Bolt(x: c.centerX, y: c.y - boltHover));
    } else {
      // Reward mid-jump: place at the arc apex over the preceding gap.
      final prev = clouds[idx - 1];
      final midX = (prev.right + c.x) / 2;
      final arcY = min(prev.y, c.y) - boltHover * 1.2;
      bolts.add(Bolt(x: midX, y: arcY));
    }
  }

  return LevelLayout(
    index: level,
    clouds: clouds,
    bolts: bolts,
    finishX: finishX,
    tuning: tuning,
  );
}
