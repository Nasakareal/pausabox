import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/room/room_art.dart';
import 'package:pausabox/room/room_state.dart';

void main() {
  test(
      'El catálogo conserva los muebles anteriores y tiene sprites para los nuevos',
      () {
    expect(roomCatalog.map((p) => p.id).toSet().length, roomCatalog.length);
    for (final product in roomCatalog.skip(19)) {
      expect(roomArtKeys, contains(product.id));
    }
    expect(roomProduct('computer').price, 0);
    expect(roomProduct('bed').long, isTrue);
    expect(roomProduct('rug_red').walkable, isTrue);
  });

  test('Comprar y guardar un objeto nuevo conserva las monedas y el inventario',
      () {
    final before = RoomState.initial({}).copy(coins: 1000);
    final after = before.buy('gaming_chair')!;
    expect(after.coins, 680);
    expect(after.furniture.last.kind, 'gaming_chair');
    expect(after.furniture.last.cell, isNull);
    final restored = RoomState.fromJson(after.toJson());
    expect(restored.valid, isTrue);
    expect(restored.furniture.last.kind, 'gaming_chair');
    expect(restored.coins, 680);
  });
}
