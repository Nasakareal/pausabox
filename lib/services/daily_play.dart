import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DailyPlay {
  static const key = 'pb_daily_play_days_v1';
  static Future<void> _writes = Future<void>.value();

  static String dayKey(DateTime date) {
    final local = date.toLocal();
    return '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
  }

  static Future<void> record({DateTime? now}) {
    final day = dayKey(now ?? DateTime.now());
    _writes = _writes.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      final days = prefs.getStringList(key) ?? <String>[];
      if (days.contains(day)) return;
      if (!await prefs.setStringList(key, [...days, day])) {
        throw StateError('No se pudo guardar la actividad diaria');
      }
    }).catchError((Object error) {
      debugPrint('DAILY PLAY: $error');
    });
    return _writes;
  }

  static Future<List<String>> days() async {
    await _writes;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(key) ?? <String>[];
  }
}
