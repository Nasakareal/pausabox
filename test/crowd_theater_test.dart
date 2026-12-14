import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/crowd_runner/crowd_theater.dart';

void main() {
  test('Los primeros doce niveles presentan escenarios distintos', () {
    final zones = List.generate(12, (i) => CrowdTheater.forLevel(i + 1));
    expect(zones.toSet().length, 12);
    expect(zones.map((z) => z.title).toSet().length, 12);
    expect(zones.map((z) => z.road).toSet().length, 12);
    for (var level = 1; level <= 10000; level++) {
      expect(CrowdTheater.forLevel(level),
          isNot(CrowdTheater.forLevel(level + 1)));
    }
  });
  test('Todos los escenarios dibujan sus elementos en distintos tamaños', () {
    for (var level = 1; level <= 36; level++) {
      for (final size in [const Size(320, 480), const Size(420, 820)]) {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        Offset project(double lane, double z) {
          final k = 1 / (1 + z * .10);
          return Offset(size.width / 2 + lane * size.width * .46 * k,
              size.height * (.18 + .65 * k));
        }

        final scenery = CrowdScenery(
            CrowdTheater.forLevel(level), size, 23, 2.4, level, project);
        scenery.background(canvas);
        scenery.roadTile(canvas, 2, 6, 5);
        scenery.roadside(canvas);
        scenery.atmosphere(canvas);
        recorder.endRecording().dispose();
      }
    }
  });
}
