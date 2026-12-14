import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';

class CrowdProgress {
  static const key = 'pb_crowd_v1_level';
  static const _medalKey = 'pb_crowd_v2_medals';
  static const _bonusKey = 'pb_crowd_v2_bonuses';
  static Future<void> _pending = Future.value();

  static Future<T> _serial<T>(Future<T> Function() action) {
    final result = Completer<T>();
    _pending = _pending.then((_) async {
      try {
        result.complete(await action());
      } catch (error, stack) {
        result.completeError(error, stack);
      }
    });
    return result.future;
  }

  static Future<int> level() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getInt(key) ?? 1).clamp(1, 1000000).toInt();
  }

  static Map<int, int> _medals(SharedPreferences prefs) {
    final result = <int, int>{};
    for (final item in prefs.getStringList(_medalKey) ?? <String>[]) {
      final parts = item.split(':');
      if (parts.length != 2) continue;
      final n = int.tryParse(parts.first), stars = int.tryParse(parts.last);
      if (n != null && n > 0 && stars != null && stars >= 1 && stars <= 3) {
        result[n] = stars;
      }
    }
    return result;
  }

  static Future<Map<int, int>> medals() async =>
      _medals(await SharedPreferences.getInstance());
  static Set<int> _bonuses(SharedPreferences prefs) =>
      (prefs.getStringList(_bonusKey) ?? <String>[])
          .map(int.tryParse)
          .whereType<int>()
          .where((n) => n > 0)
          .toSet();
  static Future<int> bonusCount() async =>
      _bonuses(await SharedPreferences.getInstance()).length;

  static Future<void> finish(int level, {int stars = 1}) => _serial(() async {
    final prefs = await SharedPreferences.getInstance();
    final frontier = prefs.getInt(key) ?? 1;
    if (level < 1 || level > frontier) return;
    final medals = _medals(prefs);
    final score = stars.clamp(1, 3).toInt();
    if (score > (medals[level] ?? 0)) medals[level] = score;
    if (!await prefs.setStringList(_medalKey, [
      for (final e in medals.entries) '${e.key}:${e.value}',
    ])) {
      throw StateError('No se pudo guardar la medalla');
    }
    if (level == frontier && !await prefs.setInt(key, level + 1)) {
      throw StateError('No se pudo guardar el nivel');
    }
  });

  static Future<bool> claimBonus(int completedLevel) => _serial(() async {
    final prefs = await SharedPreferences.getInstance();
    if (completedLevel < 1 || (prefs.getInt(key) ?? 1) != completedLevel + 1) {
      return false;
    }
    final bonuses = _bonuses(prefs);
    if (!bonuses.add(completedLevel)) return false;
    if (!await prefs.setStringList(
      _bonusKey,
      bonuses.map((n) => '$n').toList(),
    )) {
      throw StateError('No se pudo guardar el bono');
    }
    return true;
  });
}

bool shouldShowLegionInterstitial({
  required int completedLevel,
  required bool replay,
  required bool premiumAdFree,
}) =>
    completedLevel > 0 && completedLevel % 3 == 0 && !replay && !premiumAdFree;
