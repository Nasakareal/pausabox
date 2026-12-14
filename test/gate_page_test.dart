import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pausabox/games/gatekeeper/gate_game_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('la primera jornada muestra inspección y opciones',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: GateGamePage()));
    await tester.pumpAndSettle();
    expect(find.text('¿QUIÉN PASA?'), findsOneWidget);
    expect(find.text('DÍA 1'), findsOneWidget);
    expect(find.text('GUÍA VISUAL · ESCUELA'), findsOneWidget);
    await tester.tap(find.byKey(const Key('gate-guide-close')));
    await tester.pumpAndSettle();
    expect(find.text('BOLETÍN DE PORTERÍA'), findsOneWidget);
    await tester.ensureVisible(find.text('INICIAR INSPECCIÓN'));
    await tester.tap(find.text('INICIAR INSPECCIÓN'));
    await tester.pumpAndSettle();
    expect(find.text('Padrón oficial de alumnos'), findsOneWidget);
    await tester.ensureVisible(find.text('NEGAR'));
    expect(find.text('DEJAR PASAR'), findsOneWidget);
  });

  testWidgets('el boletín inicia la jornada y queda disponible en la cabina',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: GateGamePage()));
    await tester.pumpAndSettle();

    expect(find.text('GUÍA VISUAL · ESCUELA'), findsOneWidget);
    await tester.tap(find.byKey(const Key('gate-guide-close')));
    await tester.pumpAndSettle();
    expect(find.text('BOLETÍN DE PORTERÍA'), findsOneWidget);
    await tester.ensureVisible(find.text('INICIAR INSPECCIÓN'));
    await tester.tap(find.text('INICIAR INSPECCIÓN'));
    await tester.pumpAndSettle();
    expect(find.text('BOLETÍN DE PORTERÍA'), findsNothing);

    await tester.tap(find.byTooltip('Abrir boletín del día'));
    await tester.pumpAndSettle();
    expect(find.text('BOLETÍN DE PORTERÍA'), findsOneWidget);
  });

  testWidgets('las familias necesitan validar el pase y el registro escolar',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'pb_school_gate_v1_day': 11, 'pb_gate_guide_school_v17': true});
    await tester.pumpWidget(const MaterialApp(home: GateGamePage()));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('INICIAR INSPECCIÓN'));
    await tester.tap(find.text('INICIAR INSPECCIÓN'));
    await tester.pumpAndSettle();
    expect(find.text('PASE DE VISITA FAMILIAR'), findsOneWidget);
    expect(find.text('Registro autorizado de accesos'), findsOneWidget);
  });

  testWidgets('la nueva etapa muestra órdenes de proveedores', (tester) async {
    SharedPreferences.setMockInitialValues(
        {'pb_school_gate_v1_day': 15, 'pb_gate_guide_school_v17': true});
    await tester.pumpWidget(const MaterialApp(home: GateGamePage()));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('INICIAR INSPECCIÓN'));
    await tester.tap(find.text('INICIAR INSPECCIÓN'));
    await tester.pumpAndSettle();
    expect(find.text('ORDEN DE ENTREGA Y ACCESO'), findsOneWidget);
    expect(find.text('Registro autorizado de accesos'), findsOneWidget);
  });
}
