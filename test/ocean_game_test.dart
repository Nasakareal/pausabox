import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pausabox/games/ocean/ocean_model.dart';
import 'package:pausabox/games/ocean/ocean_progress.dart';
import 'package:pausabox/room/room_store.dart';

OceanEngine engine() => OceanEngine(1)..resize(const Size(360, 560));
OceanFish atPlayer(OceanEngine g, double radius) =>
    OceanFish(g.position, radius, Offset.zero, 0, 0);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('El pez crece al comer y las presas cuentan hacia la meta', () {
    final g = engine();
    g.fish.clear();
    final initial = g.radius;
    g.fish.add(atPlayer(g, 5));
    g.step(.016);
    expect(g.eaten, 1);
    expect(g.score, 100);
    expect(g.radius, greaterThan(initial));
    expect(g.radius - initial, lessThan(.4));
    for (var i = 1; i < g.goal; i++) {
      g.fish.clear();
      g.fish.add(atPlayer(g, 5));
      g.step(.016);
    }
    expect(g.status, OceanStatus.won);
    expect(g.progress, 1);
  });
  test('El mapa y la cámara se amplían al superar los hitos', () {
    final g = engine();
    g.fish.clear();
    final firstBounds = g.worldBounds;
    final originalZoom = g.zoom;
    final initial = g.radius;
    for (var i = 0; i < 9; i++) {
      g.fish.clear();
      g.fish.add(atPlayer(g, 5));
      g.step(.016);
    }
    expect(g.growthStage, 0);
    expect(g.worldBounds, firstBounds);
    expect(g.radius - initial, lessThan(4));
    g.fish.add(atPlayer(g, 5));
    g.step(.016);
    expect(g.growthStage, 1);
    expect(g.worldBounds.width, greaterThan(firstBounds.width));
    for (var i = 0; i < 32; i++) {
      g.fish.clear();
      g.fish.add(atPlayer(g, 5));
      g.step(.016);
    }
    expect(g.growthStage, 3);
    expect(g.worldBounds, OceanEngine.fullWorld);
    g.fish.clear();
    for (var i = 0; i < 120; i++) {
      g.fish.clear();
      g.step(.016);
    }
    expect(g.zoom, lessThan(originalZoom));
    expect(g.zoom, closeTo(.55, .03));
    final point = g.position + const Offset(30, -20);
    expect(
      (g.screenToWorld(g.worldToScreen(point)) - point).distance,
      lessThan(.001),
    );
  });
  test('El mundo no depende del tamaño físico de la pantalla', () {
    final g = engine();
    final bounds = g.worldBounds;
    final position = g.position;
    g.resize(const Size(720, 1120));
    expect(g.worldBounds, bounds);
    expect(g.position, position);
    expect(g.unit, 2);
    g.hold(const Offset(719, 560));
    for (var i = 0; i < 200; i++) {
      g.fish.clear();
      g.step(.016);
    }
    g.release();
    expect(g.position.dx, greaterThan(position.dx));
    expect(bounds.contains(g.position), isTrue);
  });
  test('Las especies conservan su tamaño y pasan de amenaza a presa', () {
    final g = engine();
    final other = OceanFish(g.position, 20, Offset.zero, 4, 0);
    expect(g.dangerous(other), isTrue);
    expect(g.edible(other), isFalse);
    g.radius = 24;
    expect(g.edible(other), isTrue);
    expect(other.radius, 20);
  });
  test('Escudo e invulnerabilidad evitan pérdidas repetidas', () {
    final g = engine();
    g.fish.clear();
    g.shield = true;
    g.fish.add(atPlayer(g, 60));
    g.step(.016);
    expect(g.hearts, 3);
    expect(g.shield, isFalse);
    g.fish.add(atPlayer(g, 60));
    g.step(.016);
    expect(g.hearts, 3);
    g.invincible = 0;
    g.step(.016);
    expect(g.hearts, 2);
  });
  test('La reanimación solo se permite una vez', () {
    final g = engine();
    g.hearts = 1;
    g.fish.clear();
    g.fish.add(atPlayer(g, 60));
    g.step(.016);
    expect(g.status, OceanStatus.lost);
    expect(g.revive(), isTrue);
    expect(g.hearts, 2);
    g.status = OceanStatus.lost;
    expect(g.revive(), isFalse);
  });
  test('Los seis biomas aparecen en orden y hay presas iniciales', () {
    expect(
      List.generate(6, (i) => OceanBiome.forLevel(i + 1)).toSet().length,
      6,
    );
    for (var i = 1; i <= 100; i++) {
      final g = OceanEngine(i)..resize(const Size(360, 560));
      expect(g.fish.where(g.edible).length, greaterThanOrEqualTo(6));
      expect(g.goal, inInclusiveRange(55, 100));
    }
  });
  test('El impulso permite embestir un depredador mediano', () {
    final g = engine();
    g.fish.clear();
    g.dash();
    g.fish.add(atPlayer(g, g.radius * 1.3));
    g.step(.016);
    expect(g.hearts, 3);
    expect(g.score, 350);
    expect(g.fish, isEmpty);
  });
  test('Guarda nivel, récord, monedas y trofeo sin duplicación', () async {
    SharedPreferences.setMockInitialValues({OceanProgress.key: 10});
    final store = RoomStore();
    final first = await store.load();
    await OceanProgress.finish(10, 1800);
    await OceanProgress.finish(10, 1200);
    await OceanProgress.finish(20, 9999);
    expect(await OceanProgress.level(), 11);
    expect(await OceanProgress.best(), 1800);
    final after = await store.load();
    expect(after.coins, first.coins + 25);
    expect(after.furniture.where((f) => f.kind == 'award_ocean_10').length, 1);
    expect((await store.load()).coins, after.coins);
  });
}
