import '../games/coartada/coartada_progress.dart';
import '../games/ocean/ocean_progress.dart';
import '../games/resin_workshop/resin_progress.dart';
import '../games/crowd_runner/crowd_progress.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../games/cat_logic/cat_level.dart';
import '../games/cat_logic/cat_progress.dart';
import '../games/gatekeeper/gate_progress.dart';
import '../games/gatekeeper/gate_model.dart';
import '../games/gatekeeper/gate_ad_state.dart';
import '../games/gatekeeper/hospital_model.dart';
import '../games/gatekeeper/hospital_progress.dart';
import '../games/marbles/marbles_progress.dart';
import '../games/paint_buckets/paint_progress.dart';
import '../games/water_sort/bottle_progress.dart';
import '../games/water_sort/bottle_puzzle.dart';
import 'room_state.dart';
import '../services/daily_play.dart';

class RoomStore {
  static const key = 'pb_room_v1_state';
  static Future<void>? _operations;

  static Future<T> _serialize<T>(Future<T> Function() action) {
    final result = (_operations ?? Future<void>.value()).then((_) => action());
    final tail = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    _operations = tail;
    tail.then((_) {
      if (identical(_operations, tail)) _operations = null;
    });
    return result;
  }
  Future<Map<String, int>> progress() async {
    final result = <String, int>{};
    for (final mode in CatDifficulty.values) {
      result['cat_${mode.name}'] = await CatProgress.unlocked(mode);
    }
    for (final mode in BottleDifficulty.values) {
      result['water_${mode.name}'] =
          await BottleProgress.currentLevel(mode) - 1;
    }
    final school = await GateProgress.load();
    final schoolAds = await GateAdState.load(school.day, school.todayMistakes);
    final schoolComplete =
        school.caseIndex >= GateGenerator.rulesFor(school.day).visitors &&
        schoolAds.hearts > 0;
    result['school'] = school.day - (schoolComplete ? 0 : 1);
    final hospital = await HospitalProgress.load();
    final hospitalComplete =
        hospital.index >= HospitalGenerator.rulesFor(hospital.day).visitors;
    result['hospital'] = hospital.day - (hospitalComplete ? 0 : 1);
    result['marbles'] = await MarblesProgress.unlockedLevel() - 1;
    result['paint'] = await PaintProgress.level() - 1;
    result['ocean'] = await OceanProgress.level() - 1;
    result['crowd'] = await CrowdProgress.level() - 1;
    result['crowd_bonus'] = await CrowdProgress.bonusCount();
    result['resin'] = await ResinProgress.level() - 1;
    result['resin_bonus'] = await ResinProgress.bonusCount();
    result['coartada'] = await CoartadaProgress.totalCompleted();
    return result.map((key, value) => MapEntry(key, value < 0 ? 0 : value));
  }

  Future<RoomState> load() => _serialize(() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    final marks = await progress();
    final base = raw == null
        ? RoomState.initial(marks)
        : RoomState.fromJson(
            Map<String, dynamic>.from(jsonDecode(raw) as Map),
          ).sync(marks);
    final state = base.syncStreak(await DailyPlay.days(), DateTime.now());
    await _save(state);
    return state;
  });

  Future<void> save(RoomState state) => _serialize(() => _save(state));

  Future<void> _save(RoomState state) async {
    if (!state.valid) {
      throw StateError('No se puede guardar una habitación inválida');
    }
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(key, jsonEncode(state.toJson()))) {
      throw StateError('No se pudo guardar la habitación');
    }
  }
}
