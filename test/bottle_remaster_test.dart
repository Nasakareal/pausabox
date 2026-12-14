import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/water_sort/bottle_liquid_geometry.dart';
import 'package:pausabox/games/water_sort/bottle_puzzle.dart';
import 'package:pausabox/games/water_sort/bottle_solver.dart';

void main() {
  test('las rutas generadas resuelven el tablero sin botellas recompensadas',
      () {
    for (final mode in BottleDifficulty.values) {
      for (final level in [1, 2, 5, 12, 30]) {
        final board = BottlePuzzle.create(level, difficulty: mode);
        final replay = board.copy();
        expect(board.solution, isNotEmpty, reason: '${mode.name} $level');
        for (final move in board.solution) {
          expect(replay.canPour(move.source, move.target), isTrue);
          expect(replay.pour(move.source, move.target), isNotNull);
        }
        expect(replay.solved, isTrue, reason: '${mode.name} $level');
        expect(replay.bonusBottleCount, 0);
        expect(replay.sealedCount, replay.goalCount);
      }
    }
  });
  test('la pista comprobada permite resolver un tablero simple', () {
    final board = BottlePuzzle([
      [0, 0, 1, 1],
      [1, 1, 0, 0],
      [2, 2, 2, 2],
      [],
      [],
    ], colorCount: 3);
    for (var i = 0; i < 10 && !board.solved; i++) {
      final hint = findBottleHint(board).move;
      expect(hint, isNotNull);
      expect(board.pour(hint!.source, hint.target), isNotNull);
    }
    expect(board.solved, isTrue);
  });
  test('la superficie horizontal conserva el volumen al rotar', () {
    final r = BottleLiquidGeometry.reservoir;
    for (final tilt in [0.0, .4, -1.2, math.pi / 2, 1.84, -1.84]) {
      for (final fraction in [.1, .25, .5, .75, .95]) {
        final points = BottleLiquidGeometry.fill(fraction, tilt, .7, 1.2);
        expect(BottleLiquidGeometry.area(points),
            closeTo(r.width * r.height * fraction, .5));
        final projections = points
            .map(
                (p) => p.dx * math.sin(tilt) * .7 + p.dy * math.cos(tilt) * 1.2)
            .toList();
        final boundary = projections.reduce(math.min);
        expect(projections.where((v) => (v - boundary).abs() < .001).length,
            greaterThanOrEqualTo(2));
      }
    }
  });
}
