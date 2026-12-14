import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pausabox/games/water_sort/bottle_game_page.dart';
import 'package:pausabox/games/water_sort/bottle_puzzle.dart';

void main() {
  testWidgets('Gota a Gota muestra capas avanzadas y la recompensa opcional',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(
      home: BottleGamePage(difficulty: BottleDifficulty.extreme, generateInBackground: false),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Capacidad por botella: 6 capas'), findsOneWidget);
    expect(find.text('Gota a Gota'), findsOneWidget);
    expect(find.text('Ver anuncio · +1 botella vacía'), findsOneWidget);
  });
}
