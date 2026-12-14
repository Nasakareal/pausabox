import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pausabox/main.dart';

void main() {
  testWidgets('la biblioteca permite elegir modo de Gota a Gota', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const PausaBoxApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jugar'));
    await tester.pumpAndSettle();
    expect(find.text('Gatos en su lugar'), findsOneWidget);
    expect(find.text('Gota a gota'), findsOneWidget);
    expect(find.text('Tus juegos'), findsOneWidget);
    await tester.ensureVisible(find.text('Gota a gota'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gota a gota'));
    await tester.pumpAndSettle();
    expect(find.text('¿Qué tan grande es tu reto?'), findsOneWidget);
    expect(find.text('Relajado'), findsOneWidget);
    expect(find.text('Extremo'), findsOneWidget);
    await tester.tap(find.text('Relajado'));
    await tester.pumpAndSettle();
    expect(find.text('¡A poner todo en orden!'), findsOneWidget);
    expect(find.text('Deshacer'), findsOneWidget);
    expect(find.text('Reiniciar'), findsOneWidget);
  });
}
