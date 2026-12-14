import 'package:shared_preferences/shared_preferences.dart';

class HospitalProgress {
  const HospitalProgress({
    this.day = 1,
    this.index = 0,
    this.points = 0,
    this.correctToday = 0,
    this.allowedToday = 0,
    this.deniedToday = 0,
    this.errorsToday = 0,
    this.total = 0,
    this.streak = 0,
    this.best = 0,
  });
  final int day,
      index,
      points,
      correctToday,
      allowedToday,
      deniedToday,
      errorsToday,
      total,
      streak,
      best;
  static const key = 'pb_hospital_gate_v1_';

  static Future<HospitalProgress> load() async {
    final prefs = await SharedPreferences.getInstance();
    int readField(String name, int fallback) =>
        prefs.getInt('$key$name') ?? fallback;
    return HospitalProgress(
      day: readField('day', 1).clamp(1, 1000000),
      index: readField('index', 0).clamp(0, 1000),
      points: readField('points', 0),
      correctToday: readField('correct', 0),
      allowedToday: readField('allowed', 0),
      deniedToday: readField('denied', 0),
      errorsToday: readField('errors', 0),
      total: readField('total', 0),
      streak: readField('streak', 0),
      best: readField('best', 0),
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    final values = <String, int>{
      'day': day,
      'index': index,
      'points': points,
      'correct': correctToday,
      'allowed': allowedToday,
      'denied': deniedToday,
      'errors': errorsToday,
      'total': total,
      'streak': streak,
      'best': best,
    };
    for (final item in values.entries) {
      await prefs.setInt('$key${item.key}', item.value);
    }
  }

  HospitalProgress decide({required bool correct, required bool allowed}) {
    final next = correct ? streak + 1 : 0;
    return HospitalProgress(
      day: day,
      index: index + 1,
      points: points + (correct ? 130 + (next ~/ 5) * 20 : -45),
      correctToday: correctToday + (correct ? 1 : 0),
      allowedToday: allowedToday + (allowed ? 1 : 0),
      deniedToday: deniedToday + (allowed ? 0 : 1),
      errorsToday: errorsToday + (correct ? 0 : 1),
      total: total + 1,
      streak: next,
      best: next > best ? next : best,
    );
  }

  HospitalProgress nextDay() => HospitalProgress(
    day: day + 1,
    points: points,
    total: total,
    streak: streak,
    best: best,
  );
}
