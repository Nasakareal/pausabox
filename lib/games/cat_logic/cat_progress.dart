import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';
import 'cat_level.dart';

class CatProgress {
  static String _key(CatDifficulty difficulty) => 'pb_v5_${difficulty.name}';

  static Future<int> unlocked(CatDifficulty difficulty) async {
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getInt('${_key(difficulty)}_unlocked') ?? 0;
    final previous = prefs.getInt('pb_v4_${difficulty.name}_unlocked') ?? 0;
    final original = prefs.getInt('pb_v3_${difficulty.name}_unlocked') ?? 0;
    return [current, previous, original].reduce((a, b) => a > b ? a : b);
  }

  static Future<CatLevel> levelFor(CatDifficulty difficulty, int index) async {
    final prefs = await SharedPreferences.getInstance();
    final marker = 'pb_v6_${difficulty.name}_legacy_through';
    final stored = prefs.getInt(marker);
    var legacyThrough = stored ?? -1;
    if (stored == null) {
      for (final version in [3, 4, 5]) {
        final prefix = 'pb_v${version}_${difficulty.name}_';
        final unlocked = prefs.getInt('${prefix}unlocked');
        if (unlocked != null && unlocked > legacyThrough) {
          legacyThrough = unlocked;
        }
        for (final key in prefs.getKeys()) {
          if (!key.startsWith(prefix)) continue;
          final suffix = key.substring(prefix.length);
          final match = RegExp(r'^(?:board|hearts)_(\d+)$').firstMatch(suffix);
          final saved = match == null ? null : int.tryParse(match.group(1)!);
          if (saved != null && saved > legacyThrough) {
            legacyThrough = saved;
          }
        }
      }
      await prefs.setInt(marker, legacyThrough);
    }
    final request = (difficulty, index, index <= legacyThrough);
    if (kDebugMode) return _generateCatLevel(request);
    return compute(_generateCatLevel, request);
  }

  static Future<void> complete(CatDifficulty difficulty, int level) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '${_key(difficulty)}_unlocked';
    if ((prefs.getInt(key) ?? 0) < level + 1) {
      await prefs.setInt(key, level + 1);
    }
    await prefs.remove('${_key(difficulty)}_board_$level');
    await prefs.remove('${_key(difficulty)}_hearts_$level');
  }

  static Future<int> loadHearts(CatDifficulty difficulty, int level) async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getInt('${_key(difficulty)}_hearts_$level') ?? 3)
        .clamp(0, 3)
        .toInt();
  }

  static Future<void> saveHearts(
    CatDifficulty difficulty,
    int level,
    int hearts,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
      '${_key(difficulty)}_hearts_$level',
      hearts.clamp(0, 3).toInt(),
    );
  }

  static Future<List<int>?> load(
    CatDifficulty difficulty,
    int level,
    int len,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('${_key(difficulty)}_board_$level');
    if (raw == null ||
        raw.length != len ||
        !RegExp(r'^[012]+$').hasMatch(raw)) {
      return null;
    }
    return raw.split('').map(int.parse).toList();
  }

  static Future<void> save(
    CatDifficulty difficulty,
    int level,
    List<int> board,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('${_key(difficulty)}_board_$level', board.join());
  }
}

CatLevel _generateCatLevel((CatDifficulty, int, bool) request) {
  final (difficulty, index, legacy) = request;
  return legacy
      ? CatLevelGenerator.generateLegacy(difficulty, index)
      : CatLevelGenerator.generate(difficulty, index);
}
