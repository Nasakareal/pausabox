import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/paint_buckets/paint_game_page.dart';
import 'package:pausabox/games/paint_buckets/paint_model.dart';
import 'package:pausabox/games/paint_buckets/paint_progress.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Cuatro carriles equilibrados con la misma solución de arena', () {
    for (var level = 1; level <= 100; level++) {
      final previous = PaintPuzzle.forVersion(level, 3);
      final puzzle = PaintPuzzle.forVersion(level, 4);
      expect(previous.lanes.length, 3);
      expect(puzzle.version, 4);
      expect(puzzle.lanes.length, 4);
      expect(puzzle.lanes.every((lane) => lane.isNotEmpty), isTrue);
      expect(puzzle.art, previous.art);
      final lengths = puzzle.lanes.map((lane) => lane.length).toList()..sort();
      expect(lengths.last - lengths.first, lessThanOrEqualTo(1));
      expect(puzzle.solution.take(4).toSet().length, 4);
      expect(PaintPuzzle.forVersion(level, 4).solution, puzzle.solution);
      final board = PaintBoard(puzzle);
      expect(board.slotCapacity, 3);
      for (var i = 0; i < puzzle.solution.length; i++) {
        expect(board.select(puzzle.solution[i]), isTrue);
        expect(board.active.single.id, i);
        board.settle();
        expect(board.active, isEmpty);
      }
      expect(board.won, isTrue);
    }
  });

  test('Una partida de tres carriles conserva sus movimientos y anuncios',
      () async {
    final old = PaintPuzzle.forVersion(1, 3);
    final moves = old.solution.take(3).toList();
    SharedPreferences.setMockInitialValues({
      'pb_paint_art_version_1': 3,
      'pb_paint_v1_moves_1': moves.map((i) => '$i').toList(),
      'pb_paint_extra_slots_1': 5,
    });
    expect(await PaintProgress.artVersion(1), 3);
    final restored = PaintBoard.restore(
        PaintPuzzle.forVersion(1, await PaintProgress.artVersion(1)),
        await PaintProgress.load(1),
        extraSlots: await PaintProgress.extraSlots(1));
    expect(restored.choices, moves);
    expect(restored.lanes.length, 3);
    expect(restored.slotCapacity, 8);
    await PaintProgress.resetWithNewArt(1);
    expect(await PaintProgress.artVersion(1), PaintPuzzle.latestVersion);
    expect(await PaintProgress.load(1), isEmpty);
    expect(await PaintProgress.extraSlots(1), 5);
    await PaintProgress.complete(1);
    expect(await PaintProgress.artVersion(2), PaintPuzzle.latestVersion);
    expect(await PaintProgress.extraSlots(2), 0);
  });

  testWidgets('Los tres carriles aparecen sin anuncios', (tester) async {
    SharedPreferences.setMockInitialValues({});
    var calls = 0;
    await tester
        .pumpWidget(MaterialApp(home: PaintGamePage(generateInBackground: false, watchRewarded: () async {
      calls++;
      return false;
    })));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      expect(find.byKey(ValueKey('paint-lane-$i')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('paint-lane-3')), findsNothing);
    expect(find.text('0/3 cubetas'), findsOneWidget);
    expect(calls, 0);
    expect(tester.takeException(), isNull);
  });
}
