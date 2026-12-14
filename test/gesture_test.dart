import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pausabox/main.dart';
import 'package:pausabox/widgets/drawn_x.dart';

void main() {
  testWidgets('Tocar marca X de inmediato y arrastrar vertical pinta varias',
      (tester) async {
    tester.view.physicalSize = const Size(420, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(
        {'pb_meowdoku_tutorial_v1_done': true});
    await tester.pumpWidget(const PausaBoxApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jugar'));
    await tester.pumpAndSettle();
    final cover = find.text('Gatos en su lugar');
    await tester.ensureVisible(cover);
    await tester.tap(cover);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fácil'));
    await tester.pumpAndSettle();

    final grid = find.byType(GridView);
    expect(grid, findsOneWidget);
    final rect = tester.getRect(grid);
    final start =
        Offset(rect.left + rect.width * 0.375, rect.top + rect.height * 0.125);
    final gesture = await tester.startGesture(start);
    await tester.pump();
    expect(find.byType(DrawnX), findsOneWidget);
    await gesture.moveTo(Offset(start.dx, start.dy + rect.height * 0.5));
    await tester.pump();
    expect(find.byType(DrawnX), findsAtLeastNWidgets(2));
    await gesture.up();
    await tester.pump();
    expect(find.text('3 / 3 vidas'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
