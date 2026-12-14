import 'package:shared_preferences/shared_preferences.dart';

class GateProgress {
  const GateProgress({
    this.day = 1,
    this.caseIndex = 0,
    this.points = 0,
    this.todayCorrect = 0,
    this.todayAllowed = 0,
    this.todayDenied = 0,
    this.todayMistakes = 0,
    this.dayPoints = 0,
    this.totalVisitors = 0,
    this.streak = 0,
    this.bestStreak = 0,
  });

  final int day;
  final int caseIndex;
  final int points;
  final int todayCorrect;
  final int todayAllowed;
  final int todayDenied;
  final int todayMistakes;
  final int dayPoints;
  final int totalVisitors;
  final int streak;
  final int bestStreak;

  static const _prefix = 'pb_school_gate_v1_';

  static Future<GateProgress> load() async {
    final prefs = await SharedPreferences.getInstance();
    int readInt(String field, int fallback) =>
        prefs.getInt('$_prefix$field') ?? fallback;
    return GateProgress(
      day: readInt('day', 1) < 1 ? 1 : readInt('day', 1),
      caseIndex: readInt('case', 0) < 0 ? 0 : readInt('case', 0),
      points: readInt('points', 0),
      todayCorrect: readInt('correct', 0),
      todayAllowed: readInt('allowed', 0),
      todayDenied: readInt('denied', 0),
      todayMistakes: readInt('mistakes', 0),
      dayPoints: readInt('day_points', 0),
      totalVisitors: readInt('visitors', 0),
      streak: readInt('streak', 0),
      bestStreak: readInt('best', 0),
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.setInt('${_prefix}day', day),
      prefs.setInt('${_prefix}case', caseIndex),
      prefs.setInt('${_prefix}points', points),
      prefs.setInt('${_prefix}correct', todayCorrect),
      prefs.setInt('${_prefix}allowed', todayAllowed),
      prefs.setInt('${_prefix}denied', todayDenied),
      prefs.setInt('${_prefix}mistakes', todayMistakes),
      prefs.setInt('${_prefix}day_points', dayPoints),
      prefs.setInt('${_prefix}visitors', totalVisitors),
      prefs.setInt('${_prefix}streak', streak),
      prefs.setInt('${_prefix}best', bestStreak),
    ]);
  }

  GateProgress decide({required bool correct, required bool admitted}) {
    final nextStreak = correct ? streak + 1 : 0;
    final delta = correct ? 100 + (nextStreak ~/ 5) * 10 : -30;
    return GateProgress(
      day: day,
      caseIndex: caseIndex + 1,
      points: points + delta,
      dayPoints: dayPoints + delta,
      todayCorrect: todayCorrect + (correct ? 1 : 0),
      todayAllowed: todayAllowed + (admitted ? 1 : 0),
      todayDenied: todayDenied + (admitted ? 0 : 1),
      todayMistakes: todayMistakes + (correct ? 0 : 1),
      totalVisitors: totalVisitors + 1,
      streak: nextStreak,
      bestStreak: nextStreak > bestStreak ? nextStreak : bestStreak,
    );
  }

  GateProgress restartDay() => GateProgress(
    day: day,
    points: points - dayPoints,
    totalVisitors: maxVisitorsBeforeToday,
    streak: 0,
    bestStreak: bestStreak,
  );

  int get maxVisitorsBeforeToday =>
      totalVisitors - caseIndex < 0 ? 0 : totalVisitors - caseIndex;

  GateProgress nextDay() => GateProgress(
    day: day + 1,
    points: points,
    totalVisitors: totalVisitors,
    streak: streak,
    bestStreak: bestStreak,
  );
}
