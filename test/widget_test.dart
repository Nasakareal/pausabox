import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/room/room_scene.dart';
import 'package:pausabox/room/room_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pausabox/main.dart';

void main() {
  testWidgets('Catalogo inicial, habitacion y selector de dificultad', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const PausaBoxApp());
    await tester.pumpAndSettle();
    expect(find.text('PausaBox'), findsOneWidget);
    expect(find.text('Tus juegos'), findsOneWidget);
    await tester.tap(find.byTooltip('Mi habitación'));
    await tester.pumpAndSettle();
    expect(find.text('Mi refugio · 16 casillas'), findsOneWidget);
    expect(find.text('120'), findsOneWidget);
    await tester.tap(find.text('Jugar'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Gatos en su lugar'));
    await tester.tap(find.text('Gatos en su lugar'));
    await tester.pumpAndSettle();
    expect(find.text('¿Qué tan difícil lo quieres?'), findsOneWidget);
    expect(find.text('Fácil'), findsOneWidget);
    expect(find.text('Medio'), findsOneWidget);
    expect(find.text('Difícil'), findsOneWidget);
  });
  testWidgets('Tocar la computadora mueve al avatar y abre la biblioteca', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const PausaBoxApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Mi habitación'));
    await tester.pumpAndSettle();
    final scene = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is RoomScene,
    );
    expect(scene, findsOneWidget);
    final rect = tester.getRect(scene);
    final projection = RoomProjection(rect.size, 4);
    final computer = RoomState.initial({}).furniture.first;
    await tester.tapAt(rect.topLeft + projection.bounds(computer).center);
    await tester.pumpAndSettle();
    expect(find.text('Tus juegos'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('pb_room_v1_state'), isNotNull);
  });
  testWidgets('Comprar, guardar y recuperar un mueble', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const PausaBoxApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Mi habitación'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tienda'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Planta de interior');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Planta de interior').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Comprar'));
    await tester.pumpAndSettle();
    expect(find.text('55'), findsOneWidget);
    await tester.tap(find.text('Inventario'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Planta de interior');
    await tester.pumpAndSettle();
    expect(find.text('Planta de interior'), findsWidgets);
    expect(find.text('Guardado'), findsOneWidget);
  });
}
