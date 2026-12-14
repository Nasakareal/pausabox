import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/crowd_runner/legion_units.dart';
import 'package:pausabox/games/crowd_runner/crowd_model.dart';

void main() {
  test('La campaña alterna cuatro clases de unidad', () {
    expect(LegionMode.forLevel(1), LegionMode.infantry);
    expect(LegionMode.forLevel(2), LegionMode.armor);
    expect(LegionMode.forLevel(4), LegionMode.air);
    expect(LegionMode.forLevel(5), LegionMode.cavalry);
    expect(List.generate(12, (i) => LegionMode.forLevel(i + 1)).toSet().length, 4);
    for (var i = 1; i <= 1000; i++) {
      expect(LegionMode.forLevel(i), LegionMode.forLevel(i + 12));
    }
  });
  test('El atlas separa las vistas frontales y traseras de cada unidad', () {
    final rows = <int>{};
    for (final mode in LegionMode.values) {
      for (final banner in LegionBanner.values) {
        rows.add(LegionUnitArt.atlasRow(mode, true, banner));
        expect(LegionUnitArt.atlasRow(mode, true, banner),
            isNot(LegionUnitArt.atlasRow(mode, false, banner)));
      }
      rows.add(LegionUnitArt.atlasRow(mode, false, LegionBanner.dawn));
    }
    expect(rows, Set<int>.from(List.generate(16, (i) => i)));
  });

  testWidgets('Todas las unidades se dibujan en ambos sentidos', (tester) async {
    await tester.runAsync(() async {
      await LegionUnitArt.load();
      for (final mode in LegionMode.values) {
        for (final ally in [true, false]) {
          for (final scale in [.3, .8, 1.2]) {
            final recorder = ui.PictureRecorder();
            final canvas = Canvas(recorder);
            LegionUnitArt.draw(canvas, const Offset(80, 80), scale, mode,
                ally ? Colors.teal : Colors.red, 2,
                ally: ally, fighting: true, commander: false,
                order: LegionOrder.guard, roadView: true);
            final picture = recorder.endRecording();
            final image = await picture.toImage(160, 160);
            final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
            expect(bytes, isNotNull);
            final pixels = bytes!.buffer.asUint8List();
            var opaque = 0;
            for (var i = 3; i < pixels.length; i += 4) {
              if (pixels[i] > 220) opaque++;
            }
            expect(opaque, greaterThan(5));
            image.dispose();
            picture.dispose();
          }
        }
      }
    });
  });
}
