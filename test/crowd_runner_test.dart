import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pausabox/games/crowd_runner/crowd_model.dart';
import 'package:pausabox/games/crowd_runner/crowd_progress.dart';
import 'package:pausabox/room/room_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Las cuatro operaciones conservan cantidades enteras válidas', () {
    expect(const CrowdGate(CrowdOp.add, 12).apply(8), 20);
    expect(const CrowdGate(CrowdOp.subtract, 12).apply(8), 0);
    expect(const CrowdGate(CrowdOp.multiply, 3).apply(20), 60);
    expect(const CrowdGate(CrowdOp.divide, 2).apply(9), 4);
    expect(const CrowdGate(CrowdOp.multiply, 3).apply(900), 999);
  });
  test('Diez mil niveles tienen al menos una ruta ganadora y un jefe', () {
    for (var level = 1; level <= 10000; level++) {
      final stage = CrowdStage.generate(level);
      expect(stage.bestSurvivors, greaterThan(0), reason: 'Nivel $level');
      expect(stage.waves.last.boss, isTrue);
      expect(
          stage.waves.every((w) =>
              w.isGate ? w.gates.length == 2 : w.enemies.every((v) => v > 0)),
          isTrue);
      for (var i = 1; i < stage.waves.length; i++) {
        expect(
            stage.waves[i].distance, greaterThan(stage.waves[i - 1].distance));
      }
    }
  });
  test('Completar nivel 10 entrega el trofeo y monedas una sola vez', () async {
    SharedPreferences.setMockInitialValues({CrowdProgress.key: 10});
    final store = RoomStore();
    final before = await store.load();
    await CrowdProgress.finish(10);
    await CrowdProgress.finish(10);
    expect(await CrowdProgress.level(), 11);
    final after = await store.load();
    expect(after.coins, before.coins + 25);
    expect(after.furniture.where((f) => f.kind == 'award_crowd_10').length, 1);
    expect((await store.load()).coins, after.coins);
  });
}
