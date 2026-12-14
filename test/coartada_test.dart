import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/coartada/coartada_cases.dart';
import 'package:pausabox/games/coartada/coartada_game_page.dart';
import 'package:pausabox/games/coartada/coartada_progress.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'Cada caso es único y la víctima siempre declara que estuvo a solas con su asesino',
    () {
      expect(coartadaClassicCount, 24);
      expect(coartadaCases.length, 27);
      for (final c in coartadaCases) {
        expect(c.isSolved(c.solution), isTrue, reason: c.title);
        expect(c.countSolutions(), 1, reason: c.title);
        expect(c.victimStatement.toLowerCase(), contains('a solas'));
        expect(c.rooms[c.solution[c.killer]], c.rooms[c.solution[c.victim]]);
        expect(c.solution.every(c.canOccupy), isTrue, reason: c.title);
        expect(c.solution.skip(1).any(c.isSeat), isTrue, reason: c.title);
        expect(c.rules[0], isEmpty);
        expect(c.clues[0], 'Yo estaba a solas con mi asesino.');
        expect(
          c.domains[0].length,
          List.generate(c.size * c.size, (i) => i).where(c.canOccupy).length,
        );
        for (var i = 1; i < c.size; i++) {
          for (final rule in c.rules[i]) {
            expect(c.matches(c.solution[i], rule), isTrue, reason: c.title);
            if (rule.$1 == 'nearType') {
              expect(c.objectCells.any((cell) =>
                  c.objectAt(cell) == rule.$2 && c.beside(c.solution[i], cell)), isTrue);
            }
            if (rule.$1 == 'aloneRoom') {
              expect(c.solution.where((cell) => c.rooms[cell] == rule.$2).length, 1);
            }
            if (rule.$1 == 'onlySeat') {
              expect(c.solution.where((cell) => c.objectAt(cell) == rule.$2).length, 1);
            }
            expect(['north', 'south', 'east', 'west', 'row', 'col'], isNot(contains(rule.$1)));
          }
        }
      }
    },
  );

  test('La proximidad no atraviesa paredes y los obstáculos no se ocupan', () {
    for (final c in coartadaCases) {
      for (var cell = 0; cell < c.size * c.size; cell++) {
        for (final object in c.objectCells) {
          final distance =
              (cell ~/ c.size - object ~/ c.size).abs() +
              (cell % c.size - object % c.size).abs();
          expect(
            c.beside(cell, object),
            distance == 1 && c.rooms[cell] == c.rooms[object],
          );
        }
      }
      for (final cell in c.objectCells) {
        expect(c.canOccupy(cell), c.isSeat(cell));
      }
    }
  });

  test(
    'Las ayudas explican una deducción válida hasta completar cada caso',
    () {
      for (final c in coartadaCases) {
        final positions = List<int>.filled(c.size, -1);
        for (var step = 0; step < c.size; step++) {
          final hint = c.nextHint(positions);
          expect(hint, isNotNull, reason: '${c.title} · paso $step');
          expect(c.domains[hint!.person], contains(hint.cell), reason: c.title);
          expect(hint.explanation, isNotEmpty, reason: c.title);
          expect(c.coordinateOf(hint.cell), matches(RegExp(r'^[A-Z][0-9]+$')));
          positions[hint.person] = hint.cell;
        }
        expect(positions, c.solution, reason: c.title);
        expect(c.nextHint(positions), isNull, reason: c.title);
      }
    },
  );

  test(
    'Los expedientes infinitos conservan solución única y nombres alineados con los sprites',
    () {
      for (var seed = 1; seed <= 216; seed++) {
        final c = coartadaInfiniteCase(seed);
        expect(c.infinite, isTrue);
        expect(c.countSolutions(), 1, reason: c.title);
        expect(c.isSolved(c.solution), isTrue, reason: c.title);
        expect(c.names.length, c.size);
        expect(c.names.toSet().length, c.names.length);
        expect(c.names[1], isNot(anyOf('Bruno', 'Hugo', 'Iván')));
        expect(
          c.names[3],
          isNot(
            anyOf('Alma', 'Beatriz', 'Carmen', 'Diana', 'Elena', 'Fernanda'),
          ),
        );
      }
    },
  );

  test('Las fichas sobre asientos y las notas se guardan', () async {
    SharedPreferences.setMockInitialValues({});
    final c = coartadaCases[0];
    final person = List.generate(
      c.size,
      (i) => i,
    ).firstWhere((i) => i != 0 && c.isSeat(c.solution[i]));
    final placed = List<int>.filled(c.size, -1)..[person] = c.solution[person];
    final other = List.generate(
      c.size,
      (i) => i,
    ).firstWhere((i) => i != 0 && i != person);
    final note = c.solution[other];
    await CoartadaProgress.save(0, placed, {}, {
      note: {other},
    });
    final restored = await CoartadaProgress.load(0);
    expect(restored.$1, placed);
    expect(restored.$3, {
      note: {other},
    });
  });

  test('No se desbloquean casos saltados ni se duplica el progreso', () async {
    SharedPreferences.setMockInitialValues({});
    await CoartadaProgress.finish(1);
    expect(await CoartadaProgress.completed(), 0);
    await CoartadaProgress.finish(0);
    await CoartadaProgress.finish(0);
    expect(await CoartadaProgress.completed(), 1);
  });

  test(
    'Los especiales cuentan una sola vez y no saltan los clásicos',
    () async {
      SharedPreferences.setMockInitialValues({});
      await CoartadaProgress.finish(coartadaClassicCount);
      await CoartadaProgress.finish(coartadaClassicCount);
      expect(await CoartadaProgress.completed(), 0);
      expect(await CoartadaProgress.totalCompleted(), 1);
      await CoartadaProgress.rememberCase(coartadaClassicCount);
      expect(await CoartadaProgress.lastCase(), coartadaClassicCount);
      await CoartadaProgress.saveNotes(coartadaClassicCount, 'Pista');
      expect(await CoartadaProgress.notes(coartadaClassicCount), 'Pista');
    },
  );

  test('Se conservan fichas y marcas al volver', () async {
    SharedPreferences.setMockInitialValues({});
    final c = coartadaCases[0];
    final p = List<int>.filled(c.size, -1)..[0] = c.solution[0];
    final mark = List<int>.generate(
      c.size * c.size,
      (i) => i,
    ).firstWhere((i) => !c.objectCells.contains(i) && i != p[0]);
    await CoartadaProgress.save(0, p, {mark});
    final restored = await CoartadaProgress.load(0);
    expect(restored.$1, p);
    expect(restored.$2, {mark});
    expect(restored.$3, isEmpty);
  });

  testWidgets('La pantalla principal de Coartada se puede construir', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'pb_coartada_v1_last_case': 0});
    await tester.pumpWidget(const MaterialApp(home: CoartadaGamePage()));
    await tester.pumpAndSettle();
    expect(find.text('Comprobar solución'), findsOneWidget);
    expect(find.text('Víctima'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('El catálogo muestra el mobiliario sin modificar el tablero', (tester) async {
    SharedPreferences.setMockInitialValues({'pb_coartada_v1_last_case': 0});
    final c = coartadaCases[0];
    await tester.pumpWidget(const MaterialApp(home: CoartadaGamePage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Objetos del nivel'));
    await tester.pumpAndSettle();
    expect(find.text('Objetos del nivel'), findsOneWidget);
    final name = (c.objects.toSet().toList()..sort()).first;
    expect(find.text('${name[0].toUpperCase()}${name.substring(1)}'), findsWidgets);
    await tester.tap(find.widgetWithText(FilledButton, 'Cerrar'));
    await tester.pumpAndSettle();
    expect((await CoartadaProgress.load(0)).$1.every((p) => p < 0), isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Una distribución incorrecta no se completa', (tester) async {
    SharedPreferences.setMockInitialValues({'pb_coartada_v1_last_case': 0});
    final c = coartadaCases[0];
    final wrong = List<int>.of(c.solution);
    final first = wrong[1];
    wrong[1] = wrong[2];
    wrong[2] = first;
    expect(c.isSolved(wrong), isFalse);
    await CoartadaProgress.save(0, wrong, {});
    await tester.pumpWidget(const MaterialApp(home: CoartadaGamePage()));
    await tester.pumpAndSettle();
    final submit = find.widgetWithText(FilledButton, 'Comprobar solución');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pump();
    expect(find.textContaining('Algo está mal colocado'), findsOneWidget);
    expect(await CoartadaProgress.completed(), 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Un jugador nuevo comienza en el caso introductorio 4x4', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: CoartadaGamePage()));
    await tester.pumpAndSettle();
    expect(find.text('La última función'), findsWidgets);
  });

  testWidgets(
    'Notas y fichas en asientos; cruces de fila y columna; víctima al final',
    (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({'pb_coartada_v1_last_case': 0});
      final c = coartadaCases[0];
      await tester.pumpWidget(const MaterialApp(home: CoartadaGamePage()));
      await tester.pumpAndSettle();
      Finder cell(int i) => find.byKey(ValueKey('coartada-cell-$i'));
      Finder cross(int i) => find.byKey(ValueKey('coartada-cross-$i'));
      Finder note(int i) => find.byKey(ValueKey('coartada-notes-$i'));
      final seatPerson = List.generate(
        c.size,
        (i) => i,
      ).firstWhere((i) => i != 0 && c.isSeat(c.solution[i]));
      final seat = c.solution[seatPerson];
      await tester.tap(find.text(c.names[seatPerson]));
      await tester.tap(find.text('Notas'));
      await tester.tap(cell(seat));
      await tester.pump();
      expect(note(seat), findsOneWidget);
      await tester.tap(find.text('Colocar'));
      await tester.tap(cell(seat));
      await tester.pump();
      expect(note(seat), findsNothing);
      final blocked = List.generate(
        c.size * c.size,
        (i) => i,
      ).firstWhere((i) => i != seat && c.canOccupy(i) && c.sameLine(i, seat));
      expect(cross(blocked), findsOneWidget);
      await tester.tap(find.text('Notas'));
      await tester.tap(cell(blocked));
      await tester.pump();
      expect(note(blocked), findsNothing);
      expect(find.text('Víctima'), findsNothing);
      await tester.tap(find.text('Colocar'));
      for (var i = 1; i < c.size; i++) {
        if (i == seatPerson) continue;
        await tester.tap(find.text(c.names[i]));
        await tester.tap(cell(c.solution[i]));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(find.text('Declaración de la víctima'), findsOneWidget);
      expect(find.text(c.victimStatement), findsOneWidget);
      await tester.tap(cell(c.solution[0]));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AlertDialog, 'Caso resuelto'), findsOneWidget);
      expect(find.text('¿Quién fue el asesino?'), findsNothing);
      expect(await CoartadaProgress.completed(), 1);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );
}
