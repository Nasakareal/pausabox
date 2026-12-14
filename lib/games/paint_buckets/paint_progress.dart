import 'package:shared_preferences/shared_preferences.dart';
import 'paint_model.dart';

class PaintProgress {
  static const _level = 'pb_paint_v1_level';
  static const _moves = 'pb_paint_v1_moves';

  static Future<int> level() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getInt(_level) ?? 1).clamp(1, 1000000).toInt();
  }

  static Future<List<int>> load(int level) async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList('${_moves}_$level') ?? [])
        .map((s) => int.tryParse(s) ?? -1)
        .toList();
  }

  static Future<int> artVersion(int level) async {
    final prefs = await SharedPreferences.getInstance();
    final key = 'pb_paint_art_version_$level';
    final version = prefs.getInt(key);
    final hasMoves = (prefs.getStringList('${_moves}_$level') ?? []).isNotEmpty;
    final selected = hasMoves
        ? (version ?? 1).clamp(1, PaintPuzzle.latestVersion).toInt()
        : version == 1
        ? 1
        : PaintPuzzle.latestVersion;
    if (version != selected && !await prefs.setInt(key, selected)) {
      throw StateError('No se pudo guardar la versión');
    }
    return selected;
  }

  static Future<bool> useLegacy(int level) async =>
      await artVersion(level) == 1;

  static Future<int> extraSlots(int level) async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getInt('pb_paint_extra_slots_$level') ?? 0)
        .clamp(0, PaintBoard.maxExtraSlots)
        .toInt();
  }

  static Future<void> saveExtraSlots(int level, int slots) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setInt(
      'pb_paint_extra_slots_$level',
      slots.clamp(0, PaintBoard.maxExtraSlots).toInt(),
    )) {
      throw StateError('No se pudo guardar el espacio extra');
    }
  }

  static Future<void> save(int level, List<int> choices) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setStringList(
      '${_moves}_$level',
      choices.map((i) => '$i').toList(),
    )) {
      throw StateError('No se pudo guardar');
    }
  }

  static Future<void> resetWithNewArt(int level) async {
    await save(level, []);
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setInt(
      'pb_paint_art_version_$level',
      PaintPuzzle.latestVersion,
    )) {
      throw StateError('No se pudo cambiar el dibujo');
    }
  }

  static Future<void> complete(int level) async {
    final prefs = await SharedPreferences.getInstance();
    if ((prefs.getInt(_level) ?? 1) <= level) {
      if (!await prefs.setInt(_level, level + 1)) {
        throw StateError('No se pudo guardar');
      }
    }
    await prefs.remove('${_moves}_$level');
    await prefs.remove('pb_paint_art_version_$level');
    await prefs.remove('pb_paint_extra_slots_$level');
  }
}
