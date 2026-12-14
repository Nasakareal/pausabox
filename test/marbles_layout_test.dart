import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/marbles/marbles_engine.dart';

Set<int> reachableTargets(Offset launcher, List<Offset> centers) {
  final result = <int>{};
  for (final center in centers) {
    final delta = center - launcher;
    final angle = math.atan2(delta.dy, delta.dx);
    final width = math.asin(
        (marbleCollisionRadius / delta.distance).clamp(0.0, 1.0).toDouble());
    for (final factor in const [0.0, -.65, .65]) {
      final ray = angle + width * factor;
      final direction = Offset(math.cos(ray), math.sin(ray));
      final muzzle = launcher + direction * marbleMuzzleDistance;
      var first = -1;
      var nearest = double.infinity;
      for (var i = 0; i < centers.length; i++) {
        final hit = marbleRayHitDistance(muzzle, direction, centers[i]);
        if (hit != null && hit < nearest) {
          nearest = hit;
          first = i;
        }
      }
      if (first >= 0) result.add(first);
    }
  }
  return result;
}

List<Offset> chainAt(MarbleTrack track, double start, int count) =>
    List.generate(count, (i) => track.position(start + i * marbleSpacing));

void main() {
  test('la primera canica bloquea el disparo hacia la siguiente', () {
    const origin = Offset.zero;
    const direction = Offset(1, 0);
    expect(marbleRayHitDistance(origin, direction, const Offset(100, 0)),
        closeTo(100 - marbleCollisionRadius, .001));
    expect(marbleRayHitDistance(origin, direction, const Offset(150, 0)),
        closeTo(150 - marbleCollisionRadius, .001));
    expect(marbleRayHitDistance(origin, direction, const Offset(100, 30)), isNull);
    expect(marbleRayHitDistance(origin, direction, const Offset(-100, 0)), isNull);
  });

  test('todas las canicas iniciales son alcanzables en el catálogo completo', () {
    for (var level = 1; level <= 224; level++) {
      final game = CanicasEngine(level: level, seed: 7);
      final centers = [
        for (final lane in game.lanes)
          for (final ball in lane.balls) lane.track.position(ball.distance),
      ];
      expect(centers.length, game.track.difficult ? 2 * marbleInitialDouble : marbleInitialSingle);
      expect(reachableTargets(game.track.launcher, centers).length,
          centers.length, reason: 'nivel $level');
      expect(game.aimHitDistance, isNotNull);
    }
  });

  test('los tramos de diez canicas conservan al menos tres objetivos', () {
    for (var level = 1; level <= 56; level++) {
      final first = MarbleTrack(level: level);
      final tracks = [first, if (first.difficult) MarbleTrack(level: level, lane: 1)];
      for (final track in tracks) {
        for (var start = 0.0; start + 9 * marbleSpacing < track.length - 16; start += 20) {
          final hits = reachableTargets(track.launcher, chainAt(track, start, 10));
          expect(hits.length, greaterThanOrEqualTo(3), reason: 'nivel $level, tramo $start');
        }
      }
    }
  });

  test('las pistas mantienen separación, márgenes y longitud útil', () {
    for (var level = 1; level <= 224; level++) {
      final first = MarbleTrack(level: level);
      final routes = [first, if (first.difficult) MarbleTrack(level: level, lane: 1)];
      final samples = <List<Offset>>[];
      for (final route in routes) {
        expect(route.length, greaterThan(first.difficult ? 1050 : 1850));
        final points = [
          for (var d = 0.0; d < route.length; d += 6) route.position(d),
          route.position(route.length),
        ];
        samples.add(points);
        for (final point in points) {
          expect(point.dx, inInclusiveRange(22.0, 378.0));
          expect(point.dy, inInclusiveRange(22.0, 618.0));
          expect((point - first.launcher).distance, greaterThan(50));
        }
        var minimum = double.infinity;
        for (var i = 0; i < points.length; i++) {
          for (var j = i + 16; j < points.length; j++) {
            minimum = math.min(minimum, (points[i] - points[j]).distanceSquared);
          }
        }
        expect(minimum, greaterThan(34 * 34), reason: 'nivel $level');
      }
      if (samples.length == 2) {
        var minimum = double.infinity;
        for (final a in samples.first) {
          for (final b in samples.last) {
            minimum = math.min(minimum, (a - b).distanceSquared);
          }
        }
        expect(minimum, greaterThan(32 * 32), reason: 'nivel $level');
      }
    }
  });

  test('los dos caminos tienen más de cincuenta segundos de reacción inicial', () {
    for (final level in [6, 13, 20, 27, 34, 41, 48, 55, 97]) {
      final game = CanicasEngine(level: level, seed: 8);
      for (final lane in game.lanes) {
        final seconds = (lane.track.length - 16 - lane.balls.last.distance) / game.speedForLane(lane);
        expect(seconds, greaterThan(50), reason: 'nivel $level');
      }
    }
  });
}
