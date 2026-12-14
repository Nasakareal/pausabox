import 'dart:math' as math;

import 'package:flutter/material.dart';

enum OceanBiome {
  reef('Arrecife coralino', 0xff2cacc1, 0xff074c70),
  kelp('Bosque de algas', 0xff3c9a83, 0xff073f48),
  wreck('Barco hundido', 0xff568aa5, 0xff18394e),
  lagoon('Laguna tropical', 0xff56c8bc, 0xff12637c),
  abyss('Zona abisal', 0xff354c87, 0xff101b42),
  polar('Mar polar', 0xff90c6e2, 0xff214c78);

  const OceanBiome(this.title, this.light, this.dark);
  final String title;
  final int light, dark;
  static OceanBiome forLevel(int level) =>
      values[(math.max(1, level) - 1) % values.length];
}

class OceanFish {
  OceanFish(this.position, this.radius, this.velocity, this.kind, this.phase);
  Offset position, velocity;
  final double radius, phase;
  final int kind;
}

class OceanSpark {
  OceanSpark(this.position, this.life, this.angle, this.color);
  Offset position;
  double life;
  final double angle;
  final Color color;
}

enum OceanStatus { playing, won, lost }

class OceanEngine {
  OceanEngine(this.level) : random = math.Random(level * 3917 + 19);
  final int level;
  final math.Random random;
  final List<OceanFish> fish = [];
  final List<OceanSpark> sparks = [];
  static const worldCenter = Offset(1200, 1100);
  static const fullWorld = Rect.fromLTWH(0, 0, 2400, 2200);
  static const _regions = [
    'Arrecife costero',
    'Jardines de coral',
    'Mar abierto',
    'Aguas profundas',
  ];
  static const _widths = [780.0, 1240.0, 1800.0, 2400.0];
  static const _heights = [1000.0, 1420.0, 1800.0, 2200.0];
  static const _zooms = [1.0, .84, .69, .55];
  Size size = Size.zero;
  Offset position = worldCenter, target = worldCenter, camera = worldCenter;
  Offset velocity = Offset.zero;
  Offset? _heldPoint;
  double radius = 15, elapsed = 0, invincible = 0, boost = 0, zoom = 1;
  double _spawnClock = 0, _nextShield = 20, _comboClock = 0;
  double growthNotice = 0, frenzyTime = 0;
  int hearts = 3, eaten = 0, score = 0, combo = 0, bestCombo = 0;
  int facing = 1;
  bool shield = false, revived = false;
  Offset? pearl;
  OceanStatus status = OceanStatus.playing;
  int get goal => 55 + math.min(45, (level - 1) * 3);
  int get growthStage => eaten >= 42
      ? 3
      : eaten >= 24
      ? 2
      : eaten >= 10
      ? 1
      : 0;
  int get nextMilestone => switch (growthStage) {
    0 => 10,
    1 => 24,
    2 => 42,
    _ => goal,
  };
  String get region => _regions[growthStage];
  double get progress => (eaten / goal).clamp(0.0, 1.0).toDouble();
  OceanBiome get biome => OceanBiome.forLevel(level);
  double get unit => size.isEmpty ? 1 : size.shortestSide / 360;
  double get cameraScale => unit * zoom;
  Rect get worldBounds => Rect.fromCenter(
    center: worldCenter,
    width: _widths[growthStage],
    height: _heights[growthStage],
  );
  Rect get visibleWorld => Rect.fromCenter(
    center: camera,
    width: size.width / cameraScale,
    height: size.height / cameraScale,
  );
  bool get dashing => boost > 4.1;
  bool edible(OceanFish other) =>
      other.radius <= radius * (dashing ? 1.06 : .90);
  bool dangerous(OceanFish other) => other.radius >= radius * 1.10;

  Offset screenToWorld(Offset point) =>
      camera + (point - size.center(Offset.zero)) / cameraScale;
  Offset worldToScreen(Offset point) =>
      size.center(Offset.zero) + (point - camera) * cameraScale;
  Offset _clamp(Offset p, Rect bounds, double margin) => Offset(
    p.dx.clamp(bounds.left + margin, bounds.right - margin).toDouble(),
    p.dy.clamp(bounds.top + margin, bounds.bottom - margin).toDouble(),
  );
  Offset _cameraLimit(Offset p) {
    final bounds = worldBounds;
    final halfX = size.width / cameraScale / 2,
        halfY = size.height / cameraScale / 2;
    return Offset(
      halfX * 2 >= bounds.width
          ? bounds.center.dx
          : p.dx.clamp(bounds.left + halfX, bounds.right - halfX).toDouble(),
      halfY * 2 >= bounds.height
          ? bounds.center.dy
          : p.dy.clamp(bounds.top + halfY, bounds.bottom - halfY).toDouble(),
    );
  }

  void resize(Size next) {
    if (next.isEmpty || next == size) return;
    final first = size.isEmpty;
    size = next;
    camera = _cameraLimit(camera);
    if (first) {
      for (var i = 0; i < 24; i++) {
        spawn(initial: true, safe: i < 17);
      }
    }
  }

  void aim(Offset point) =>
      target = _clamp(screenToWorld(point), worldBounds, radius);
  void hold(Offset point) {
    _heldPoint = point;
    aim(point);
  }

  void release() {
    _heldPoint = null;
    target = position;
  }

  void dash() {
    if (status == OceanStatus.playing && boost <= 0) boost = 5;
  }

  bool revive() {
    if (status != OceanStatus.lost || revived) return false;
    revived = true;
    hearts = 2;
    invincible = 3;
    status = OceanStatus.playing;
    return true;
  }

  void spawn({bool initial = false, bool safe = false}) {
    if (size.isEmpty || fish.length >= 85) return;
    final bounds = worldBounds;
    final view = visibleWorld;
    final area = view
        .inflate(initial ? 150 : 110)
        .intersect(bounds.deflate(30));
    if (area.isEmpty) return;
    Offset? location;
    for (var attempt = 0; attempt < 16; attempt++) {
      final p = Offset(
        area.left + random.nextDouble() * area.width,
        area.top + random.nextDouble() * area.height,
      );
      if ((p - position).distance < (initial ? 72 : 135)) continue;
      if (!initial && view.deflate(24).contains(p)) continue;
      if (fish.any((f) => (f.position - p).distance < 25)) continue;
      location = p;
      break;
    }
    if (location == null) return;
    final roll = random.nextDouble();
    final tier = safe
        ? random.nextInt(growthStage + 1)
        : (roll < .48
              ? random.nextInt(growthStage + 1)
              : roll < .78
              ? math.min(4, growthStage + 1)
              : math.min(4, growthStage + 2));
    const minRadius = [6.0, 11.0, 17.0, 24.0, 36.0];
    const maxRadius = [10.0, 15.0, 22.0, 30.0, 52.0];
    var r =
        minRadius[tier] +
        random.nextDouble() * (maxRadius[tier] - minRadius[tier]);
    if (safe) r = math.min(r, radius * .84);
    final speed = 35 + random.nextDouble() * 35 + math.min(20, level * 1.5);
    final direction = random.nextBool() ? 1.0 : -1.0;
    fish.add(
      OceanFish(
        location,
        r,
        Offset(direction * speed, (random.nextDouble() - .5) * 28),
        tier >= 2 ? 4 + random.nextInt(2) : random.nextInt(4),
        random.nextDouble() * math.pi * 2,
      ),
    );
  }

  void _burst(Offset point, Color color, int count) {
    for (var i = 0; i < count; i++) {
      sparks.add(
        OceanSpark(
          point,
          .55 + random.nextDouble() * .3,
          random.nextDouble() * math.pi * 2,
          color,
        ),
      );
    }
  }

  void step(double delta) {
    if (status != OceanStatus.playing || size.isEmpty || delta <= 0) return;
    final dt = math.min(delta, .05);
    elapsed += dt;
    invincible = math.max(0.0, invincible - dt);
    boost = math.max(0.0, boost - dt);
    frenzyTime = math.max(0.0, frenzyTime - dt);
    growthNotice = math.max(0.0, growthNotice - dt);
    _comboClock -= dt;
    if (_comboClock <= 0) combo = 0;
    final held = _heldPoint;
    if (held != null) aim(held);
    final motion = target - position;
    final speed =
        (170 +
                growthStage * 25 +
                (dashing ? 185 : 0) +
                (frenzyTime > 0 ? 45 : 0))
            .toDouble();
    if (motion.distance > 1) {
      final intensity = (motion.distance / 85).clamp(.24, 1.0).toDouble();
      final desired = motion / motion.distance * speed * intensity;
      velocity = Offset.lerp(velocity, desired, 1 - math.exp(-10 * dt))!;
      if (velocity.dx.abs() > 2) facing = velocity.dx > 0 ? 1 : -1;
    } else {
      velocity = Offset.lerp(velocity, Offset.zero, 1 - math.exp(-12 * dt))!;
    }
    position += velocity * dt;
    position = _clamp(position, worldBounds, radius);
    zoom += (_zooms[growthStage] - zoom) * (1 - math.exp(-2.0 * dt));
    camera = _cameraLimit(
      Offset.lerp(camera, position + velocity * .16, 1 - math.exp(-6.5 * dt))!,
    );
    _spawnClock += dt;
    final interval = math.max(.22, .58 - growthStage * .08);
    if (_spawnClock >= interval) {
      _spawnClock -= interval;
      final localPrey = fish
          .where(
            (f) => edible(f) && visibleWorld.inflate(130).contains(f.position),
          )
          .length;
      spawn(safe: localPrey < 12 + growthStage * 4);
    }
    if (elapsed >= _nextShield && pearl == null) {
      final view = visibleWorld.intersect(worldBounds).deflate(35);
      if (!view.isEmpty)
        pearl = Offset(
          view.left + random.nextDouble() * view.width,
          view.top + random.nextDouble() * view.height,
        );
      _nextShield = elapsed + 25;
    }
    if (pearl != null && (pearl! - position).distance > 900) pearl = null;
    if (pearl != null && (pearl! - position).distance < radius + 9) {
      shield = true;
      _burst(pearl!, const Color(0xffb6faff), 12);
      pearl = null;
    }
    for (final other in List<OceanFish>.of(fish)) {
      final difference = position - other.position;
      final distance = difference.distance;
      final chase =
          dangerous(other) &&
          distance > 1 &&
          distance < 120 + other.radius * 2.2 &&
          other.kind >= 4;
      final flee =
          edible(other) &&
          distance > 1 &&
          distance < 40 + radius &&
          other.radius >= 11;
      if (chase || flee) {
        final desired =
            difference / distance * (chase ? 100 + growthStage * 8.0 : -85.0);
        other.velocity = Offset.lerp(
          other.velocity,
          desired,
          math.min(1.0, dt * 2.8),
        )!;
      }
      final drift = math.sin(elapsed * 2 + other.phase) * 11;
      other.position += (other.velocity + Offset(0, drift)) * dt;
      final b = worldBounds.deflate(other.radius);
      if (!b.contains(other.position)) {
        final vx = other.position.dx <= b.left
            ? other.velocity.dx.abs()
            : other.position.dx >= b.right
            ? -other.velocity.dx.abs()
            : other.velocity.dx;
        final vy = other.position.dy <= b.top
            ? other.velocity.dy.abs()
            : other.position.dy >= b.bottom
            ? -other.velocity.dy.abs()
            : other.velocity.dy;
        other.velocity = Offset(vx, vy);
        other.position = _clamp(other.position, worldBounds, other.radius);
      }
      if (!visibleWorld.inflate(330).contains(other.position) &&
          (other.position - position).distance > 450) {
        fish.remove(other);
        continue;
      }
      final contact = (radius + other.radius) * .72;
      if ((other.position - position).distance > contact) continue;
      if (edible(other)) {
        fish.remove(other);
        final previousStage = growthStage;
        eaten++;
        combo++;
        bestCombo = math.max(bestCombo, combo);
        _comboClock = 4;
        score += 100 + (math.min(combo, 10) - 1) * 25;
        radius = 15 + math.min(25.0, eaten * .29);
        _burst(other.position, const Color(0xffffd17b), 7);
        if (combo % 5 == 0) {
          frenzyTime = math.max(frenzyTime, 3.5);
          score += 250;
          for (var i = 0; i < 3; i++) {
            spawn(initial: true, safe: true);
          }
        }
        if (growthStage != previousStage) {
          growthNotice = 3;
          _burst(position, const Color(0xff8cf6d6), 22);
          for (var i = 0; i < 10; i++) {
            spawn(initial: true, safe: i < 7);
          }
        }
        if (eaten >= goal) {
          status = OceanStatus.won;
          break;
        }
      } else if (dangerous(other) && invincible <= 0) {
        if (dashing && other.radius <= radius * 1.45) {
          fish.remove(other);
          score += 350;
          combo++;
          bestCombo = math.max(bestCombo, combo);
          _comboClock = 4;
          _burst(other.position, const Color(0xff8cf6d6), 16);
          continue;
        }
        if (shield) {
          shield = false;
        } else {
          hearts--;
          combo = 0;
        }
        fish.remove(other);
        invincible = 2.5;
        _burst(position, const Color(0xffff827b), 13);
        if (hearts <= 0) {
          status = OceanStatus.lost;
          break;
        }
      }
    }
    for (final spark in sparks) {
      spark.life -= dt;
      spark.position +=
          Offset(math.cos(spark.angle), math.sin(spark.angle)) * (45 * dt);
    }
    sparks.removeWhere((s) => s.life <= 0);
  }
}
