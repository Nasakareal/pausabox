import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pausabox/room/room_achievements.dart';
import 'package:pausabox/room/room_state.dart';
import 'package:pausabox/room/room_art.dart';
import 'package:pausabox/room/room_store.dart';
import 'package:pausabox/games/marbles/marbles_progress.dart';
import 'package:pausabox/games/gatekeeper/gate_model.dart';
import 'package:pausabox/games/gatekeeper/hospital_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Las colecciones clásicas y de resina contienen sprites únicos', () {
    expect(roomAchievements.length, 60);
    expect(roomAchievementById.length, 60);
    for (final game in [
      'cat',
      'water',
      'school',
      'hospital',
      'marbles',
      'paint',
      'crowd',
      'ocean'
    ]) {
      expect(roomAchievements.where((a) => a.game == game).map((a) => a.target),
          [10, 50, 100, 500, 1000, 5000, 10000]);
    }
    expect(
        roomAchievements.where((a) => a.game == 'resin').map((a) => a.target),
        [1, 2, 3, 4]);
    for (final a in roomAchievements) {
      expect(roomArtKeys, contains(a.id));
      expect(roomSpriteSizes.containsKey(a.id), isTrue);
      expect(roomProduct(a.id).category, 'Trofeos');
      expect(RoomState.initial({}).buy(a.id), isNull);
    }
  });
  test('No concede antes de la meta, ni duplica al repetir o recargar', () {
    final before = RoomState.initial({'marbles': 9});
    expect(before.achievementCount, 0);
    final after = before.sync({'marbles': 10});
    expect(after.achievementCount, 1);
    expect(after.coins, before.coins + 25);
    expect(after.furniture.last.kind, 'award_marbles_10');
    final saved = RoomState.fromJson(after.toJson());
    expect(saved.sync({'marbles': 10}).toJson(), saved.toJson());
    expect(saved.sync({'marbles': 8}).achievementCount, 1);
    final placed =
        saved.place(saved.furniture.last.id, const RoomCell(1, 0), 0)!;
    expect(placed.valid, isTrue);
    expect(placed.sync({'marbles': 50}).achievementCount, 2);
    expect(
        placed
            .sync({'marbles': 50})
            .furniture
            .firstWhere((f) => f.kind == 'award_marbles_10')
            .cell,
        const RoomCell(1, 0));
  });
  test('Concede retrospectivamente y usa la mayor dificultad sin sumarlas', () {
    final initial =
        RoomState.initial({'cat_easy': 8, 'cat_hard': 8, 'water_easy': 100});
    expect(initial.achievementCount, 3);
    final legacy =
        RoomState.initial({}).copy(marks: {'cat_easy': 500, 'cat_hard': 100});
    final migrated = RoomState.fromJson(legacy.toJson()).sync(legacy.marks);
    expect(migrated.achievementCount, 4);
    expect(migrated.coins, legacy.coins);
    expect(migrated.earned, legacy.earned);
  });
  test('Todos los premios se conceden incluso con inventario ordinario lleno',
      () {
    var room = RoomState.initial({}).copy(coins: 100000);
    while (room.regularFurnitureCount < 180) {
      room = room.buy('plant')!;
    }
    final next = room.sync({
      'cat_easy': 10000,
      'water_easy': 10000,
      'school': 10000,
      'hospital': 10000,
      'marbles': 10000,
      'paint': 10000,
      'crowd': 10000,
      'ocean': 10000
    });
    expect(next.achievementCount, 56);
    expect(next.regularFurnitureCount, 180);
    expect(next.valid, isTrue);
    expect(next.buy('plant'), isNull);
    expect(RoomState.fromJson(next.toJson()).sync(next.marks).toJson(),
        next.toJson());
  });
  test('Canicas permite completar nivel 10000 y conservar el premio', () async {
    SharedPreferences.setMockInitialValues({'pb_canicas_v1_unlocked': 10000});
    await MarblesProgress.finish(10000, 100);
    expect(await MarblesProgress.unlockedLevel(), 10001);
    final store = RoomStore();
    final room = await store.load();
    expect(room.furniture.any((f) => f.kind == 'award_marbles_10000'), isTrue);
    expect((await store.load()).achievementCount, 7);
  });
  test(
      'Escuela y Hospital reconocen el día terminado antes de abrir el siguiente',
      () async {
    SharedPreferences.setMockInitialValues({
      'pb_school_gate_v1_day': 10,
      'pb_school_gate_v1_case': GateGenerator.rulesFor(10).visitors,
      'pb_hospital_gate_v1_day': 10,
      'pb_hospital_gate_v1_index': HospitalGenerator.rulesFor(10).visitors,
    });
    final store = RoomStore();
    final first = await store.load();
    expect(first.achievementCount, 2);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('pb_school_gate_v1_day', 11);
    await prefs.setInt('pb_school_gate_v1_case', 0);
    await prefs.setInt('pb_hospital_gate_v1_day', 11);
    await prefs.setInt('pb_hospital_gate_v1_index', 0);
    final after = await store.load();
    expect(after.coins, first.coins);
    expect(after.achievementCount, 2);
  });
}
