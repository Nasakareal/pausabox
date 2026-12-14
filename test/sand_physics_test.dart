import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/paint_buckets/paint_model.dart';
import 'package:pausabox/games/paint_buckets/sand_physics.dart';
import 'package:pausabox/games/paint_buckets/sand_flow.dart';

void main() {
  test('La arena alta cae hacia ambos lados y conserva su identidad', () {
    final pile =
        SandPile(List<int>.generate(25, (i) => i % 5 == 2 ? 0 : 1), 5, 5);
    final start = pile.positions;
    for (var i = 0; i < 4; i++) {
      expect(pile.take(0), isNotNull);
    }
    final end = pile.positions;
    expect(end.where((p) => p >= 0).length, 21);
    expect(end.where((p) => p >= 0).toSet().length, 21);
    expect(
        List.generate(end.length, (i) => i)
            .any((i) => end[i] >= 0 && start[i] % 5 < end[i] % 5),
        isTrue);
    expect(
        List.generate(end.length, (i) => i)
            .any((i) => end[i] >= 0 && start[i] % 5 > end[i] % 5),
        isTrue);
    final heights = pile.heights;
    for (var i = 1; i < heights.length; i++) {
      expect((heights[i] - heights[i - 1]).abs(),
          lessThanOrEqualTo(SandPile.maxSlope));
    }
  });

  test('La física, la animación y el guardado llegan al mismo estado', () {
    final random = Random(281);
    var lateralMoves = 0;
    for (var level = 1; level <= 24; level++) {
      final puzzle = PaintPuzzle.forVersion(level, 8);
      for (final guided in [true, false]) {
        var board = PaintBoard(puzzle, extraSlots: guided ? 0 : 6);
        while (!board.won && !board.stuck) {
          final valid = [
            for (var i = 0; i < board.lanes.length; i++)
              if (board.lanes[i].isNotEmpty) i
          ];
          final lane = guided
              ? puzzle.solution[board.choices.length]
              : valid[random.nextInt(valid.length)];
          expect(board.select(lane), isTrue);
          final slots = {
            for (var i = 0; i < board.active.length; i++) board.active[i].id: i
          };
          final flow = SandFlow.plan(board, slots, board.active.length - 1);
          final expected = board.copy()..settle();
          expect(flow.result.cells, expected.cells);
          expect(flow.result.grainPositions, expected.grainPositions);
          expect(flow.releases.map((r) => r.index).toSet().length,
              flow.releases.length);
          expect(flow.releases.length, board.remaining - expected.remaining);
          expect(flow.collectedAt(flow.duration, puzzle.visualGrains),
              flow.releases.length);
          expect(
              flow.releases.every((r) =>
                  r.origin != null &&
                  r.origin! ~/ puzzle.width == puzzle.height - 1),
              isTrue);
          var before = board.grainPositions;
          for (final frame in flow.avalanches) {
            expect(frame.before, before);
            for (var id = 0; id < frame.after.length; id++) {
              if (frame.before[id] >= 0 &&
                  frame.after[id] >= 0 &&
                  frame.before[id] % puzzle.width !=
                      frame.after[id] % puzzle.width) {
                lateralMoves++;
              }
            }
            before = frame.after;
          }
          expect(before, expected.grainPositions);
          final heights = expected.sandHeights;
          for (var i = 1; i < heights.length; i++) {
            expect((heights[i] - heights[i - 1]).abs(), lessThanOrEqualTo(1));
          }
          board = flow.result;
        }
        final restored = PaintBoard.restore(puzzle, board.choices,
            extraSlots: board.extraSlots);
        expect(restored.grainPositions, board.grainPositions);
        if (guided) expect(board.won, isTrue);
      }
    }
    expect(lateralMoves, greaterThan(0));
  });

  test(
      'La versión 6 conserva las partidas guardadas y la 7 duplica la resolución',
      () {
    final old = PaintPuzzle.forVersion(1, 6);
    final fine = PaintPuzzle.forVersion(1, 7);
    expect(old.version, 6);
    expect(old.width, 48);
    expect(old.height, 48);
    expect(fine.width, 96);
    expect(fine.height, 96);
    expect(fine.total, old.total * 4);
    final board = PaintBoard(old);
    for (final lane in old.solution) {
      expect(board.select(lane), isTrue);
      board.settle();
    }
    expect(board.won, isTrue);
  });

  test('La versión 5 permanece disponible para partidas anteriores', () {
    final old = PaintPuzzle.forVersion(1, 5);
    expect(old.version, 5);
    expect(old.granular, isFalse);
    expect(PaintPuzzle.generate(1).granular, isTrue);
    final board = PaintBoard(old);
    for (final lane in old.solution) {
      expect(board.select(lane), isTrue);
      board.settle();
    }
    expect(board.won, isTrue);
  });
}
