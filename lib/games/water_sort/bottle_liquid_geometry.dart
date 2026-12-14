import 'dart:math' as math;
import 'dart:ui';

class BottleLiquidGeometry {
  static const Rect reservoir = Rect.fromLTWH(19, 46, 47, 97);

  static double area(List<Offset> points) {
    var sum = 0.0;
    for (var i = 0; i < points.length; i++) {
      final a = points[i];
      final b = points[(i + 1) % points.length];
      sum += a.dx * b.dy - a.dy * b.dx;
    }
    return sum.abs() / 2;
  }

  static List<Offset> fill(
    double fraction,
    double angle,
    double scaleX,
    double scaleY,
  ) {
    if (fraction <= 0) return const [];
    final corners = [
      reservoir.topLeft,
      reservoir.topRight,
      reservoir.bottomRight,
      reservoir.bottomLeft,
    ];
    if (fraction >= 1) return corners;
    if (angle.abs() < .00001) {
      final surface = reservoir.bottom - reservoir.height * fraction;
      return [
        Offset(reservoir.left, surface),
        Offset(reservoir.right, surface),
        reservoir.bottomRight,
        reservoir.bottomLeft,
      ];
    }
    final x = math.sin(angle) * scaleX;
    final y = math.cos(angle) * scaleY;
    double projection(Offset p) => p.dx * x + p.dy * y;
    final projected = corners.map(projection).toList();
    var low = projected.reduce(math.min);
    var high = projected.reduce(math.max);
    List<Offset> clip(double threshold) {
      final output = <Offset>[];
      for (var i = 0; i < corners.length; i++) {
        final a = corners[i];
        final b = corners[(i + 1) % corners.length];
        final da = projection(a) - threshold;
        final db = projection(b) - threshold;
        if (da >= 0) output.add(a);
        if ((da >= 0) != (db >= 0)) {
          output.add(Offset.lerp(a, b, da / (da - db))!);
        }
      }
      return output;
    }

    final wanted = reservoir.width * reservoir.height * fraction;
    for (var i = 0; i < 16; i++) {
      final mid = (low + high) / 2;
      if (area(clip(mid)) > wanted) {
        low = mid;
      } else {
        high = mid;
      }
    }
    return clip((low + high) / 2);
  }
}
