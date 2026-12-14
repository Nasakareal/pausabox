import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/paint_buckets/paint_game_page.dart';
import 'package:pausabox/games/paint_buckets/paint_model.dart';
import 'package:pausabox/games/paint_buckets/paint_progress.dart';
import 'package:pausabox/games/paint_buckets/sand_artwork.dart';
import 'package:pausabox/games/paint_buckets/sand_stage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('La tarjeta completa contiene arena y las paletas son válidas', () {
    final titles = <String>{};
    for (var level = 1; level <= SandArtwork.all.length; level++) {
      final puzzle = PaintPuzzle.generate(level);
      expect(puzzle.width, SandArtwork.size * 3);
      expect(puzzle.height, SandArtwork.size * 3);
      expect(puzzle.total, greaterThan(300));
      expect(puzzle.total, puzzle.art.length);
      expect(puzzle.art.every((c) => c >= 0), isTrue);
      expect(puzzle.fullCard, isTrue);
      expect(
          PaintPuzzle.generateSilhouette(level).total, lessThan(puzzle.total));
      expect(puzzle.art.every((c) => c >= -1 && c < puzzle.palette.length),
          isTrue);
      expect(PaintBoard(puzzle).collected, 0);
      titles.add(puzzle.title);
    }
    expect(titles.length, 12);
  });

  test('La extracción por grupos equivale a la extracción individual', () {
    final rng = Random(91);
    for (var level = 1; level <= 36; level++) {
      final puzzle = PaintPuzzle.forVersion(level, 7);
      final single = PaintBoard(puzzle);
      final animated = PaintBoard(puzzle);
      while (!single.won && !single.stuck) {
        final valid = [
          for (var i = 0; i < single.lanes.length; i++)
            if (single.lanes[i].isNotEmpty) i
        ];
        final lane = valid[rng.nextInt(valid.length)];
        expect(single.select(lane), isTrue);
        expect(animated.select(lane), isTrue);
        while (single.drainOne()) {}
        while (true) {
          final before = List<int>.of(animated.cells);
          final drain = animated.peekDrain(maxCells: 12);
          expect(animated.cells, before);
          if (drain == null) break;
          final oldCount = animated.remaining;
          animated.applyDrain(drain);
          expect(animated.remaining, oldCount - drain.indices.length);
        }
        expect(animated.cells, single.cells);
        expect(animated.active.map((b) => '${b.id}:${b.filled}'),
            single.active.map((b) => '${b.id}:${b.filled}'));
        expect(animated.won, single.won);
        expect(animated.stuck, single.stuck);
      }
    }
  });

  test('Las partidas antiguas mantienen su generador y las nuevas su versión',
      () async {
    SharedPreferences.setMockInitialValues({
      'pb_paint_v1_moves_1': ['0']
    });
    expect(await PaintProgress.useLegacy(1), isTrue);
    await PaintProgress.save(1, []);
    expect(await PaintProgress.useLegacy(1), isTrue);
    expect(PaintPuzzle.generateLegacy(1).width, 6);
    await PaintProgress.resetWithNewArt(1);
    expect(await PaintProgress.useLegacy(1), isFalse);
    expect(await PaintProgress.load(1), isEmpty);
    await PaintProgress.complete(1);
    expect(await PaintProgress.level(), 2);
    expect(await PaintProgress.useLegacy(2), isFalse);
    await PaintProgress.save(2, [0]);
    expect(await PaintProgress.useLegacy(2), isFalse);
  });

  testWidgets('Pintura Pop guarda la selección y ejecuta la animación',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(500, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(
        home: PaintGamePage(generateInBackground: false)));
    await tester.pumpAndSettle();
    final stage = find.byType(SandStage);
    expect(stage, findsOneWidget);
    expect(find.text('Fresa'), findsOneWidget);
    final puzzle = PaintPuzzle.generate(1);
    final first = puzzle.solution.first;
    final lane = find.byKey(ValueKey('paint-lane-$first'));
    final expected = PaintBoard.restore(puzzle, [-(first + 2)]);
    final percent = (expected.collected * 100 / puzzle.total).floor();
    expect(percent, greaterThan(0));
    await tester.ensureVisible(lane);
    final position = Scrollable.of(tester.element(lane)).position;
    await tester.tap(lane);
    await tester.pump();
    position.jumpTo(position.minScrollExtent);
    await tester.pump();
    final maxFrames = (expected.liveTick + 24) * 4;
    for (var frame = 0; frame < maxFrames; frame++) {
      final current = tester.widget<SandStage>(stage);
      if (current.flow == null &&
          current.board.liveTick == expected.liveTick) {
        break;
      }
      await tester.pump(const Duration(milliseconds: 120));
    }
    final finished = tester.widget<SandStage>(stage);
    final actual = finished.board;
    expect(await PaintProgress.load(1), [-(first + 2)]);
    expect(finished.flow, isNull, reason: 'La animación debe terminar');
    expect(actual.liveTick, expected.liveTick);
    expect(actual.collected, expected.collected,
        reason: 'Arena recogida tras ${actual.liveTick} pasos; '
            'esperados ${expected.liveTick}');
    expect(actual.cells, expected.cells);
    expect(find.text('$percent% limpio'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
