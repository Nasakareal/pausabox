import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/room/room_art.dart';
import 'package:pausabox/room/room_scene.dart';
import 'package:pausabox/room/room_state.dart';

void main() {
  test('Los acabados mantienen los índices y tienen vista previa', () {
    expect(roomFloorNames.length, roomFloorPrices.length);
    expect(roomFloorNames.length, roomFloorColors.length);
    expect(roomWallNames.length, roomWallPrices.length);
    expect(roomWallNames.length, roomWallColors.length);
    for (var i = 0; i < roomFloorNames.length; i++) {
      expect(roomArtKeys, contains('floor_$i'));
    }
    for (var i = 0; i < roomWallNames.length; i++) {
      expect(roomArtKeys, contains('wall_${i}_l'));
      expect(roomArtKeys, contains('wall_${i}_r'));
      if (i != 10 && i != 11) expect(roomArtKeys, contains('wall_${i}_flat'));
    }
    expect(roomWallNames[11], 'Puerta abierta');
  });
  test('La proyección tiene una pendiente 2:1 y las paredes son verticales',
      () {
    final p = RoomProjection(const Size(420, 420), 4);
    final base = p.point(0, 0);
    final east = p.point(1, 0);
    final south = p.point(0, 1);
    final top = p.point(0, 0, 70);
    expect(east.dx - base.dx, closeTo(2 * (east.dy - base.dy), .001));
    expect(base.dx - south.dx, closeTo(2 * (south.dy - base.dy), .001));
    expect(top.dx, base.dx);
    expect(base.dy - top.dy, closeTo(70 * p.scale, .001));
  });
  test('Las proporciones de un accesorio son menores que las de un mueble', () {
    final p = RoomProjection(const Size(420, 420), 4);
    const duck = RoomFurniture(1, 'th_012', RoomCell(1, 1));
    const fridge = RoomFurniture(2, 'fridge', RoomCell(2, 2));
    expect(p.bounds(duck).width, lessThan(p.bounds(fridge).width));
    expect(p.bounds(duck).height, lessThan(p.bounds(fridge).height));
    expect(p.hits(duck, p.bounds(duck).center), isTrue);
    expect(roomCatalog.length, greaterThanOrEqualTo(200));
    for (final product in roomCatalog) {
      if (const ['arcade', 'trophy', 'aquarium'].contains(product.id)) continue;
      expect(roomArtKeys, contains(product.id));
      expect(roomSpriteSizes.containsKey(product.id), isTrue);
    }
  });
  test('La compra de muebles y acabados nuevos conserva el guardado', () {
    final before = RoomState.initial({}).copy(coins: 4000);
    final after = before
        .buy('th_012')!
        .unlockStyle(true, roomFloorNames.length - 1)!
        .unlockStyle(false, roomWallNames.length - 1)!;
    final restored = RoomState.fromJson(after.toJson());
    expect(restored.valid, isTrue);
    expect(restored.furniture.last.kind, 'th_012');
    expect(restored.floors, contains(roomFloorNames.length - 1));
    expect(restored.walls, contains(roomWallNames.length - 1));
    expect(restored.coins, after.coins);
  });
}
