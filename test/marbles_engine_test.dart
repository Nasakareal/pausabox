import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/marbles/marbles_engine.dart';

CanicasEngine preparedGame({int level = 1, int seed = 4}) {
  final game = CanicasEngine(level: level, seed: seed);
  game.balls.clear();
  game.spawned = game.totalBalls;
  return game;
}

void main() {
  test('cada recorrido tiene presupuesto de reacción según dificultad', () {
    for (final level in [1, 6, 8, 25, 27, 100]) {
      final game = CanicasEngine(level: level, seed: 4);
      for (final lane in game.lanes) {
        final seconds =
            (lane.track.length - 16 - lane.balls.last.distance) /
            game.speedForLane(lane);
        final difficulty = math.min(1.0, (level - 1) / 25.0);
        final expected = game.track.difficult
            ? 77.0 - 23.0 * difficulty
            : 84.0 - 32.0 * difficulty;
        expect(seconds, closeTo(expected, .001));
      }
    }
  });

  test(
    'los primeros 14 mapas individuales y 8 dobles tienen diseños propios',
    () {
      final singles = <String>{};
      final doubles = <String>{};
      for (var level = 1; level <= 55; level++) {
        final track = MarbleTrack(level: level);
        final signature = List.generate(18, (index) {
          final point = track.position(track.length * index / 17);
          return '${point.dx.toStringAsFixed(1)}:${point.dy.toStringAsFixed(1)}';
        }).join('|');
        if (track.difficult) {
          doubles.add(signature);
        } else {
          singles.add(signature);
        }
        final twin = MarbleTrack(level: level);
        expect(
          twin.position(twin.length * .37),
          track.position(track.length * .37),
        );
        expect(track.launcher, const Offset(200, 320));
        if (track.difficult) {
          expect(MarbleTrack(level: level, lane: 1).launcher, track.launcher);
        }
        expect(track.length, greaterThan(track.difficult ? 1050 : 1850));
      }
      expect(singles.length, greaterThanOrEqualTo(14));
      expect(doubles.length, 8);
    },
  );

  test('detecta grupos y el prisma selecciona color oportuno', () {
    expect(MarbleMatches.range([0, 2, 2, 2, 4], 2), [1, 3]);
    expect(MarbleMatches.range([0, 1], -1), [-1, -1]);
    expect(MarbleMatches.range([], 0), [-1, -1]);
    expect(MarbleMatches.prismColor([0, 2, 2, 1, 1], 3, 4), 2);
    expect(MarbleMatches.prismColor([1, 1, 3], 2, 4), 1);
    expect(MarbleMatches.prismColor([], 0, 4), 4);
  });

  test('no salen triples ya formados al crear la cadena', () {
    for (var seed = 0; seed < 40; seed++) {
      final game = CanicasEngine(level: 1, seed: seed);
      for (var i = 2; i < game.balls.length; i++) {
        expect(
          game.balls[i - 2].color == game.balls[i - 1].color &&
              game.balls[i - 1].color == game.balls[i].color,
          isFalse,
        );
      }
    }
  });

  test('las canicas avanzan y la pausa detiene la simulación', () {
    final game = CanicasEngine(level: 1, seed: 9);
    final previous = game.balls.last.distance;
    game.update(.04);
    expect(game.balls.last.distance, greaterThan(previous));
    game.togglePause();
    final stationary = game.balls.last.distance;
    game.update(.04);
    expect(game.balls.last.distance, stationary);
  });

  test('cambiar munición preserva ambas canicas', () {
    final game = CanicasEngine(level: 2, seed: 12);
    final first = game.current;
    final second = game.next;
    game.swapAmmo();
    expect(game.current, same(second));
    expect(game.next, same(first));
  });

  test('tres canicas contiguas desaparecen con puntuación', () {
    final game = preparedGame();
    game.balls.addAll([
      MarbleBall(1, 79.2, connectedToPrevious: false),
      MarbleBall(1, 97.2),
      MarbleBall(1, 115.2),
    ]);
    game.update(.02);
    expect(game.balls, isEmpty);
    expect(game.score, greaterThan(0));
    expect(game.status, MarbleStatus.won);
  });

  test('el hueco no se cierra empujando hacia el portal', () {
    final game = preparedGame();
    game.balls.addAll([
      MarbleBall(1, 72.0, connectedToPrevious: false),
      MarbleBall(1, 90.0),
      MarbleBall(2, 108.0),
      MarbleBall(2, 126.0),
      MarbleBall(2, 144.0),
      MarbleBall(1, 162.0),
      MarbleBall(1, 180.0),
      MarbleBall(3, 198.0),
    ]);
    game.update(.016);
    expect(game.balls.length, 5);
    expect(game.balls[2].connectedToPrevious, isFalse);
    final frontBefore = game.balls[2].distance;
    game.update(.032);
    expect(
      game.balls[2].distance,
      lessThan(frontBefore),
      reason: 'el bloque delantero debe retroceder',
    );
    expect(
      game.balls[1].distance,
      greaterThan(90),
      reason: 'el tramo trasero puede seguir avanzando',
    );
    for (var i = 0; i < 110 && game.balls.any((ball) => ball.color == 1); i++) {
      game.update(.04);
    }
    expect(
      game.balls.where((ball) => ball.color == 1),
      isEmpty,
      reason: 'al reunirse deben estallar los cuatro rojos',
    );
    expect(game.clearedBalls, 7);
    expect(game.combo, greaterThanOrEqualTo(2));
    expect(game.score, greaterThan(700));
  });

  test('el delantero SE DETIENE y el trasero lo alcanza sin empujarlo', () {
    final game = preparedGame();
    game.balls.addAll([
      MarbleBall(1, 72.0, connectedToPrevious: false),
      MarbleBall(1, 90.0),
      MarbleBall(2, 162.0, connectedToPrevious: false),
      MarbleBall(2, 180.0),
    ]);
    final gapBefore = game.balls[2].distance - game.balls[1].distance;
    final frontBefore = game.balls[2].distance;
    game.update(.08);
    expect(
      game.balls[2].distance,
      closeTo(frontBefore, .01),
      reason: 'no debe continuar hacia el portal',
    );
    expect(
      game.balls[2].distance - game.balls[1].distance,
      lessThan(gapBefore),
    );
    expect(game.balls[2].connectedToPrevious, isFalse);
    for (var i = 0; i < 340 && !game.balls[2].connectedToPrevious; i++) {
      game.update(.04);
    }
    expect(
      game.balls[2].connectedToPrevious,
      isTrue,
      reason: 'el trasero debe reunirse con el delantero parado',
    );
    expect(
      game.balls[2].distance,
      closeTo(frontBefore, .01),
      reason: 'la reconexión no debe desplazar al bloque delantero',
    );
  });

  test('no estallan tres iguales separados por un hueco', () {
    final game = preparedGame();
    game.balls.addAll([
      MarbleBall(3, 72.0, connectedToPrevious: false),
      MarbleBall(3, 147.6, connectedToPrevious: false),
      MarbleBall(3, 165.6),
    ]);
    game.update(.016);
    expect(game.balls.length, 3);
    expect(game.score, 0);
  });

  test('una bomba parte la cadena sin producir triples falsos', () {
    final game = CanicasEngine(level: 2, seed: 42);
    game.balls
      ..clear()
      ..addAll([
        MarbleBall(1, 64.8, connectedToPrevious: false),
        MarbleBall(1, 82.8),
        MarbleBall(2, 100.8),
        MarbleBall(3, 118.8),
        MarbleBall(2, 136.8),
        MarbleBall(1, 154.8),
        MarbleBall(1, 172.8),
      ]);
    game.spawned = game.totalBalls;
    final collision = game.track.position(118.8);
    game.projectiles.add(
      MarbleProjectile(
        collision,
        Offset.zero,
        MarbleAmmo(0, MarbleShotKind.bomb),
      ),
    );
    game.update(.016);
    expect(game.projectiles, isEmpty);
    expect(game.clearedBalls, greaterThan(0));
    for (var i = 1; i < game.balls.length; i++) {
      expect(game.balls[i].distance, greaterThan(game.balls[i - 1].distance));
    }
  });

  test('las nuevas canicas de la entrada no jalan la cadena lejana', () {
    final game = CanicasEngine(level: 1, seed: 16);
    game.balls
      ..clear()
      ..add(MarbleBall(1, 226.8, connectedToPrevious: false));
    game.update(.016);
    expect(game.balls.length, 2);
    game.balls.first.color = 1;
    expect(game.balls[1].retractAcrossGap, isFalse);
    final leadingBefore = game.balls[1].distance;
    game.update(.04);
    expect(game.balls[1].distance, greaterThan(leadingBefore));
  });

  test('el disparo tiene enfriamiento y velocidad', () {
    final game = CanicasEngine(level: 1, seed: 22);
    expect(game.fire(const Offset(200, 190)), isTrue);
    expect(game.projectiles.length, 1);
    expect(game.fire(const Offset(200, 190)), isFalse);
    expect(game.shotsFired, 1);
  });
  test('los niveles difíciles son ocasionales y anuncian dos serpientes', () {
    for (final level in [6, 13, 20, 27, 34]) {
      expect(isMarblesDifficultLevel(level), isTrue);
      final game = CanicasEngine(level: level, seed: 9);
      expect(game.lanes.length, 2);
      expect(game.lanes[0].track.lane, 0);
      expect(game.lanes[1].track.lane, 1);
      expect(game.waiting, game.totalBalls - 2 * marbleInitialDouble);
      expect(game.drainEvents(), contains(MarbleCue.difficult));
      final left = game.lanes[0].track.position(0);
      final right = game.lanes[1].track.position(0);
      expect((left - right).distance, greaterThan(32));
    }
    for (final level in [1, 2, 5, 7, 12, 14, 19]) {
      expect(isMarblesDifficultLevel(level), isFalse);
      expect(CanicasEngine(level: level).lanes.length, 1);
    }
  });

  test('las dos serpientes avanzan de manera independiente', () {
    final game = CanicasEngine(level: 6, seed: 10);
    final first = game.lanes[0].balls.last.distance;
    final second = game.lanes[1].balls.last.distance;
    game.update(.032);
    expect(game.lanes[0].balls.last.distance, greaterThan(first));
    expect(game.lanes[1].balls.last.distance, greaterThan(second));
  });

  test('una serpiente destruida no gana si sigue activa la otra', () {
    final game = CanicasEngine(level: 6, seed: 2);
    game.lanes[0].balls.clear();
    game.lanes[0].spawned = game.lanes[0].totalBalls;
    game.lanes[1].spawned = game.lanes[1].totalBalls;
    game.update(.02);
    expect(game.status, MarbleStatus.playing);
    game.lanes[1].balls.clear();
    game.update(.02);
    expect(game.status, MarbleStatus.won);
  });

  test('pierde si cualquiera de las dos serpientes alcanza el portal', () {
    final game = CanicasEngine(level: 6, seed: 17);
    game.lanes[1].balls
      ..clear()
      ..add(
        MarbleBall(
          2,
          game.lanes[1].track.length - 15,
          connectedToPrevious: false,
        ),
      );
    game.update(.016);
    expect(game.status, MarbleStatus.lost);
  });

  test('una bomba impacta la serpiente elegida sin dañar la otra', () {
    final game = CanicasEngine(level: 6, seed: 22);
    for (final lane in game.lanes) {
      lane.balls
        ..clear()
        ..addAll([
          MarbleBall(2, 90.0, connectedToPrevious: false),
          MarbleBall(0, 108.0),
          MarbleBall(1, 126.0),
          MarbleBall(0, 144.0),
          MarbleBall(1, 162.0),
        ]);
      lane.spawned = lane.totalBalls;
    }
    final before = game.lanes[0].balls.length;
    final target = game.lanes[1].track.position(126);
    game.projectiles.add(
      MarbleProjectile(target, Offset.zero, MarbleAmmo(0, MarbleShotKind.bomb)),
    );
    game.update(.016);
    expect(game.lanes[0].balls.length, before);
    expect(game.lanes[1].balls.length, lessThan(before));
  });

  test('las rutas no se cruzan ni se enciman en los 100 primeros niveles', () {
    for (var level = 1; level <= 100; level++) {
      final routes = <MarbleTrack>[
        MarbleTrack(level: level),
        if (isMarblesDifficultLevel(level)) MarbleTrack(level: level, lane: 1),
      ];
      for (final route in routes) {
        final count = (route.length / 15).ceil();
        final positions = List.generate(
          count + 1,
          (i) => route.position(route.length * i / count),
        );
        for (var i = 0; i < positions.length; i++) {
          for (var j = i + 8; j < positions.length; j++) {
            expect(
              (positions[j] - positions[i]).distance,
              greaterThan(19),
              reason: 'nivel $level, pista ${route.lane}',
            );
          }
        }
      }
      if (routes.length == 2) {
        for (var i = 0; i <= 30; i++) {
          final a = routes[0].position(routes[0].length * i / 30);
          for (var j = 0; j <= 30; j++) {
            final b = routes[1].position(routes[1].length * j / 30);
            expect(
              (a - b).distance,
              greaterThan(32),
              reason: 'las dos pistas no deben cruzarse',
            );
          }
        }
      }
    }
  });

  test('al inicio aparece una sola ayuda y nunca es retroceso', () {
    for (var seed = 0; seed < 25; seed++) {
      final game = CanicasEngine(level: 1, seed: seed);
      final powers = game.balls
          .where((ball) => ball.power != MarblePower.none)
          .map((ball) => ball.power)
          .toList();
      expect(powers, hasLength(1));
      expect(powers.single, isNot(MarblePower.reverse));
      expect(game.current.kind, MarbleShotKind.normal);
      expect(game.next.kind, MarbleShotKind.normal);
    }
  });

  test(
    'las ayudas iniciales pueden aparecer sobre cualquiera de los colores',
    () {
      final colors = <int>{};
      final powers = <MarblePower>{};
      for (var seed = 0; seed < 90; seed++) {
        final game = CanicasEngine(level: 15, seed: seed);
        for (final ball in game.balls.where(
          (ball) => ball.power != MarblePower.none,
        )) {
          colors.add(ball.color);
          powers.add(ball.power);
        }
      }
      expect(colors, {0, 1, 2, 3, 4, 5});
      expect(powers, containsAll([MarblePower.bomb, MarblePower.frost]));
    },
  );

  test('la canica de retroceso activa marcha atras real al formar un trio', () {
    final game = preparedGame();
    game.balls.addAll([
      MarbleBall(2, 79.2, connectedToPrevious: false),
      MarbleBall(2, 97.2, power: MarblePower.reverse),
      MarbleBall(2, 115.2),
      MarbleBall(3, 133.2),
    ]);
    game.update(.016);
    expect(game.reverseTime, greaterThan(2));
    expect(game.drainEvents(), contains(MarbleCue.retract));
    final before = game.balls.last.distance;
    game.update(.06);
    expect(game.balls.last.distance, lessThan(before));
    expect(game.progress, lessThan(0.5));
    game.togglePause();
    final frozen = game.reverseTime;
    game.update(.10);
    expect(game.reverseTime, frozen);
  });

  test(
    'durante retroceso no nacen bolas nuevas y ambos carriles se retiran',
    () {
      final game = CanicasEngine(level: 6, seed: 18);
      game.reverseTime = 2.0;
      final before = [for (final lane in game.lanes) lane.balls.last.distance];
      final spawned = [for (final lane in game.lanes) lane.spawned];
      game.update(.075);
      for (var i = 0; i < game.lanes.length; i++) {
        expect(game.lanes[i].balls.last.distance, lessThan(before[i]));
        expect(game.lanes[i].spawned, spawned[i]);
      }
    },
  );

  test('bomba engarzada en una bola normal destruye las cercanas', () {
    for (var color = 0; color < 6; color++) {
      final game = preparedGame();
      game.balls.addAll([
        MarbleBall((color + 1) % 6, 61.2, connectedToPrevious: false),
        MarbleBall(color, 79.2),
        MarbleBall(color, 97.2, power: MarblePower.bomb),
        MarbleBall(color, 115.2),
        MarbleBall((color + 2) % 6, 133.2),
      ]);
      game.update(.016);
      expect(game.balls, isEmpty, reason: 'color $color');
      expect(game.clearedBalls, 5);
      expect(game.drainEvents(), contains(MarbleCue.bomb));
    }
  });

  test('las explosiones de bomba activan otras bolas con poder', () {
    final game = preparedGame();
    game.balls.addAll([
      MarbleBall(2, 57.6, connectedToPrevious: false, power: MarblePower.frost),
      MarbleBall(1, 75.6),
      MarbleBall(1, 93.6, power: MarblePower.bomb),
      MarbleBall(1, 111.6),
      MarbleBall(0, 129.6, power: MarblePower.bomb),
      MarbleBall(3, 147.6, power: MarblePower.reverse),
    ]);
    game.update(.016);
    expect(game.clearedBalls, 6);
    expect(game.slowTime, greaterThan(0));
    expect(game.reverseTime, greaterThan(0));
    expect(game.drainEvents(), containsAll([MarbleCue.bomb, MarbleCue.frost]));
  });
  test('ninguna canica disparada adquiere poderes al insertarse', () {
    for (var seed = 0; seed < 120; seed++) {
      final game = preparedGame(seed: seed);
      game.balls.addAll([
        MarbleBall(0, 90, connectedToPrevious: false),
        MarbleBall(1, 108),
        MarbleBall(2, 126),
      ]);
      game.projectiles.add(
        MarbleProjectile(
          game.track.position(108),
          Offset.zero,
          MarbleAmmo(3, MarbleShotKind.normal),
        ),
      );
      game.update(.016);
      expect(game.balls.length, 4, reason: 'semilla $seed');
      expect(
        game.balls.every((ball) => ball.power == MarblePower.none),
        isTrue,
      );
      expect(game.reverseTime, 0);
    }
  });

  test('una eliminación sin poder no activa retroceso global', () {
    final game = preparedGame();
    game.balls.addAll([
      MarbleBall(1, 90, connectedToPrevious: false),
      MarbleBall(2, 108),
      MarbleBall(2, 126),
      MarbleBall(2, 144),
      MarbleBall(1, 162),
      MarbleBall(3, 180),
    ]);
    game.update(.016);
    final before = game.balls.last.distance;
    game.update(.032);
    expect(game.reverseTime, 0);
    expect(game.balls.last.distance, lessThan(before));
  });
}
