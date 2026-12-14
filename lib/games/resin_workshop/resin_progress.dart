import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'resin_model.dart';

class ResinProgress {
  static const key = 'pb_resin_v1_workshop';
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

  static Map<String, dynamic> _read(SharedPreferences prefs) {
    try {
      final raw = jsonDecode(prefs.getString(key) ?? '{}');
      if (raw is Map) return Map<String, dynamic>.from(raw);
    } catch (_) {}
    return {};
  }

  static int _number(Object? value, [int fallback = 0]) =>
      value is int && value >= 0 && value <= 1000000000 ? value : fallback;
  static int _level(Map<String, dynamic> raw) =>
      _number(raw['level'], 1).clamp(1, 1000000000).toInt();
  static ResinBoard _board(Map<String, dynamic> raw) =>
      ResinBoard.restore(ResinDesign.forLevel(_level(raw)), raw['moves']);
  static Future<void> _write(
    SharedPreferences prefs,
    Map<String, dynamic> raw,
  ) async {
    if (!await prefs.setString(key, jsonEncode(raw))) {
      throw StateError('No se pudo guardar la pieza');
    }
  }

  static Future<ResinBoard> load() async =>
      _board(_read(await SharedPreferences.getInstance()));
  static Future<int> level() async =>
      _level(_read(await SharedPreferences.getInstance()));
  static Future<int> bonusCount() async =>
      _number(_read(await SharedPreferences.getInstance())['bonusCount']);
  static Future<int> errors() async =>
      _number(_read(await SharedPreferences.getInstance())['errors']);
  static Future<int> hintsUsed() async =>
      _number(_read(await SharedPreferences.getInstance())['hintsUsed']);
  static Future<bool> useHint(int level) => _serial(() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = _read(prefs);
    if (_level(raw) != level || _number(raw['hintsUsed']) >= 2) {
      return false;
    }
    await _write(prefs, {...raw, 'hintsUsed': _number(raw['hintsUsed']) + 1});
    return true;
  });
  static Future<Map<int, int>> grades() async {
    final raw = _read(await SharedPreferences.getInstance())['grades'];
    if (raw is! Map) return {};
    return {
      for (final e in raw.entries)
        if (int.tryParse('${e.key}') != null &&
            e.value is int &&
            e.value >= 1 &&
            e.value <= 3)
          int.parse('${e.key}'): e.value as int,
    };
  }

  static Future<void> save(
    ResinBoard board, {
    bool error = false,
    bool resetErrors = false,
  }) => _serial(() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = _read(prefs);
    if (_level(raw) != board.design.level) {
      throw StateError('El encargo cambió');
    }
    await _write(prefs, {
      ...raw,
      'level': board.design.level,
      'moves': board.moves.map((m) => m.toJson()).toList(),
      'errors': resetErrors ? 0 : _number(raw['errors']) + (error ? 1 : 0),
    });
  });

  static Future<ResinBoard> complete(ResinBoard board, {int stars = 3}) =>
      _serial(() async {
        if (!board.solved) {
          throw StateError('La pieza no coincide con el encargo');
        }
        final prefs = await SharedPreferences.getInstance();
        final raw = _read(prefs);
        final current = _board(raw);
        if (current.design.level != board.design.level) return current;
        final next = ResinBoard(ResinDesign.forLevel(board.design.level + 1));
        final oldGrades = raw['grades'];
        final grades = <String, dynamic>{
          if (oldGrades is Map)
            for (final e in oldGrades.entries) '${e.key}': e.value,
          '${board.design.level}': stars.clamp(1, 3),
        };
        await _write(prefs, {
          ...raw,
          'level': next.design.level,
          'moves': [],
          'errors': 0,
          'hintsUsed': 0,
          'grades': grades,
        });
        return next;
      });

  static Future<bool> bonusAvailable(int completedLevel) async {
    final raw = _read(await SharedPreferences.getInstance());
    return completedLevel > 0 &&
        _level(raw) == completedLevel + 1 &&
        _number(raw['bonusClaimedLevel']) < completedLevel;
  }

  static Future<bool> claimBonus(int completedLevel) => _serial(() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = _read(prefs);
    if (completedLevel < 1 ||
        _level(raw) != completedLevel + 1 ||
        _number(raw['bonusClaimedLevel']) >= completedLevel) {
      return false;
    }
    await _write(prefs, {
      ...raw,
      'bonusClaimedLevel': completedLevel,
      'bonusCount': _number(raw['bonusCount']) + 1,
    });
    return true;
  });
}
