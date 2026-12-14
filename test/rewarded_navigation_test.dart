import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pausabox/games/cat_logic/cat_game_page.dart';
import 'package:pausabox/games/cat_logic/cat_level.dart';

void main() {
  testWidgets('Al recuperar vidas se conserva el mismo tablero',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'pb_meowdoku_tutorial_v1_done': true, 'pb_v5_easy_hearts_0': 0});
    await tester.pumpWidget(MaterialApp(
      home: CatGamePage(
        difficulty: CatDifficulty.easy,
        rewardedAd: () async => true,
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('💔 Sin corazones'), findsOneWidget);
    await tester.tap(find.text('Anuncio: +3 ❤️'));
    await tester.pumpAndSettle();
    expect(find.text('💔 Sin corazones'), findsNothing);
    expect(find.text('Gatos en su lugar'), findsOneWidget);
    expect(find.text('3 / 3 vidas'), findsOneWidget);
  });

  testWidgets('Si el anuncio falla, permite volver a intentarlo',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'pb_meowdoku_tutorial_v1_done': true, 'pb_v5_easy_hearts_0': 0});
    await tester.pumpWidget(MaterialApp(
      home: CatGamePage(
        difficulty: CatDifficulty.easy,
        rewardedAd: () async => false,
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Anuncio: +3 ❤️'));
    await tester.pumpAndSettle();
    expect(find.text('💔 Sin corazones'), findsOneWidget);
    expect(find.text('Gatos en su lugar'), findsOneWidget);
    expect(find.text('0 / 3 vidas'), findsOneWidget);
  });
}
