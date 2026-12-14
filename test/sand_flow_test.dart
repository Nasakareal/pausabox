import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/paint_buckets/paint_model.dart';
import 'package:pausabox/games/paint_buckets/sand_flow.dart';

List<String> _active(PaintBoard board) =>
    board.active.map((b) => '${b.id}:${b.filled}').toList();

void main() {
  test('La cascada conserva el resultado exacto, incluido el guardado previo',
      () {
    final random = Random(73);
    for (var level = 1; level <= 36; level++) {
      for (final version in [1, 2, 3, 4, 5]) {
        final puzzle = PaintPuzzle.forVersion(level, version);
        for (final solve in [true, false]) {
          var board = PaintBoard(puzzle);
          for (var move = 0; !board.stuck && !board.won; move++) {
            final lanes = [
              for (var i = 0; i < board.lanes.length; i++)
                if (board.lanes[i].isNotEmpty) i
            ];
            final lane = solve
                ? puzzle.solution[move]
                : lanes[random.nextInt(lanes.length)];
            expect(board.select(lane), isTrue);
            final selected = board.copy();
            final slots = {
              for (var i = 0; i < board.active.length; i++)
                board.active[i].id: i
            };
            final flow = SandFlow.plan(board, slots, board.active.length - 1);
            expect(board.cells, selected.cells);
            expect(_active(board), _active(selected));
            final expected = PaintBoard.restore(puzzle, board.choices);
            expect(flow.result.cells, expected.cells);
            expect(_active(flow.result), _active(expected));
            expect(flow.result.won, expected.won);
            expect(flow.result.stuck, expected.stuck);
            expect(
                flow.releases.length, selected.remaining - expected.remaining);
            expect(flow.releases.map((e) => e.index).toSet().length,
                flow.releases.length);
            expect(flow.collectedAt(0, 22), 0);
            expect(flow.collectedAt(flow.duration, 22), flow.releases.length);
            var before = 0.0;
            for (var frame = 0; frame <= 20; frame++) {
              final amount = flow.collectedAt(flow.duration * frame / 20, 22);
              expect(amount, greaterThanOrEqualTo(before));
              before = amount;
            }
            for (final bucket in selected.active) {
              final collected = flow.arrivedFor(bucket.id, flow.duration, 22);
              expect(collected + bucket.filled,
                  lessThanOrEqualTo(bucket.capacity));
              if (flow.finishedAt.containsKey(bucket.id)) {
                expect(collected + bucket.filled, bucket.capacity);
              }
            }
            for (final column in flow.byColumn) {
              for (var i = 1; i < column.length; i++) {
                expect(column[i].index, lessThan(column[i - 1].index));
                expect(column[i].start, greaterThan(column[i - 1].start));
                if (puzzle.fullCard) {
                  expect(
                      column[i].start + 0.00001,
                      greaterThanOrEqualTo(
                          column[i - 1].start + SandRelease.spread));
                }
              }
            }
            board = flow.result;
          }
          if (solve) expect(board.won, isTrue);
        }
      }
    }
  });

  test('La arena puede llegar al noveno espacio del carril', () {
    final puzzle = PaintPuzzle.forVersion(1, 7);
    final board = PaintBoard(puzzle, extraSlots: 6);
    expect(board.select(puzzle.solution.first), isTrue);
    final bucket = board.active.single;
    final flow = SandFlow.plan(board, {bucket.id: 8}, 8);
    expect(flow.entrySlot, 8);
    expect(flow.releases, isNotEmpty);
    expect(flow.releases.every((event) => event.slot == 8), isTrue);
    expect(flow.result.slotCapacity, 9);
    expect(flow.arrivedFor(bucket.id, flow.duration, puzzle.visualGrains),
        bucket.capacity);
  });

  test(
      'Los granos de una porción se desprenden y llegan en instantes diferentes',
      () {
    const release = SandRelease(0, PaintBucket(0, 0, 1), 0, 100, 200);
    expect(release.departure(0, 22), lessThan(release.departure(21, 22)));
    expect(release.arrived(299, 22), 0);
    expect(release.arrived(339, 22), .5);
    expect(release.arrived(378, 22), 1);
  });
}
