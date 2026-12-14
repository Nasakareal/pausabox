import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/paint_buckets/paint_game_page.dart';
import 'package:pausabox/games/paint_buckets/paint_model.dart';
import 'package:pausabox/games/paint_buckets/paint_progress.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Los fondos son arena y la selección extra se conserva al restaurar',
      () {
    final puzzle = PaintPuzzle.generate(1);
    expect(puzzle.total, 144 * 144);
    final board = PaintBoard(puzzle);
    expect(board.slotCapacity, 3);
    for (var extra = 1; extra <= 6; extra++) {
      expect(board.unlockSlot(), isTrue);
      expect(board.slotCapacity, 3 + extra);
    }
    expect(board.unlockSlot(), isFalse);
    expect(board.copy().slotCapacity, 9);
    for (final lane in puzzle.solution.take(4)) {
      expect(board.select(lane), isTrue);
      board.settle();
    }
    final restored = PaintBoard.restore(puzzle, board.choices, extraSlots: 6);
    expect(restored.cells, board.cells);
    expect(restored.slotCapacity, 9);
  });

  test('El espacio extra permite continuar una partida bloqueada', () {
    final puzzle = PaintPuzzle.forVersion(1, 3);
    final board = PaintBoard.restore(puzzle, [2, 2, 2, 2]);
    expect(board.stuck, isTrue);
    expect(board.select(0), isFalse);
    expect(board.unlockSlot(), isTrue);
    expect(board.stuck, isFalse);
    expect(board.select(0), isTrue);
    board.settle();
    final restored = PaintBoard.restore(puzzle, board.choices, extraSlots: 1);
    expect(restored.cells, board.cells);
    expect(restored.active.map((b) => b.id), board.active.map((b) => b.id));
  });

  test('Una cubeta solamente extrae arena expuesta desde abajo', () {
    final puzzle = PaintPuzzle.forVersion(1, 7);
    final board = PaintBoard(puzzle);
    for (final move in puzzle.solution) {
      expect(board.select(move), isTrue);
      while (true) {
        final drain = board.peekDrain(maxCells: 1);
        if (drain == null) break;
        final index = drain.origins.single;
        expect(board.exposed, contains(index));
        for (var i = index + puzzle.width;
            i < board.cells.length;
            i += puzzle.width) {
          expect(board.cells[i], -1);
        }
        board.applyDrain(drain);
      }
    }
    expect(board.won, isTrue);
  });

  test('Se conserva versión 2 si hay movimientos y se migra al reiniciar',
      () async {
    SharedPreferences.setMockInitialValues({
      'pb_paint_art_version_1': 2,
      'pb_paint_v1_moves_1': ['0'],
      'pb_paint_extra_slots_1': 1,
    });
    expect(await PaintProgress.artVersion(1), 2);
    expect(await PaintProgress.extraSlots(1), 1);
    await PaintProgress.resetWithNewArt(1);
    expect(await PaintProgress.artVersion(1), PaintPuzzle.latestVersion);
    expect(await PaintProgress.extraSlots(1), 1);
    expect(await PaintProgress.load(1), isEmpty);
    await PaintProgress.complete(1);
    expect(await PaintProgress.extraSlots(1), 0);
    expect(await PaintProgress.extraSlots(2), 0);
  });

  test('Los espacios anteriores se conservan y el nuevo máximo persiste',
      () async {
    SharedPreferences.setMockInitialValues({'pb_paint_extra_slots_1': 2});
    expect(await PaintProgress.extraSlots(1), 2);
    await PaintProgress.saveExtraSlots(1, 6);
    expect(await PaintProgress.extraSlots(1), 6);
    await PaintProgress.save(1, []);
    expect(await PaintProgress.extraSlots(1), 6);
    await PaintProgress.saveExtraSlots(1, 99);
    expect(await PaintProgress.extraSlots(1), 6);
    await PaintProgress.complete(1);
    expect(await PaintProgress.extraSlots(1), 0);
    expect(await PaintProgress.extraSlots(2), 0);
  });

  testWidgets('Solo un anuncio recompensado abre el espacio y se limita a seis',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    var granted = false;
    var calls = 0;
    await tester
        .pumpWidget(MaterialApp(home: PaintGamePage(generateInBackground: false, watchRewarded: () async {
      calls++;
      return granted;
    })));
    await tester.pumpAndSettle();
    final button = find.byKey(const ValueKey('paint-extra-slot'));
    expect(button, findsOneWidget);
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(await PaintProgress.extraSlots(1), 0);
    expect(find.text('0/3 cubetas'), findsOneWidget);
    granted = true;
    for (var extra = 1; extra <= 6; extra++) {
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(await PaintProgress.extraSlots(1), extra);
      expect(find.text('0/${3 + extra} cubetas'), findsOneWidget);
    }
    expect(button, findsNothing);
    expect(calls, 7);
    expect(tester.takeException(), isNull);
  });
}
