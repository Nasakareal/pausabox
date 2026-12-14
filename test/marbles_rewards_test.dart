import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/marbles/marbles_engine.dart';
import 'package:pausabox/games/marbles/marbles_reward_gate.dart';

void main() {
  test('cada nivel admite bomba, congelar y continuar una sola vez', () {
    final gate = MarblesRewardGate(7);
    for (final kind in MarblesRewardType.values) {
      expect(gate.availableFor(kind), isTrue);
      expect(gate.claim(kind), isTrue);
      expect(gate.availableFor(kind), isFalse);
      expect(gate.claim(kind), isFalse);
    }
    expect(gate.usedMask, 7);
    gate.changeLevel(7);
    expect(gate.availableFor(MarblesRewardType.bomb), isFalse);
    gate.changeLevel(8);
    for (final kind in MarblesRewardType.values) {
      expect(gate.availableFor(kind), isTrue);
    }
    gate.claim(MarblesRewardType.bomb);
    gate.restore(8, gate.usedMask);
    expect(gate.availableFor(MarblesRewardType.bomb), isFalse);
    expect(gate.availableFor(MarblesRewardType.freeze), isTrue);
    expect(gate.availableFor(MarblesRewardType.continueGame), isTrue);
    gate.restore(8, 0);
    expect(gate.availableFor(MarblesRewardType.bomb), isTrue);
  });

  test('la bomba recompensada explota con una sola canica', () {
    final game = CanicasEngine(level: 1, seed: 31);
    game.balls
      ..clear()
      ..add(MarbleBall(1, 160, connectedToPrevious: false));
    game.spawned = game.totalBalls;
    expect(game.armRewardBomb(), isTrue);
    expect(game.current.kind, MarbleShotKind.bomb);
    game.projectiles.add(
        MarbleProjectile(game.track.position(160), Offset.zero, game.current));
    game.update(.016);
    expect(game.balls, isEmpty);
    expect(game.clearedBalls, 1);
    expect(game.score, greaterThan(0));
  });

  test('el hielo del anuncio detiene la cadena sin bloquear los disparos', () {
    final game = CanicasEngine(level: 1, seed: 6);
    final starting = game.balls.last.distance;
    final first = game.balls.first.distance;
    expect(game.freezeAllFor(7), isTrue);
    for (var i = 0; i < 40; i++) {
      game.update(.02);
    }
    expect(game.balls.last.distance, closeTo(starting, .0001));
    expect(game.balls.first.distance, closeTo(first, .0001));
    expect(game.fire(game.track.launcher + const Offset(100, -180)), isTrue);
    expect(game.projectiles.length, 1);
    expect(game.frozenTime, greaterThan(5));
  });

  test('continuar rescata la cadena del portal sin reiniciar puntos', () {
    final game = CanicasEngine(level: 1, seed: 9);
    game.balls.last.distance = game.track.length - 15;
    game.score = 850;
    game.update(.02);
    expect(game.status, MarbleStatus.lost);
    expect(game.continueAfterReward(), isTrue);
    expect(game.status, MarbleStatus.playing);
    expect(game.score, 850);
    expect(game.balls.last.distance, lessThan(game.track.length * .75));
    expect(game.frozenTime, greaterThan(3));
    game.update(.06);
    expect(game.status, MarbleStatus.playing);
    expect(game.continueAfterReward(), isFalse);
  });
}
