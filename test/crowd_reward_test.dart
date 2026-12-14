import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pausabox/games/crowd_runner/crowd_game_page.dart';
import 'package:pausabox/games/crowd_runner/legion_units.dart';

void main() {
  testWidgets('Los refuerzos son opcionales y se conceden una vez',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(LegionUnitArt.load);
    var calls = 0;
    await tester.pumpWidget(MaterialApp(
        home: CrowdGamePage(watchRewarded: () async => ++calls > 1)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final reward = find.text('Ver anuncio · +12 unidades');
    expect(find.text('Jugar'), findsOneWidget);
    expect(reward, findsOneWidget);
    await tester.ensureVisible(reward);
    await tester.tap(reward);
    await tester.pump();
    await tester.pump();
    expect(find.text('No se obtuvo la recompensa. Puedes seguir sin anuncio.'),
        findsOneWidget);
    expect(reward, findsOneWidget);
    await tester.ensureVisible(reward);
    await tester.tap(reward);
    await tester.pump();
    await tester.pump();
    expect(find.text('¡12 unidades extra listos!'), findsOneWidget);
    expect(reward, findsNothing);
    expect(find.text('20'), findsOneWidget);
    expect(calls, 2);
    await tester.ensureVisible(find.text('Jugar'));
    await tester.tap(find.text('Jugar'));
    await tester.pump();
    expect(find.text('Jugar'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
