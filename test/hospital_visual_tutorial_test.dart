import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pausabox/games/gatekeeper/gate_visual_guide.dart';
import 'package:pausabox/games/gatekeeper/hospital_model.dart';
import 'package:pausabox/games/gatekeeper/gate_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('nombres y tipo de personaje conservan correspondencia con cada rostro',
      () {
    expect(HospitalGenerator.portraitNames.length, 32);
    expect(HospitalGenerator.portraitRoles.length, 32);
    expect(HospitalGenerator.portraitFemale.length, 32);
    expect(HospitalGenerator.portraitNames.toSet().length, 32);
    const femaleNames = <String>{
      'María',
      'Sofía',
      'Lucía',
      'Elena',
      'Paola',
      'Camila',
      'Rocío',
      'Valeria',
      'Ana',
      'Diana',
      'Mónica',
      'Teresa',
      'Fabiola',
      'Carolina',
      'Claudia',
      'Isabel',
    };
    for (var i = 0; i < 32; i++) {
      final firstName = HospitalGenerator.portraitNames[i].split(' ').first;
      expect(
          femaleNames.contains(firstName), HospitalGenerator.portraitFemale[i],
          reason: 'Retrato hospitalario $i: $firstName');
    }
    for (var day = 1; day <= 40; day++) {
      for (var index = 0;
          index < HospitalGenerator.rulesFor(day).visitors;
          index++) {
        final entry = HospitalGenerator.generate(day, index);
        expect(entry.visitor.name,
            HospitalGenerator.portraitNames[entry.visitor.face]);
        if (!entry.issues.contains(HospitalIssue.roleMismatch)) {
          expect(entry.visitor.role,
              HospitalGenerator.portraitRoles[entry.visitor.face]);
        }
      }
    }
  });

  test('escuela conserva sus 32 sprites y alinea los nombres con cada retrato',
      () {
    expect(GateGenerator.portraitNames.length, 32);
    expect(GateGenerator.portraitFemale.length, 32);
    const females = <String>{
      'Amoura',
      'Angie',
      'Ari',
      'Brinley',
      'Gina',
      'Elena',
      'Patricia',
      'Hanna',
      'Inaya',
      'Jennifer',
      'Kora',
      'Myla',
      'Renata',
      'Rosa',
      'Mónica',
    };
    for (var i = 0; i < 32; i++) {
      expect(females.contains(GateGenerator.portraitNames[i].split(' ').first),
          GateGenerator.portraitFemale[i],
          reason: 'Retrato escolar $i');
    }
    for (var day = 1; day <= 30; day++) {
      for (var index = 0;
          index < GateGenerator.rulesFor(day).visitors;
          index++) {
        final entry = GateGenerator.generate(day, index);
        expect(entry.visitor.spokenName,
            GateGenerator.portraitNames[entry.visitor.face]);
      }
    }
  });

  testWidgets('tutorial de hospital tiene seis pasos visuales y se reabre',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (context) => ElevatedButton(
                    onPressed: () =>
                        GateVisualGuide.open(context, hospital: true),
                    child: const Text('ABRIR GUÍA'))))));
    await tester.tap(find.text('ABRIR GUÍA'));
    await tester.pumpAndSettle();
    expect(find.text('GUÍA VISUAL · HOSPITAL'), findsOneWidget);
    expect(find.text('Compara la fotografía'), findsOneWidget);
    for (var i = 0; i < 5; i++) {
      expect(find.byKey(const Key('gate-guide-next')).hitTestable(),
          findsOneWidget);
      await tester.tap(find.byKey(const Key('gate-guide-next')));
      await tester.pumpAndSettle();
    }
    expect(find.text('Toma la decisión'), findsOneWidget);
    await tester.tap(find.byKey(const Key('gate-guide-next')));
    await tester.pumpAndSettle();
    expect(find.text('GUÍA VISUAL · HOSPITAL'), findsNothing);
    await tester.tap(find.text('ABRIR GUÍA'));
    await tester.pumpAndSettle();
    expect(find.text('Compara la fotografía'), findsOneWidget);
  });
}
