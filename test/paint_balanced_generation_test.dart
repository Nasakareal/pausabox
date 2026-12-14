import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/paint_buckets/paint_model.dart';
import 'package:pausabox/games/paint_buckets/paint_progress.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('La generación equilibrada conserva la arena y la solución gratuita',
      () {
    for (var level = 1; level <= 100; level++) {
      final puzzle = PaintPuzzle.generate(level);
      expect(puzzle.version, PaintPuzzle.latestVersion);
      expect(puzzle.lanes.length, 3);
      final old = PaintPuzzle.forVersion(level, 6);
      expect(puzzle.width, old.width * 3);
      expect(puzzle.height, old.height * 3);
      expect(puzzle.total, old.total * 9);
      expect(puzzle.palette.length, old.palette.length);
      final supply = List<int>.filled(puzzle.colorCount, 0);
      final demand = List<int>.filled(puzzle.colorCount, 0);
      for (final c in puzzle.art) {
        supply[c]++;
      }
      for (final bucket in puzzle.lanes.expand((lane) => lane)) {
        expect(bucket.capacity, PaintPuzzle.uniformCapacity);
        expect(bucket.target, inInclusiveRange(1, bucket.capacity));
        demand[bucket.color] += bucket.target;
      }
      expect(demand, supply);
      final board = PaintBoard(puzzle);
      expect(board.hasVerifiedRoute, isTrue);
      for (final lane in puzzle.solution) {
        expect(board.select(lane), isTrue);
        board.settle();
        expect(board.active, isEmpty);
        expect(board.parked, isEmpty);
      }
      expect(board.won, isTrue);
    }
  });

  test(
      'La ruta generada funciona sin aparcar cubetas con tres o nueve espacios',
      () {
    for (var level = 1; level <= 12; level++) {
      for (final extra in [0, 6]) {
        final puzzle = PaintPuzzle.generate(level);
        final board = PaintBoard(puzzle, extraSlots: extra);
        for (final lane in puzzle.solution) {
          expect(board.select(lane), isTrue);
          board.settle();
          expect(board.parked, isEmpty);
          expect(board.active, isEmpty);
        }
        expect(board.won, isTrue);
      }
    }
  });

  test(
      'Una partida bloqueada puede volver a una ruta comprobada sin otro anuncio',
      () {
    final random = Random(831);
    var blocked = 0;
    for (var level = 1; level <= 12; level++) {
      for (final extra in [0, 6]) {
        final puzzle = PaintPuzzle.forVersion(level, 8);
        final board = PaintBoard(puzzle, extraSlots: extra);
        while (!board.won && !board.stuck) {
          final lanes = [
            for (var i = 0; i < board.lanes.length; i++)
              if (board.lanes[i].isNotEmpty) i
          ];
          board.select(lanes[random.nextInt(lanes.length)]);
          board.settle();
        }
        if (board.won) continue;
        blocked++;
        final checkpoint = board.safeCheckpoint();
        expect(checkpoint, board.choices.take(checkpoint.length).toList());
        expect(checkpoint.length, lessThan(board.choices.length));
        final restored =
            PaintBoard.restore(puzzle, checkpoint, extraSlots: extra);
        expect(restored.extraSlots, extra);
        expect(restored.hasVerifiedRoute, isTrue);
        expect(restored.stuck, isFalse);
      }
    }
    expect(blocked, greaterThan(0));
  });

  test('La versión anterior conserva su partida y los anuncios al migrar',
      () async {
    final old = PaintPuzzle.forVersion(1, 4);
    final moves = old.solution.take(3).toList();
    SharedPreferences.setMockInitialValues({
      'pb_paint_art_version_1': 4,
      'pb_paint_v1_moves_1': moves.map((i) => '$i').toList(),
      'pb_paint_extra_slots_1': 6,
    });
    expect(await PaintProgress.artVersion(1), 4);
    expect(await PaintProgress.load(1), moves);
    await PaintProgress.resetWithNewArt(1);
    expect(await PaintProgress.artVersion(1), PaintPuzzle.latestVersion);
    expect(await PaintProgress.extraSlots(1), 6);
    expect(await PaintProgress.load(1), isEmpty);
  });
}
