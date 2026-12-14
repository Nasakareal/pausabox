import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/crowd_runner/crowd_model.dart';
import 'package:pausabox/games/crowd_runner/crowd_theater.dart';
import 'package:pausabox/games/crowd_runner/legion_duel.dart';
import 'package:pausabox/games/crowd_runner/legion_units.dart';

void main() {
  test('Las poses enemigas corresponden a sus intenciones', () {
    expect(LegionDuel.enemyAction(LegionThreat.charge), LegionOrder.dash);
    expect(LegionDuel.enemyAction(LegionThreat.shield), LegionOrder.guard);
    expect(LegionDuel.enemyAction(LegionThreat.volley), LegionOrder.dash);
    expect(LegionDuel.visible(0, LegionMode.air), 0);
    expect(LegionDuel.visible(999, LegionMode.infantry), 12);
  });
  test('Las cuatro formaciones se dibujan antes, durante y después del choque', () {
    for (final mode in LegionMode.values) {
      for (final intent in LegionThreat.values) {
        for (final order in <LegionOrder?>[null, ...LegionOrder.values]) {
          for (final age in <double?>[null, 0, .45, .9]) {
            final recorder = ui.PictureRecorder();
            final canvas = Canvas(recorder);
            LegionDuel(mode: mode, theater: CrowdTheater.harbor,
              allies: 40, enemies: age == .9 ? 0 : 20,
              time: 2, intent: intent, order: order, timing: .3,
              hitAge: age, loss: 3, damage: 20, rally: false,
              result: 'Ataque bloqueado').paint(canvas, const Size(360, 420));
            recorder.endRecording().dispose();
          }
        }
      }
    }
  });
}
