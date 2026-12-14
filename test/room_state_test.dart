import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/room/room_state.dart';

void main() {
  test('El regalo diario entrega 100 monedas una sola vez por día', () {
    final initial = RoomState.initial({});
    final first = initial.claimDailyReward(DateTime(2026, 12, 4, 10));
    expect(first.coins, initial.coins + 100);
    expect(first.dailyRewardAvailable(DateTime(2026, 12, 4, 23)), isFalse);

    final duplicate = first.claimDailyReward(DateTime(2026, 12, 4, 23));
    expect(duplicate.coins, first.coins);
    expect(first.dailyRewardAvailable(DateTime(2026, 12, 5, 9)), isTrue);
  });

  test('La habitación inicial es válida y permite llegar al ordenador', () {
    final room = RoomState.initial({});
    expect(room.size, 4);
    expect(room.valid, isTrue);
    expect(room.approach(room.furniture.first), isNotNull);
    expect(room.path(room.player, const RoomCell(3, 0)), isNull);
    expect(room.path(room.player, const RoomCell(3, 3)), isNotNull);
  });
  test('Las monedas se conceden por progreso nuevo y no por repetirlo', () {
    final room = RoomState.initial({'cat_easy': 5});
    expect(room.coins, 170);
    final next = room.sync({'cat_easy': 7, 'marbles': 2});
    expect(next.coins, 270);
    expect(next.earned, 4);
    expect(next.pendingBonus, 100);
    expect(next.sync({'cat_easy': 7, 'marbles': 2}).coins, 270);
    expect(next.sync({'cat_easy': 3, 'marbles': 0}).coins, 270);
    final bonus = next.claimBonus();
    expect(bonus.coins, 370);
    expect(bonus.pendingBonus, 0);
    expect(bonus.claimBonus().coins, 370);
  });
  test('El inventario conserva los muebles si no hay espacio', () {
    final room = RoomState.initial({}).buy('plant')!;
    final id = room.nextId - 1;
    expect(room.coins, 55);
    expect(room.furniture.last.cell, isNull);
    expect(room.place(id, const RoomCell(3, 0), 0), isNull);
    expect(room.place(id, room.player, 0), isNull);
    final placed = room.place(id, const RoomCell(1, 0), 0)!;
    expect(placed.valid, isTrue);
    expect(placed.place(2, const RoomCell(0, 1), 0), isNull);
    expect(placed.place(0, null, 0), isNull);
    expect(placed.place(id, null, 0)!.furniture.last.cell, isNull);
  });
  test('Girar una cama cambia su huella y respeta los límites', () {
    final room = RoomState.initial({});
    expect(room.place(1, const RoomCell(3, 0), 1), isNull);
    final next = room.place(1, const RoomCell(2, 0), 1)!;
    expect(next.furniture[1].footprint,
        [const RoomCell(2, 0), const RoomCell(3, 0)]);
  });
  test('Ampliaciones y acabados conservan inventario y progreso', () {
    final room = RoomState.initial({}).sync({'marbles': 40});
    final expanded = room.buyTile(const RoomCell(1, -1))!;
    expect(expanded.size, 5);
    expect(expanded.coins, room.coins - 75);
    expect(expanded.tiles.length, 17);
    expect(expanded.furniture, room.furniture);
    final styled = expanded.style(true, 1)!;
    expect(styled.coins, expanded.coins - 180);
    expect(styled.style(true, 0)!.style(true, 1)!.coins, styled.coins);
    final restored = RoomState.fromJson(Map<String, dynamic>.from(
        jsonDecode(jsonEncode(styled.toJson())) as Map));
    expect(restored.toJson(), styled.toJson());
    expect(restored.valid, isTrue);
  });
  test('La bonificación acumulada tiene un límite pero las monedas base no',
      () {
    final room = RoomState.initial({}).sync({'marbles': 100});
    expect(room.coins, 2620);
    expect(room.pendingBonus, 500);
  });
}
