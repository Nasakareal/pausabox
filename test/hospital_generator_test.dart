import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/gatekeeper/hospital_model.dart';
import 'package:pausabox/games/gatekeeper/hospital_progress.dart';

void main() {
  test('cada visitante hospitalario tiene una respuesta correcta reproducible',
      () {
    for (var day = 1; day <= 150; day++) {
      final rules = HospitalGenerator.rulesFor(day);
      expect(rules.visitors, inInclusiveRange(9, 15));
      for (var index = 0; index < rules.visitors; index++) {
        final actual = HospitalGenerator.generate(day, index);
        final repeat = HospitalGenerator.generate(day, index);
        expect(actual.visitor.id, repeat.visitor.id);
        expect(actual.issues, repeat.issues);
        expect(actual.registry.length, rules.registrySize);
        expect(actual.registry.map((r) => r.id).toSet().length,
            actual.registry.length);
        expect(actual.shouldAllow, actual.issues.isEmpty,
            reason:
                'Hospital día $day caso $index: ${actual.issues} → ${actual.rejectionReasons}');
      }
    }
  });

  test(
      'nuevas verificaciones aparecen por jornadas, sin agotar futuras dificultades',
      () {
    expect(HospitalGenerator.rulesFor(1).visitors, 9);
    expect(HospitalGenerator.rulesFor(1).checkWristband, false);
    expect(HospitalGenerator.rulesFor(2).checkWristband, true);
    expect(HospitalGenerator.rulesFor(3).checkBadgeExpiry, true);
    expect(HospitalGenerator.rulesFor(4).checkSpecialAuthorization, true);
    expect(HospitalGenerator.rulesFor(5).checkTraining, true);
    expect(HospitalGenerator.rulesFor(6).checkPassExpiry, true);
    expect(HospitalGenerator.rulesFor(8).checkRestrictions, true);
    expect(HospitalGenerator.rulesFor(10).checkReferral, true);
    expect(HospitalGenerator.rulesFor(12).multipleIssues, true);
    expect(HospitalGenerator.rulesFor(10000).visitors, 15);
    expect(HospitalGenerator.rulesFor(10000).registrySize, 20);
  });

  test('generador contiene pacientes, médicos, familias y servicios externos',
      () {
    final roles = <HospitalRole>{};
    final issues = <HospitalIssue>{};
    for (var day = 1; day <= 150; day++) {
      final rules = HospitalGenerator.rulesFor(day);
      for (var i = 0; i < rules.visitors; i++) {
        final entry = HospitalGenerator.generate(day, i);
        roles.add(entry.visitor.role);
        issues.addAll(entry.issues);
      }
    }
    expect(roles, containsAll(HospitalRole.values));
    expect(
        issues,
        containsAll(
            HospitalIssue.values.where((i) => i != HospitalIssue.none)));
  });

  test('32 rostros hospitalarios con variedad sin duplicados por turno', () {
    final seenOverall = <int>{};
    for (var day = 1; day <= 50; day++) {
      final seenDay = <int>{};
      final namesDay = <String>{};
      final rules = HospitalGenerator.rulesFor(day);
      for (var i = 0; i < rules.visitors; i++) {
        final entry = HospitalGenerator.generate(day, i);
        expect(seenDay.add(entry.visitor.face), isTrue);
        expect(namesDay.add(entry.visitor.name), isTrue);
        seenOverall.add(entry.visitor.face);
        expect(entry.visitor.face, inInclusiveRange(0, 31));
        if (entry.issues.contains(HospitalIssue.photoMismatch)) {
          expect(entry.visitor.identityFace, isNot(entry.visitor.face));
        }
      }
    }
    expect(seenOverall.length, 32);
  });

  test('hospital maneja una partida separada de la portería escolar', () {
    expect(HospitalProgress.key, 'pb_hospital_gate_v1_');
    final progress = const HospitalProgress(day: 2, index: 4, points: 200)
        .decide(correct: true, allowed: false);
    expect(progress.index, 5);
    expect(progress.points, 330);
    expect(progress.deniedToday, 1);
    final after = progress.nextDay();
    expect(after.day, 3);
    expect(after.index, 0);
    expect(after.points, progress.points);
  });
}
