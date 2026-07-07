import 'package:shared_preferences/shared_preferences.dart';

/// Persists player progress locally (works fully offline).
///
/// Stores the highest unlocked level and the number of stars (0..3) earned
/// for every completed level.
class ProgressService {
  ProgressService._();
  static final ProgressService instance = ProgressService._();

  static const totalLevels = 40;
  static const _kUnlocked = 'unlocked_level';
  static const _kStarsPrefix = 'stars_level_';

  SharedPreferences? _prefs;

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  int get unlockedLevel => _prefs?.getInt(_kUnlocked) ?? 1;

  int starsFor(int level) => _prefs?.getInt('$_kStarsPrefix$level') ?? 0;

  bool isUnlocked(int level) => level <= unlockedLevel;

  int get totalStars {
    var sum = 0;
    for (var i = 1; i <= totalLevels; i++) {
      sum += starsFor(i);
    }
    return sum;
  }

  /// Records a completed level. Keeps the best star result and unlocks the
  /// next level. Returns nothing; callers re-read values afterwards.
  Future<void> completeLevel(int level, int stars) async {
    await init();
    final prefs = _prefs!;
    final prevStars = starsFor(level);
    if (stars > prevStars) {
      await prefs.setInt('$_kStarsPrefix$level', stars);
    }
    final nextUnlock = level + 1;
    if (nextUnlock <= totalLevels && nextUnlock > unlockedLevel) {
      await prefs.setInt(_kUnlocked, nextUnlock);
    }
  }
}
