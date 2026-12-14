import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pausabox/games/cat_logic/cat_game_page.dart';
import 'package:pausabox/games/cat_logic/cat_level.dart';
import 'package:pausabox/widgets/drawn_x.dart';

void main() {
  testWidgets('Tutorial bloquea celdas no indicadas y conserva el tablero real',
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(
        {'pb_v5_easy_board_0': '0000000000000000', 'pb_v5_easy_hearts_0': 2});
    await tester.pumpWidget(
        const MaterialApp(home: CatGamePage(difficulty: CatDifficulty.easy)));
    await tester.pumpAndSettle();
    Offset cell(int i) {
      final rect = tester.getRect(find.byType(GridView));
      return Offset(rect.left + (i % 4 + .5) * rect.width / 4,
          rect.top + (i ~/ 4 + .5) * rect.height / 4);
    }

    Future<void> tapCell(int i) async {
      await tester.tapAt(cell(i));
      await tester.pump();
    }

    Future<void> doubleCell(int i) async {
      await tapCell(i);
      await tapCell(i);
      await tester.pumpAndSettle();
    }

    expect(find.text('PRÁCTICA 1 / 6'), findsOneWidget);
    await tapCell(3);
    expect(find.byType(DrawnX), findsNothing);
    await tapCell(0);
    await tester.pumpAndSettle();
    expect(find.text('PRÁCTICA 2 / 6'), findsOneWidget);
    await doubleCell(7);
    expect(find.text('PRÁCTICA 3 / 6'), findsOneWidget);
    final gesture = await tester.startGesture(cell(4));
    await gesture.moveTo(cell(5));
    await tester.pump();
    await gesture.moveTo(cell(6));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('PRÁCTICA 4 / 6'), findsOneWidget);
    await doubleCell(8);
    await doubleCell(14);
    expect(find.text('¡Ya sabes jugar!'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('guide-finish')));
    await tester.tap(find.byKey(const ValueKey('guide-finish')));
    await tester.pumpAndSettle();
    expect(find.text('2 / 3 vidas'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('pb_meowdoku_tutorial_v1_done'), isTrue);
    expect(prefs.getString('pb_v5_easy_board_0'), '0000000000000000');
    expect(prefs.getInt('pb_v5_easy_unlocked'), isNull);
    expect(tester.takeException(), isNull);
  });
}
