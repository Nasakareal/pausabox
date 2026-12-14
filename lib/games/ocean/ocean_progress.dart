import 'package:shared_preferences/shared_preferences.dart';

class OceanProgress {
  static const key = 'pb_ocean_v1_level';
  static const scoreKey = 'pb_ocean_v1_best';
  static Future<int> level() async =>
      ((await SharedPreferences.getInstance()).getInt(key) ?? 1)
          .clamp(1, 1000000)
          .toInt();
  static Future<int> best() async =>
      (await SharedPreferences.getInstance()).getInt(scoreKey) ?? 0;
  static Future<void> finish(int level, int score) async {
    final prefs = await SharedPreferences.getInstance();
    final frontier = prefs.getInt(key) ?? 1;
    if (level < 1 || level > frontier) return;
    if (score > (prefs.getInt(scoreKey) ?? 0)) {
      if (!await prefs.setInt(scoreKey, score))
        throw StateError('No se pudo guardar el récord');
    }
    if (level == frontier && !await prefs.setInt(key, level + 1)) {
      throw StateError('No se pudo guardar el nivel');
    }
  }
}
