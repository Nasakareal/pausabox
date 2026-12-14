import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';

class GateAdState {
  const GateAdState({
    required this.day,
    this.hearts = 3,
    this.processedMistakes = 0,
    this.reviveUsed = false,
    this.reportUsed = false,
    this.lastInterstitialDay = 0,
    this.lastInterstitialAt = 0,
  });

  final int day;
  final int hearts;
  final int processedMistakes;
  final bool reviveUsed;
  final bool reportUsed;
  final int lastInterstitialDay;
  final int lastInterstitialAt;

  static const _prefix = 'pb_school_ads_v33_';

  static Future<GateAdState> load(int day, int todayMistakes) async {
    final prefs = await SharedPreferences.getInstance();
    final lastDay = prefs.getInt('${_prefix}day') ?? 0;
    final lastInterstitialDay = prefs.getInt('${_prefix}interstitial_day') ?? 0;
    final lastInterstitialAt = prefs.getInt('${_prefix}interstitial_at') ?? 0;
    if (day != lastDay) {
      return GateAdState(
        day: day,
        hearts: max(0, 3 - todayMistakes),
        processedMistakes: todayMistakes,
        lastInterstitialDay: lastInterstitialDay,
        lastInterstitialAt: lastInterstitialAt,
      );
    }
    final savedMistakes = prefs.getInt('${_prefix}processed_mistakes') ?? 0;
    if (todayMistakes < savedMistakes) {
      return GateAdState(
        day: day,
        reviveUsed: prefs.getBool('${_prefix}revive_used') ?? false,
        reportUsed: prefs.getBool('${_prefix}report_used') ?? false,
        lastInterstitialDay: lastInterstitialDay,
        lastInterstitialAt: lastInterstitialAt,
      );
    }
    final savedHearts =
        prefs.getInt('${_prefix}hearts') ?? max(0, 3 - todayMistakes);
    return GateAdState(
      day: day,
      hearts: max(0, savedHearts - (todayMistakes - savedMistakes)),
      processedMistakes: todayMistakes,
      reviveUsed: prefs.getBool('${_prefix}revive_used') ?? false,
      reportUsed: prefs.getBool('${_prefix}report_used') ?? false,
      lastInterstitialDay: lastInterstitialDay,
      lastInterstitialAt: lastInterstitialAt,
    );
  }

  GateAdState mistake() => copyWith(
    hearts: max(0, hearts - 1),
    processedMistakes: processedMistakes + 1,
  );

  GateAdState revive() => reviveUsed
      ? this
      : copyWith(hearts: min(3, hearts + 1), reviveUsed: true);

  GateAdState claimReport() => copyWith(reportUsed: true);

  GateAdState restartDay() => copyWith(hearts: 3, processedMistakes: 0);

  GateAdState nextDay(int nextDay) => GateAdState(
    day: nextDay,
    lastInterstitialDay: lastInterstitialDay,
    lastInterstitialAt: lastInterstitialAt,
  );

  bool canShowInterstitial(DateTime now) =>
      day >= 3 &&
      day % 3 == 0 &&
      day != lastInterstitialDay &&
      now.millisecondsSinceEpoch - lastInterstitialAt >= 10 * 60 * 1000;

  GateAdState markInterstitial(DateTime now) => copyWith(
    lastInterstitialDay: day,
    lastInterstitialAt: now.millisecondsSinceEpoch,
  );

  GateAdState copyWith({
    int? hearts,
    int? processedMistakes,
    bool? reviveUsed,
    bool? reportUsed,
    int? lastInterstitialDay,
    int? lastInterstitialAt,
  }) => GateAdState(
    day: day,
    hearts: hearts ?? this.hearts,
    processedMistakes: processedMistakes ?? this.processedMistakes,
    reviveUsed: reviveUsed ?? this.reviveUsed,
    reportUsed: reportUsed ?? this.reportUsed,
    lastInterstitialDay: lastInterstitialDay ?? this.lastInterstitialDay,
    lastInterstitialAt: lastInterstitialAt ?? this.lastInterstitialAt,
  );

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.setInt('${_prefix}day', day),
      prefs.setInt('${_prefix}hearts', hearts),
      prefs.setInt('${_prefix}processed_mistakes', processedMistakes),
      prefs.setBool('${_prefix}revive_used', reviveUsed),
      prefs.setBool('${_prefix}report_used', reportUsed),
      prefs.setInt('${_prefix}interstitial_day', lastInterstitialDay),
      prefs.setInt('${_prefix}interstitial_at', lastInterstitialAt),
    ]);
  }
}
