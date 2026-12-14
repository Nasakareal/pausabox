import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/crowd_runner/crowd_model.dart';

void main() {
  test('El combate primero aproxima y después intercambia bajas', () {
    final battle = CrowdBattle(30, 20);
    for (var i = 0; i < 10; i++) {
      battle.tick(.05);
    }
    expect(battle.allies, 30);
    expect(battle.enemies, 20);
    for (var i = 0; i < 120 && !battle.finished; i++) {
      battle.tick(.05);
    }
    expect(battle.finished, isTrue);
    expect(battle.allies, 10);
    expect(battle.enemies, 0);
    expect(battle.casualties, 20);
    expect(battle.defeated, 20);
  });
  test('Una batalla perdida no produce bajas negativas', () {
    final battle = CrowdBattle(2, 500);
    for (var i = 0; i < 40 && !battle.finished; i++) {
      battle.tick(.05);
    }
    expect(battle.allies, 0);
    expect(battle.enemies, 498);
    expect(battle.rally(), 0);
  });
  test('El contraataque elimina enemigos sin consumir aliados', () {
    final battle = CrowdBattle(10, 25);
    expect(battle.rally(), 0);
    for (var i = 0; i < 10; i++) {
      battle.tick(.05);
    }
    expect(battle.rally(), 5);
    expect(battle.allies, 10);
    expect(battle.enemies, 20);
    expect(battle.defeated, 5);
    expect(battle.rally(), 0);
  });
  test('Rescate ofrece refuerzos con un máximo de 999', () {
    const small = CrowdCheckpoint(
        index: 2,
        distance: 20,
        count: 8,
        lane: 0,
        defeated: 0,
        casualties: 0,
        rallyUsed: false);
    const large = CrowdCheckpoint(
        index: 2,
        distance: 20,
        count: 990,
        lane: 0,
        defeated: 0,
        casualties: 0,
        rallyUsed: true);
    expect(small.rescuedCount, 20);
    expect(large.rescuedCount, 999);
  });
}
