import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/gatekeeper/gate_model.dart';
import 'package:pausabox/games/gatekeeper/hospital_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('los 64 retratos ilustrados están incluidos en los assets', () async {
    for (final prefix in ['gate_person', 'hospital_person']) {
      for (var i = 0; i < 32; i++) {
        final path =
            'assets/illustrations/${prefix}_${i.toString().padLeft(2, '0')}.png';
        final bytes = await rootBundle.load(path);
        expect(bytes.lengthInBytes, greaterThan(1000), reason: path);
      }
    }
  });

  test('la fotografía incorrecta muestra otro retrato del mismo grupo escolar',
      () {
    for (var i = 0; i < 32; i++) {
      final role = GateGenerator.studentPortraits.contains(i)
          ? GateRole.student
          : GateRole.staff;
      final wrong = GateGenerator.alternatePortrait(i, role);
      expect(wrong, isNot(i));
      if (role == GateRole.student) {
        expect(GateGenerator.studentPortraits, contains(wrong));
      } else {
        expect(GateGenerator.adultPortraits, contains(wrong));
      }
    }
  });

  test('los nuevos retratos aparecen durante el juego, en ambos escenarios',
      () {
    final school = <int>{};
    final hospital = <int>{};
    for (var day = 1; day <= 80; day++) {
      final schoolRules = GateGenerator.rulesFor(day);
      for (var index = 0; index < schoolRules.visitors; index++) {
        school.add(GateGenerator.generate(day, index).visitor.face);
      }
      final hospitalRules = HospitalGenerator.rulesFor(day);
      for (var index = 0; index < hospitalRules.visitors; index++) {
        hospital.add(HospitalGenerator.generate(day, index).visitor.face);
      }
    }
    expect(school, containsAll(List<int>.generate(32, (i) => i)));
    expect(hospital, containsAll(List<int>.generate(32, (i) => i)));
  });
}
