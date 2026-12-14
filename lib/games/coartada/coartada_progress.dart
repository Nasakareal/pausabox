import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'coartada_cases.dart';

class CoartadaProgress {
  static const _key = 'pb_coartada_v1';

  static Future<int> completed() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getInt('${_key}_completed') ?? 0)
        .clamp(0, coartadaClassicCount)
        .toInt();
  }

  static Future<void> finish(int index) async {
    final prefs = await SharedPreferences.getInstance();
    if (index < 0) return;
    if (index >= coartadaCases.length) {
      await prefs.remove('${_key}_rules4_board_$index');
      return;
    }
    if (index >= coartadaClassicCount) {
      final done = await specialCompleted();
      done.add(index);
      if (!await prefs.setStringList(
        '${_key}_special_completed',
        done.map((i) => i.toString()).toList(),
      )) {
        throw StateError('No se pudo guardar el caso especial');
      }
    } else if (index == (prefs.getInt('${_key}_completed') ?? 0) &&
        index < coartadaClassicCount) {
      if (!await prefs.setInt('${_key}_completed', index + 1)) {
        throw StateError('No se pudo guardar el caso');
      }
    }
    await prefs.remove('${_key}_rules4_board_$index');
  }

  static Future<Set<int>> specialCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList('${_key}_special_completed') ?? <String>[])
        .map(int.tryParse)
        .whereType<int>()
        .where((i) => i >= coartadaClassicCount && i < coartadaCases.length)
        .toSet();
  }

  static Future<int> totalCompleted() async =>
      await completed() + (await specialCompleted()).length;

  static Future<int?> lastCase() async {
    final prefs = await SharedPreferences.getInstance();
    final i = prefs.getInt('${_key}_last_case');
    return i != null && i >= 0 ? i : null;
  }

  static Future<void> rememberCase(int index) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('${_key}_last_case', index);
  }

  static Future<String> notes(int index) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('${_key}_notes_$index') ?? '';
  }

  static Future<void> saveNotes(int index, String notes) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('${_key}_notes_$index', notes);
  }

  static Future<(List<int>, Set<int>, Map<int, Set<int>>)> load(
    int index,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    if (index < 0) {
      return (<int>[], <int>{}, <int, Set<int>>{});
    }
    final c = coartadaCaseAt(index);
    final empty = (List<int>.filled(c.size, -1), <int>{}, <int, Set<int>>{});
    final raw = prefs.getString('${_key}_rules4_board_$index');
    if (raw == null) return empty;
    try {
      final data = jsonDecode(raw) as Map;
      final positions = List<int>.from(data['positions'] as List);
      final marks = Set<int>.from(data['marks'] as List);
      final occupied = positions.where((p) => p >= 0).toList();
      if (positions.length != c.size ||
          positions.any((p) => p < -1 || p >= c.size * c.size) ||
          occupied.toSet().length != occupied.length ||
          occupied.any((cell) => !c.canOccupy(cell)) ||
          occupied.map((cell) => cell ~/ c.size).toSet().length !=
              occupied.length ||
          occupied.map((cell) => cell % c.size).toSet().length !=
              occupied.length)
        return empty;
      marks.removeWhere(
        (p) =>
            p < 0 ||
            p >= c.size * c.size ||
            !c.canOccupy(p) ||
            occupied.contains(p),
      );
      final rawNotes = data['notes'];
      final notes = <int, Set<int>>{};
      if (rawNotes is Map) {
        for (final entry in rawNotes.entries) {
          final cell = int.tryParse(entry.key.toString());
          final value = entry.value;
          if (cell == null ||
              cell < 0 ||
              cell >= c.size * c.size ||
              !c.canOccupy(cell) ||
              occupied.contains(cell))
            continue;
          if (value is List) {
            final set = value
                .whereType<dynamic>()
                .map((e) => e is int ? e : int.tryParse(e.toString()))
                .whereType<int>()
                .where((i) => i >= 0 && i < c.size && positions[i] < 0)
                .toSet();
            if (set.isNotEmpty) notes[cell] = set;
          }
        }
      }
      return (positions, marks, notes);
    } catch (_) {
      return empty;
    }
  }

  static Future<void> save(
    int index,
    List<int> positions,
    Set<int> marks, [
    Map<int, Set<int>> notes = const <int, Set<int>>{},
  ]) async {
    final prefs = await SharedPreferences.getInstance();
    final notesData = <String, List<int>>{};
    for (final entry in notes.entries) {
      final cleaned =
          entry.value
              .where((i) => i >= 0 && i < positions.length && positions[i] < 0)
              .toSet()
              .toList()
            ..sort();
      if (cleaned.isNotEmpty) notesData[entry.key.toString()] = cleaned;
    }
    if (!await prefs.setString(
      '${_key}_rules4_board_$index',
      jsonEncode({
        'positions': positions,
        'marks': marks.toList(),
        'notes': notesData,
      }),
    )) {
      throw StateError('No se pudo guardar el tablero');
    }
  }
}
