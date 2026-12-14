import 'dart:math' as math;
import 'package:flutter/material.dart';

class BottleMouthGeometry {
  static Offset localLip({
    required double width,
    required double height,
    required double angle,
    bool? pouringRight,
  }) {
    final right = pouringRight ?? angle >= 0;
    final lip = Offset(
      width * (right ? 59.0 : 26.0) / 84.0,
      height * 15.0 / 156.0,
    );
    final pivot = Offset(width / 2, height);
    final delta = lip - pivot;
    return pivot +
        Offset(
          delta.dx * math.cos(angle) - delta.dy * math.sin(angle),
          delta.dx * math.sin(angle) + delta.dy * math.cos(angle),
        );
  }

  static Offset targetOpening(Rect tile) =>
      Offset(tile.center.dx, tile.top + 3 + (tile.height - 29) * 15.0 / 156.0);
}
