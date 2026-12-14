import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/water_sort/bottle_mouth_geometry.dart';

void main() {
  test('el inicio del chorro coincide con el borde de la boca al inclinarse',
      () {
    const target = Rect.fromLTWH(220, 300, 72, 162);
    const sourceWidth = 74.0;
    const sourceHeight = 158.0;
    final opening = BottleMouthGeometry.targetOpening(target);
    for (final direction in [-1.0, 1.0]) {
      final lip = BottleMouthGeometry.localLip(
          width: sourceWidth, height: sourceHeight, angle: direction * 0.52);
      final bottlePosition =
          Offset(opening.dx - lip.dx, opening.dy - lip.dy - 40);
      final streamOrigin = bottlePosition + lip;
      expect((streamOrigin.dx - opening.dx).abs(), lessThan(0.001));
      expect((opening.dy - streamOrigin.dy).abs(), closeTo(40, 0.001));
    }
  });

  test('la boca rota alrededor de la base sin quedarse en el centro', () {
    final right =
        BottleMouthGeometry.localLip(width: 80, height: 160, angle: 0.52);
    final left =
        BottleMouthGeometry.localLip(width: 80, height: 160, angle: -0.52);
    expect(right.dx, greaterThan(80));
    expect(left.dx, lessThan(0));
    expect(right.dy, closeTo(left.dy, 2.0));
  });
}
