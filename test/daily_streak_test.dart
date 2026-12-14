import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/room/room_state.dart';
import 'package:pausabox/room/room_store.dart';
import 'package:pausabox/services/daily_play.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Cada día consecutivo entrega un mueble mejor y solo una vez', () {
    final now = DateTime(2026, 12, 15);
    final initial = RoomState.initial({});
    final state = initial.syncStreak([
      '2026-12-15', '2026-12-13', '2026-12-14', '2026-12-14',
    ], now);
    expect(state.streakCount, 3);
    expect(state.bestStreak, 3);
    expect(state.streakPlayedToday(now), isTrue);
    expect(state.furniture.skip(initial.furniture.length).map((f) => f.kind),
        ['cactus', 'rug', 'lamp']);
    expect(state.furniture.last.cell, isNull);
    expect(state.valid, isTrue);
    expect(state.coins, initial.coins);
    final restored = RoomState.fromJson(state.toJson());
    final duplicate = restored.syncStreak(['2026-12-15'], now);
    expect(duplicate.furniture.length, state.furniture.length);
    expect(duplicate.nextId, state.nextId);
    expect(duplicate.streakCount, 3);
  });

  test('El día sin jugar rompe la racha y conserva récord y regalos', () {
    final first = RoomState.initial({}).syncStreak([
      '2026-12-13', '2026-12-14', '2026-12-15',
    ], DateTime(2026, 12, 15));
    expect(first.activeStreak(DateTime(2026, 12, 16)), 3);
    expect(first.activeStreak(DateTime(2026, 12, 17)), 0);
    final next = first.syncStreak(['2026-12-17'], DateTime(2026, 12, 17));
    expect(next.streakCount, 1);
    expect(next.bestStreak, 3);
    expect(next.furniture.length, first.furniture.length + 1);
    expect(next.furniture.last.kind, 'cactus');
  });

  test('Escala de precios creciente y límite a partir del día 15', () {
    for (var day = 2; day <= 15; day++) {
      expect(RoomState.streakReward(day).price,
          greaterThan(RoomState.streakReward(day - 1).price));
    }
    expect(RoomState.streakReward(100).id, RoomState.streakReward(15).id);
  });

  test('Inventario lleno convierte el premio en monedas', () {
    final initial = RoomState.initial({});
    final full = initial.copy(
      furniture: [...initial.furniture, for (var i = 3; i < 180; i++) RoomFurniture(i, 'cactus', null)],
      nextId: 180,
    );
    final next = full.syncStreak(['2026-12-15'], DateTime(2026, 12, 15));
    expect(next.regularFurnitureCount, 180);
    expect(next.coins, full.coins + RoomState.streakReward(1).price);
    expect(next.streakCount, 1);
    expect(next.valid, isTrue);
  });

  test('El guardado anterior migra y no cuenta fechas futuras', () {
    final json = RoomState.initial({}).toJson()
      ..remove('streakDay')..remove('streakCount')..remove('bestStreak');
    final restored = RoomState.fromJson(json);
    expect(restored.streakCount, 0);
    expect(restored.syncStreak(['2026-12-16'], DateTime(2026, 12, 15)).streakCount, 0);
  });

  test('Registro diario persistente, sincronización concurrente sin duplicados', () async {
    SharedPreferences.setMockInitialValues({});
    final store = RoomStore();
    final before = await store.load();
    expect(before.streakCount, 0);
    await Future.wait([DailyPlay.record(), DailyPlay.record(), DailyPlay.record()]);
    expect((await DailyPlay.days()).length, 1);
    final results = await Future.wait([store.load(), store.load()]);
    for (final result in results) {
      expect(result.streakCount, 1);
      expect(result.furniture.length, before.furniture.length + 1);
    }
    final saved = await store.load();
    expect(saved.streakCount, 1);
    expect(saved.furniture.length, before.furniture.length + 1);
  });
}
