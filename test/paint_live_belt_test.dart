import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pausabox/games/paint_buckets/paint_game_page.dart';
import 'package:pausabox/games/paint_buckets/paint_progress.dart';
import 'package:pausabox/games/paint_buckets/paint_model.dart';
import 'package:pausabox/games/paint_buckets/sand_flow.dart';
import 'package:pausabox/games/paint_buckets/belt_geometry.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('La selección sigue habilitada mientras gira la cinta',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
        MaterialApp(home: PaintGamePage(generateInBackground: false, watchRewarded: () async => false)));
    await tester.pumpAndSettle();
    final puzzle = PaintPuzzle.generate(1);
    final first = puzzle.solution.first;
    final second = puzzle.solution.firstWhere((lane) => lane != first);
    final a = find.byKey(ValueKey('paint-lane-$first'));
    final b = find.byKey(ValueKey('paint-lane-$second'));
    await tester.ensureVisible(a);
    await tester.tap(a);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.widget<InkWell>(b).onTap, isNotNull);
    await tester.tap(b);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect((await PaintProgress.load(1)).length, 2);
    expect(tester.takeException(), isNull);
  });

  test('Versión anterior: recogida simultánea con restauración exacta', () {
    final random = Random(71);
    for (var level = 1; level <= 24; level++) {
      final puzzle = PaintPuzzle.forVersion(level, 9);
      var board = PaintBoard(puzzle);
      final buckets = puzzle.lanes.expand((lane) => lane).toList();
      expect(buckets.every((b) => b.capacity == 1152), isTrue);
      expect(buckets.fold<int>(0, (sum, b) => sum + b.target), puzzle.total);
      for (var step = 0; !board.won && step < 10000; step++) {
        while (board.active.length < board.slotCapacity) {
          final lanes = [
            for (var i = 0; i < 4; i++)
              if (board.lanes[i].isNotEmpty) i
          ];
          if (lanes.isEmpty || (board.active.isNotEmpty && random.nextBool())) {
            break;
          }
          expect(
              board.select(lanes[random.nextInt(lanes.length)],
                  recordLive: true),
              isTrue);
        }
        board.prepareLiveBelt();
        if (!board.canSweepLive && !board.hasUnadvancedSelection) continue;
        final flow = SandFlow.plan(board, board.beltSlots, -1);
        expect(flow.duration, PaintBoard.liveChunk * BeltGeometry.stepMs);
        for (final event in flow.releases) {
          final (first, last) = BeltGeometry.columns(
              event.slot,
              board.beltTick + event.start ~/ BeltGeometry.stepMs,
              puzzle.width);
          expect(event.origin! % puzzle.width, inInclusiveRange(first, last));
        }
        expect(flow.collectedAt(flow.duration, puzzle.visualGrains),
            flow.releases.length);
        board = flow.result;
      }
      expect(board.won, isTrue, reason: 'Nivel $level');
      final restored = PaintBoard.restore(puzzle, board.choices);
      expect(restored.won, isTrue);
      expect(restored.cells, board.cells);
      expect(restored.grainPositions, board.grainPositions);
      expect(restored.choices, board.choices);
    }
  });
  test('Arena lenta: extracción local y sin cubetas aparcadas', () {
    for (var level = 1; level <= 24; level++) {
      final puzzle = PaintPuzzle.generate(level);
      var board = PaintBoard(puzzle);
      expect(puzzle.lanes.length, 3);
      for (final lane in puzzle.solution) {
        expect(board.select(lane, recordLive: true), isTrue);
        while (board.canSweepLive || board.hasUnadvancedSelection) {
          final flow = SandFlow.plan(board, board.beltSlots, -1);
          expect(flow.duration, BeltGeometry.stepMs);
          expect(
              flow.releases.length, lessThanOrEqualTo(BeltGeometry.slowBatch));
          for (final release in flow.releases) {
            final (first, last) = BeltGeometry.columns(
                release.slot, board.beltTick, puzzle.width,
                slow: true);
            expect(
                release.origin! % puzzle.width, inInclusiveRange(first, last));
            expect(release.end, lessThan(flow.duration));
          }
          expect(flow.collectedAt(flow.duration, puzzle.visualGrains),
              flow.releases.length);
          board = flow.result;
          expect(board.parked, isEmpty);
        }
        expect(board.active, isEmpty);
      }
      expect(board.won, isTrue);
      expect(PaintBoard.restore(puzzle, board.choices).won, isTrue);
    }
  });

  testWidgets('Pausa y reinicio durante una animación activa', (tester) async {
    SharedPreferences.setMockInitialValues({'pb_paint_extra_slots_1': 2});
    await tester.pumpWidget(
        MaterialApp(home: PaintGamePage(generateInBackground: false, watchRewarded: () async => false)));
    await tester.pumpAndSettle();
    final lane = find.byKey(
        ValueKey('paint-lane-${PaintPuzzle.generate(1).solution.first}'));
    await tester.ensureVisible(lane);
    await tester.tap(lane);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final pause = find.byKey(const ValueKey('paint-pause'));
    final reset = find.byKey(const ValueKey('paint-restart'));
    expect(tester.widget<IconButton>(pause).onPressed, isNotNull);
    await tester.tap(pause);
    await tester.pump();
    expect(find.text('En pausa'), findsOneWidget);
    final progress = find.byType(LinearProgressIndicator);
    final before = tester.widget<LinearProgressIndicator>(progress).value;
    await tester.pump(const Duration(seconds: 2));
    expect(tester.widget<LinearProgressIndicator>(progress).value, before);
    await tester.tap(pause);
    await tester.pump(const Duration(milliseconds: 80));
    expect(tester.widget<IconButton>(reset).onPressed, isNotNull);
    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(await PaintProgress.load(1), isEmpty);
    expect(await PaintProgress.extraSlots(1), 2);
    expect(find.text('0/5 cubetas'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
