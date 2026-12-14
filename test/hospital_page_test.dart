import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pausabox/games/gatekeeper/hospital_game_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('hospital está disponible y exige abrir protocolo',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: HospitalGamePage()));
    await tester.pumpAndSettle();
    expect(find.text('DIFICULTAD 2 · HOSPITAL'), findsOneWidget);
    expect(find.text('GUÍA VISUAL · HOSPITAL'), findsOneWidget);
    await tester.tap(find.byKey(const Key('gate-guide-close')));
    await tester.pumpAndSettle();
    expect(find.text('PROTOCOLO · DÍA 1'), findsOneWidget);
    await tester.ensureVisible(find.text('INICIAR INSPECCIÓN'));
    await tester.tap(find.text('INICIAR INSPECCIÓN'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('DOCUMENTOS A INSPECCIONAR'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('DOCUMENTOS A INSPECCIONAR'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('SISTEMA HOSPITALARIO'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('SISTEMA HOSPITALARIO'), findsOneWidget);
    await tester.scrollUntilVisible(
        find.byKey(const Key('hospital-allow')), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.byKey(const Key('hospital-deny')), findsOneWidget);
    await tester.scrollUntilVisible(
        find.byKey(const Key('hospital-visual-guide')), -250,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const Key('hospital-visual-guide')));
    await tester.pumpAndSettle();
    expect(find.text('GUÍA VISUAL · HOSPITAL'), findsOneWidget);
  });
}
