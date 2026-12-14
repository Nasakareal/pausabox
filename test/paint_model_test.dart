import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pausabox/games/paint_buckets/paint_model.dart';
import 'package:pausabox/games/paint_buckets/paint_progress.dart';
import 'package:pausabox/room/room_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
      'Los niveles generados siempre tienen una ruta válida y conservan las gotas',
      () {
    for (var level = 1; level <= 350; level++) {
      final puzzle = PaintPuzzle.generate(level);
      final board = PaintBoard(puzzle);
      final again = PaintPuzzle.generate(level);
      expect(again.art, puzzle.art);
      expect(again.solution, puzzle.solution);
      for (final move in puzzle.solution) {
        expect(board.select(move), isTrue, reason: 'Nivel $level');
        board.settle();
        expect(board.active, isEmpty);
        final queued = board.lanes
            .expand((lane) => lane)
            .fold<int>(0, (n, bucket) => n + bucket.target);
        expect(
            board.remaining,
            queued +
                board.parked.fold<int>(0, (n, b) => n + b.target - b.filled));
      }
      expect(board.won, isTrue, reason: 'Nivel $level');
    }
  });
  test('Reproducir las elecciones restaura exactamente la partida', () {
    final puzzle = PaintPuzzle.generate(12);
    final moves = puzzle.solution.take(5).toList();
    final board = PaintBoard(puzzle);
    for (final move in moves) {
      board.select(move);
      board.settle();
    }
    final restored = PaintBoard.restore(puzzle, moves);
    expect(restored.cells, board.cells);
    expect(restored.choices, board.choices);
    expect(
        restored.lanes.map((lane) => lane.map((b) => b.id).toList()).toList(),
        board.lanes.map((lane) => lane.map((b) => b.id).toList()).toList());
    expect(restored.select(-1), isFalse);
  });
  test('Solo los niveles nuevos de pintura otorgan monedas al refugio',
      () async {
    SharedPreferences.setMockInitialValues({});
    final store = RoomStore();
    final initial = await store.load();
    await PaintProgress.save(1, [0, 1]);
    expect(await PaintProgress.load(1), [0, 1]);
    await PaintProgress.complete(1);
    expect(await PaintProgress.level(), 2);
    expect(await PaintProgress.load(1), isEmpty);
    expect((await store.load()).coins, initial.coins + 25);
    await PaintProgress.complete(1);
    expect((await store.load()).coins, initial.coins + 25);
  });
}
