import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'bottle_puzzle.dart';

class BottleProgress {
  static String _prefix(BottleDifficulty mode) => mode == BottleDifficulty.easy
      ? 'pb_water_v1'
      : 'pb_water_v2_${mode.name}';

  static Future<int> currentLevel([
    BottleDifficulty difficulty = BottleDifficulty.easy,
  ]) async {
    final preferences = await SharedPreferences.getInstance();
    return (preferences.getInt('${_prefix(difficulty)}_level') ?? 1)
        .clamp(1, 100000)
        .toInt();
  }

  static Future<BottlePuzzle?> load(
    int level, [
    BottleDifficulty difficulty = BottleDifficulty.easy,
  ]) async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString('${_prefix(difficulty)}_board_$level');
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final board = decoded
            .map<List<int>>(
              (row) => (row as List).map<int>((value) => value as int).toList(),
            )
            .toList();
        final legacy = BottlePuzzle(board);
        return legacy.valid && legacy.bottles.length <= 34 ? legacy : null;
      }
      if (decoded is! Map<String, dynamic>) return null;
      final board = (decoded['bottles'] as List)
          .map<List<int>>(
            (row) => (row as List).map<int>((value) => value as int).toList(),
          )
          .toList();
      final capacities = (decoded['capacities'] as List)
          .map<int>((value) => value as int)
          .toList();
      final puzzle = BottlePuzzle(
        board,
        capacities: capacities,
        giantColor: decoded['giantColor'] as int?,
        colorCount: decoded['colorCount'] as int,
      );
      if (!puzzle.valid || puzzle.bottles.length > 34) return null;
      return puzzle;
    } catch (_) {
      return null;
    }
  }

  static Future<int?> best(int level, BottleDifficulty difficulty) async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getInt('${_prefix(difficulty)}_best_$level');
  }

  static Future<int> moves(
    int level, [
    BottleDifficulty difficulty = BottleDifficulty.easy,
  ]) async {
    final preferences = await SharedPreferences.getInstance();
    return (preferences.getInt('${_prefix(difficulty)}_moves_$level') ?? 0)
        .clamp(0, 999999)
        .toInt();
  }

  static Future<void> save(
    int level,
    BottlePuzzle puzzle,
    int moves, [
    BottleDifficulty difficulty = BottleDifficulty.easy,
  ]) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      '${_prefix(difficulty)}_board_$level',
      jsonEncode({
        'bottles': puzzle.bottles,
        'capacities': puzzle.capacities,
        'giantColor': puzzle.giantColor,
        'colorCount': puzzle.colorCount,
      }),
    );
    await preferences.setInt('${_prefix(difficulty)}_moves_$level', moves);
  }

  static Future<void> complete(
    int level,
    int moves, [
    BottleDifficulty difficulty = BottleDifficulty.easy,
  ]) async {
    final preferences = await SharedPreferences.getInstance();
    final prefix = _prefix(difficulty);
    final bestKey = '${prefix}_best_$level';
    final previous = preferences.getInt(bestKey);
    if (previous == null || moves < previous) {
      await preferences.setInt(bestKey, moves);
    }
    if ((preferences.getInt('${prefix}_level') ?? 1) <= level) {
      await preferences.setInt('${prefix}_level', level + 1);
    }
    await preferences.remove('${prefix}_board_$level');
    await preferences.remove('${prefix}_moves_$level');
  }
}
