import 'package:shared_preferences/shared_preferences.dart';

class MarblesProgress {
  static const _levelKey = 'pb_canicas_v1_unlocked';
  static const _bestKey = 'pb_canicas_v1_best_score';

  static Future<int> unlockedLevel() async {
    final preferences = await SharedPreferences.getInstance();
    return (preferences.getInt(_levelKey) ?? 1).clamp(1, 1000000).toInt();
  }

  static Future<int> bestScore() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getInt(_bestKey) ?? 0;
  }

  static Future<void> finish(int level, int score) async {
    final preferences = await SharedPreferences.getInstance();
    if (score > (preferences.getInt(_bestKey) ?? 0)) {
      await preferences.setInt(_bestKey, score);
    }
    if (level >= (preferences.getInt(_levelKey) ?? 1)) {
      await preferences.setInt(_levelKey, level + 1);
    }
  }

  static Future<void> recordScore(int score) async {
    final preferences = await SharedPreferences.getInstance();
    if (score > (preferences.getInt(_bestKey) ?? 0)) {
      await preferences.setInt(_bestKey, score);
    }
  }
}
