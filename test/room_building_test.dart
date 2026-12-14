import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/room/room_state.dart';

void main() {
  test('Compra individual y crecimiento irregular en cuatro direcciones', () {
    final start = RoomState.initial({}).copy(coins: 3000);
    var room = start;
    for (final c in [
      const RoomCell(1, -1),
      const RoomCell(-1, 2),
      const RoomCell(2, 4),
      const RoomCell(4, 2)
    ]) {
      final price = room.expansionPrice;
      final previous = room;
      room = room.buyTile(c)!;
      expect(room.coins, previous.coins - price);
      expect(room.tiles.length, previous.tiles.length + 1);
      expect(room.valid, isTrue);
      expect(room.path(room.player, c), isNotNull);
    }
    expect(room.buyTile(const RoomCell(14, 14)), isNull);
    expect(room.buyTile(const RoomCell(1, -1)), isNull);
    expect(room.copy(coins: 0).buyTile(const RoomCell(1, -2)), isNull);
  });
  test('Pisos por casilla, paredes compartidas y persistencia', () {
    final room = RoomState.initial({}).copy(coins: 2000);
    final styled = room.unlockStyle(true, 4)!.unlockStyle(false, 2)!;
    final painted = styled.paintFloor(const RoomCell(1, 0), 4)!;
    expect(painted.floorAt(const RoomCell(1, 0)), 4);
    expect(painted.floorAt(const RoomCell(2, 0)), 0);
    expect(painted.paintFloor(const RoomCell(1, 0), 9), isNull);
    final walled = painted.paintWall(const RoomCell(1, 0), 1, 2)!;
    expect(walled.wallAt(const RoomCell(1, 0), 1), 2);
    expect(walled.wallAt(const RoomCell(2, 0), 3), 2);
    expect(walled.neighbors(const RoomCell(1, 0)),
        isNot(contains(const RoomCell(2, 0))));
    expect(walled.valid, isTrue);
    final restored = RoomState.fromJson(walled.toJson());
    expect(restored.toJson(), walled.toJson());
    expect(
        restored
            .paintWall(const RoomCell(2, 0), 3, -1)!
            .wallAt(const RoomCell(1, 0), 1),
        isNull);
    expect(styled.unlockStyle(true, 4)!.coins, styled.coins);
  });
  test(
      'Migra habitación cuadrada de versión anterior conservando monedas y acabados',
      () {
    final old = RoomState.initial({}).copy(coins: 1000).style(true, 1)!;
    final json = old.toJson();
    json['version'] = 1;
    json['tier'] = 2;
    json.remove('tiles');
    json.remove('tileFloors');
    json.remove('wallPanels');
    final room = RoomState.fromJson(json);
    expect(room.tiles.length, 36);
    expect(room.coins, old.coins);
    expect(room.floorAt(const RoomCell(5, 5)), 1);
    expect(room.furniture.map((f) => f.toJson()).toList(),
        old.furniture.map((f) => f.toJson()).toList());
    expect(room.valid, isTrue);
  });
  test('Una puerta abierta permite caminar entre habitaciones', () {
    final room =
        RoomState.initial({}).copy(coins: 1000).unlockStyle(false, 11)!;
    final door = room.paintWall(const RoomCell(1, 0), 1, 11)!;
    expect(
        door.neighbors(const RoomCell(1, 0)), contains(const RoomCell(2, 0)));
    expect(door.valid, isTrue);
  });
  test('No se construye una pared que cierre el único acceso al computador',
      () {
    final room = RoomState.initial({});
    final one = room.paintWall(const RoomCell(0, 0), 1, 0)!;
    expect(one.paintWall(const RoomCell(0, 0), 2, 0), isNull);
  });
}
