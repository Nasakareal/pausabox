import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/paint_buckets/belt_geometry.dart';
import 'package:pausabox/games/paint_buckets/paint_model.dart';
import 'package:pausabox/games/paint_buckets/sand_flow.dart';

void main() {
  test('La cinta avanza a la izquierda y regresa por la derecha', () {
    expect(BeltGeometry.center(0, 100), lessThan(BeltGeometry.center(0, 0)));
    expect(
        BeltGeometry.center(0, BeltGeometry.periodMs * .1), greaterThan(300));
    expect(BeltGeometry.center(0, BeltGeometry.periodMs.toDouble()),
        BeltGeometry.center(0, 0));
  });

  test('Recogida local, capacidad por intervalo y restauración determinista',
      () {
    for (var level = 1; level <= 12; level++) {
      final puzzle = PaintPuzzle.forVersion(level, 8);
      var board = PaintBoard(puzzle);
      for (final lane in puzzle.solution) {
        expect(board.select(lane), isTrue);
        final bucket = board.active.single;
        final flow =
            SandFlow.plan(board, board.beltSlots, board.beltSlots[bucket.id]!);
        final batches = <(int, int), int>{};
        for (final release in flow.releases) {
          final step = release.start ~/ BeltGeometry.stepMs;
          final (first, last) = BeltGeometry.columns(
              release.slot, board.beltTick + step, puzzle.width);
          expect(release.origin! % puzzle.width, inInclusiveRange(first, last));
          final key = (step, release.bucket.id);
          batches[key] = (batches[key] ?? 0) + 1;
        }
        expect(batches.values.every((n) => n <= BeltGeometry.batch), isTrue);
        final expected = board.copy()..settle();
        expect(flow.result.cells, expected.cells);
        expect(flow.result.beltTick, expected.beltTick);
        expect(flow.result.beltSlots, expected.beltSlots);
        expect(flow.result.active, isEmpty);
        board = flow.result;
      }
      expect(board.won, isTrue);
      final restored = PaintBoard.restore(puzzle, board.choices);
      expect(restored.cells, board.cells);
      expect(restored.beltTick, board.beltTick);
    }
  });
}
