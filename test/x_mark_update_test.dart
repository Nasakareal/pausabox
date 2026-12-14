import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pausabox/games/cat_logic/cat_game_page.dart';
import 'package:pausabox/games/cat_logic/cat_level.dart';
import 'package:pausabox/widgets/drawn_x.dart';

void main() {
  testWidgets('Una X en la casilla correcta de un gato no consume vidas',
      (tester) async {
    tester.view.physicalSize = const Size(420, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(
        {'pb_meowdoku_tutorial_v1_done': true});
    final level = CatLevelGenerator.generate(CatDifficulty.easy, 0);
    final cell = level.solutionPositions.first;
    await tester.pumpWidget(const MaterialApp(
      home: CatGamePage(difficulty: CatDifficulty.easy),
    ));
    await tester.pumpAndSettle();

    final rect = tester.getRect(find.byType(GridView));
    final position = Offset(
      rect.left + (cell % level.size + 0.5) * rect.width / level.size,
      rect.top + (cell ~/ level.size + 0.5) * rect.height / level.size,
    );
    await tester.tapAt(position);
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byKey(ValueKey('x-cell-$cell')), findsOneWidget);
    expect(find.text('3 / 3 vidas'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Las X se conservan al volver al nivel', (tester) async {
    SharedPreferences.setMockInitialValues(
        {'pb_meowdoku_tutorial_v1_done': true});
    final level = CatLevelGenerator.generate(CatDifficulty.easy, 0);
    final cell = level.solutionPositions.first;
    final board = List<int>.filled(level.size * level.size, 0);
    board[cell] = 1;
    SharedPreferences.setMockInitialValues({
      'pb_meowdoku_tutorial_v1_done': true,
      'pb_v5_easy_board_0': board.join(),
      'pb_v5_easy_hearts_0': 3,
    });
    await tester.pumpWidget(const MaterialApp(
      home: CatGamePage(difficulty: CatDifficulty.easy),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('x-cell-$cell')), findsOneWidget);
    expect(find.text('3 / 3 vidas'), findsOneWidget);
  });

  testWidgets('La X se dibuja en dos trazos al aparecer', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: Center(child: DrawnX(size: 42))),
    ));
    final painter = find.descendant(
      of: find.byType(DrawnX),
      matching: find.byType(CustomPaint),
    );
    final initial = tester.widget<CustomPaint>(painter);
    expect((initial.painter! as DrawnXPainter).progress, 0);
    await tester.pump(const Duration(milliseconds: 150));
    final mid = tester.widget<CustomPaint>(painter);
    expect((mid.painter! as DrawnXPainter).progress, greaterThan(0));
    expect((mid.painter! as DrawnXPainter).progress, lessThan(1));
    await tester.pump(const Duration(milliseconds: 300));
    final end = tester.widget<CustomPaint>(painter);
    expect((end.painter! as DrawnXPainter).progress, 1);
  });
}
