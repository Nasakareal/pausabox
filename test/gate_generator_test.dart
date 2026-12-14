import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/gatekeeper/gate_model.dart';
import 'package:pausabox/games/gatekeeper/gate_progress.dart';

void main() {
  test('los casos se mantienen reproducibles, válidos y con registros únicos',
      () {
    for (var day = 1; day <= 120; day++) {
      final rules = GateGenerator.rulesFor(day);
      expect(rules.visitors, inInclusiveRange(6, 12));
      for (var index = 0; index < rules.visitors; index++) {
        final actual = GateGenerator.generate(day, index);
        final again = GateGenerator.generate(day, index);
        expect(actual.issue, again.issue);
        expect(actual.visitor.badgeId, again.visitor.badgeId);
        expect(actual.visitor.badgeName, again.visitor.badgeName);
        expect(actual.visitor.role, again.visitor.role);
        expect(actual.registry.length, inInclusiveRange(5, 12));
        expect(actual.registry.map((entry) => entry.id).toSet().length,
            actual.registry.length);
        expect(actual.shouldAllow, actual.issue == GateIssue.none,
            reason:
                'Caso día $day visita $index: ${actual.issues} · ${actual.rejectionReason}');
      }
    }
  });

  test(
      'la escuela añade mecánicas por etapas, dejando margen para otros escenarios',
      () {
    expect(GateGenerator.rulesFor(1).checkExpiry, false);
    expect(GateGenerator.rulesFor(2).checkExpiry, true);
    expect(GateGenerator.rulesFor(3).checkGroup, true);
    expect(GateGenerator.rulesFor(4).checkStatus, true);
    expect(GateGenerator.rulesFor(5).allowStaff, true);
    expect(GateGenerator.rulesFor(6).checkPhoto, true);
    expect(GateGenerator.rulesFor(8).restrictedGroup, isNotNull);
    expect(GateGenerator.rulesFor(9).checkDailyClearance, true);
    expect(GateGenerator.rulesFor(11).allowGuardians, true);
    expect(GateGenerator.rulesFor(13).checkVisitorPass, true);
    expect(GateGenerator.rulesFor(15).allowVendors, true);
    expect(GateGenerator.rulesFor(17).checkAppointment, true);
    expect(GateGenerator.rulesFor(19).checkArea, true);
    expect(GateGenerator.rulesFor(22).checkCode, true);
    expect(GateGenerator.rulesFor(25).checkPassExpiry, true);
    expect(GateGenerator.rulesFor(200000).visitors, 12);
    expect(GateGenerator.generate(5, 0).visitor.role, GateRole.staff);
    expect(GateGenerator.generate(11, 0).visitor.role, GateRole.guardian);
    expect(GateGenerator.generate(15, 0).visitor.role, GateRole.vendor);
    expect(GateGenerator.generate(25, 0).registry.length, greaterThan(5));
  });

  test('cada nuevo motivo de rechazo aparece en días avanzados', () {
    final found = <GateIssue>{};
    for (var day = 1; day <= 120; day++) {
      final rules = GateGenerator.rulesFor(day);
      for (var index = 0; index < rules.visitors; index++) {
        found.addAll(GateGenerator.generate(day, index).issues);
      }
    }
    expect(found,
        containsAll(GateIssue.values.where((item) => item != GateIssue.none)));
  });

  test(
      '32 retratos escolares, sin rostros repetidos en la misma jornada por categoría',
      () {
    expect(GateGenerator.studentPortraits.length, 24);
    expect(GateGenerator.adultPortraits.length, 8);
    final allFaces = <int>{};
    for (var day = 1; day <= 60; day++) {
      final byCategory = <GateRole, Set<int>>{};
      final rules = GateGenerator.rulesFor(day);
      for (var index = 0; index < rules.visitors; index++) {
        final entry = GateGenerator.generate(day, index);
        final face = entry.visitor.face;
        expect(face, inInclusiveRange(0, 31));
        allFaces.add(face);
        final seen = byCategory.putIfAbsent(entry.visitor.role, () => <int>{});
        if (entry.visitor.role == GateRole.student || seen.length < 8) {
          expect(seen.add(face), isTrue, reason: 'Día $day, índice $index');
        }
        if (entry.issues.contains(GateIssue.photoMismatch)) {
          expect(entry.visitor.badgeFace, isNot(face));
        }
      }
    }
    expect(allFaces.length, 32);
  });

  test('la puntuación y las jornadas conservan la partida existente', () {
    const progress = GateProgress(day: 100001, caseIndex: 3, streak: 4);
    final correct = progress.decide(correct: true, admitted: true);
    expect(correct.day, 100001);
    expect(correct.caseIndex, 4);
    expect(correct.streak, 5);
    expect(correct.points, 110);
    final after = correct.nextDay();
    expect(after.day, 100002);
    expect(after.caseIndex, 0);
    expect(after.streak, 5);
    expect(after.points, 110);
  });
}
