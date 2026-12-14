import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'ocean_model.dart';

class OceanPainter extends CustomPainter {
  OceanPainter(this.game, Listenable repaint, {this.atlas})
    : super(repaint: repaint);
  final OceanEngine game;
  final ui.Image? atlas;
  @override
  void paint(Canvas c, Size s) {
    final t = game.elapsed;
    final screen = Offset.zero & s;
    c.drawRect(screen, Paint()..color = const Color(0xff082e45));
    c.save();
    c.clipRect(screen);
    c.translate(s.width / 2, s.height / 2);
    c.scale(game.cameraScale);
    c.translate(-game.camera.dx, -game.camera.dy);
    final world = OceanEngine.fullWorld;
    final bounds = game.worldBounds;
    final view = game.visibleWorld;
    c.drawRect(
      world,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(game.biome.light),
            Color(game.biome.dark),
            const Color(0xff061c32),
          ],
          stops: const [0, .55, 1],
        ).createShader(world),
    );
    final visible = view.inflate(100).intersect(world);
    for (var i = 0; i < 13; i++) {
      final x = i * 205.0 - 100 + math.sin(t * .25 + i) * 20;
      final beam = Path()
        ..moveTo(x, 0)
        ..lineTo(x + 35, 0)
        ..lineTo(x + 620, world.height)
        ..lineTo(x + 330, world.height)
        ..close();
      c.drawPath(beam, Paint()..color = const Color(0x12d5ffff));
    }
    for (
      var gx = (visible.left / 180).floor();
      gx <= (visible.right / 180).ceil();
      gx++
    ) {
      for (
        var gy = (visible.top / 180).floor();
        gy <= (visible.bottom / 180).ceil();
        gy++
      ) {
        final rng = math.Random(gx * 7391 + gy * 9137 + game.level * 41);
        final center = Offset(
          gx * 180 + 30 + rng.nextDouble() * 120,
          gy * 180 + 35 + rng.nextDouble() * 110,
        );
        if (!world.contains(center)) continue;
        final depth = center.dy / world.height;
        final rock = Color.lerp(
          Color(game.biome.dark),
          const Color(0xff77c5bd),
          .22,
        )!;
        c.drawOval(
          Rect.fromCenter(
            center: center,
            width: 65 + rng.nextDouble() * 80,
            height: 28 + rng.nextDouble() * 30,
          ),
          Paint()..color = rock.withValues(alpha: .40),
        );
        if (rng.nextBool()) {
          final palette = depth < .55
              ? const [Color(0xffe58182), Color(0xffa66c9f), Color(0xffe5ae76)]
              : const [Color(0xff397d86), Color(0xff5e92a7), Color(0xff668bb4)];
          for (var j = 0; j < 5; j++) {
            final x = center.dx + (j - 2) * 10;
            final h = 12 + rng.nextDouble() * 35;
            final sway = math.sin(t * 1.2 + gx + gy + j) * 4;
            final stem = Path()
              ..moveTo(x, center.dy)
              ..quadraticBezierTo(
                x - 5,
                center.dy - h * .55,
                x + sway + (j - 2) * 4,
                center.dy - h,
              );
            c.drawPath(
              stem,
              Paint()
                ..color = palette[j % 3].withValues(alpha: .65)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 4
                ..strokeCap = StrokeCap.round,
            );
          }
        }
        for (var j = 0; j < 3; j++) {
          final x = gx * 180 + rng.nextDouble() * 180;
          final y =
              gy * 180 + ((rng.nextDouble() * 180 - t * (5 + j * 3)) % 180);
          c.drawCircle(
            Offset(x, y),
            1.3 + j,
            Paint()
              ..color = const Color(0x50d9ffff)
              ..style = PaintingStyle.stroke
              ..strokeWidth = .8,
          );
        }
      }
    }
    if (game.biome == OceanBiome.wreck) {
      const p = Offset(1580, 1430);
      final hull = Path()
        ..moveTo(p.dx - 120, p.dy)
        ..lineTo(p.dx + 140, p.dy + 15)
        ..lineTo(p.dx + 90, p.dy + 74)
        ..lineTo(p.dx - 85, p.dy + 65)
        ..close();
      c.drawPath(hull, Paint()..color = const Color(0xff29434d));
      c.drawLine(
        p,
        p - const Offset(0, 125),
        Paint()
          ..color = const Color(0xff324d59)
          ..strokeWidth = 9,
      );
    }
    final locked = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(world)
      ..addRect(bounds);
    c.drawPath(locked, Paint()..color = const Color(0xb9072339));
    c.drawRect(
      bounds,
      Paint()
        ..color = const Color(0x7796d7df)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 / game.cameraScale,
    );
    c.save();
    c.clipRect(bounds);
    for (final other in game.fish) {
      final r = other.radius;
      if (!view.inflate(r * 2).contains(other.position)) continue;
      _drawFish(
        c,
        other.position,
        r,
        other.velocity.dx >= 0 ? 1 : -1,
        other.kind,
        t + other.phase,
        player: false,
      );
      if (game.dangerous(other)) {
        final p = other.position - Offset(0, r * .88 + 6 / game.cameraScale);
        c.drawCircle(
          p,
          3.2 / game.cameraScale,
          Paint()..color = const Color(0xffff796d),
        );
      }
    }
    final pearl = game.pearl;
    if (pearl != null) {
      c.drawCircle(pearl, 15, Paint()..color = const Color(0x445ef6ff));
      c.drawCircle(
        pearl,
        8,
        Paint()
          ..shader = const RadialGradient(
            colors: [Colors.white, Color(0xff51c6ea), Color(0xff3b8cb4)],
          ).createShader(Rect.fromCircle(center: pearl, radius: 8)),
      );
    }
    final p = game.position, r = game.radius;
    if (game.shield || game.invincible > 0) {
      c.drawCircle(
        p,
        r * 1.35,
        Paint()
          ..color = const Color(0x5557edff)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }
    if (game.invincible <= 0 || (t * 12).floor().isEven)
      _drawFish(c, p, r, game.facing, 0, t, player: true);
    for (final spark in game.sparks) {
      c.drawCircle(
        spark.position,
        2.5,
        Paint()
          ..color = spark.color.withValues(
            alpha: spark.life.clamp(0.0, 1.0).toDouble(),
          ),
      );
    }
    c.restore();
    c.restore();
    _minimap(c, s, bounds, view);
    if (game.growthNotice > 0) {
      final alpha = math.min(1.0, game.growthNotice);
      final text = TextPainter(
        text: TextSpan(
          text: '¡NUEVA ZONA!  ${game.region}',
          style: TextStyle(
            color: const Color(0xffb7ffe8).withValues(alpha: alpha),
            fontSize: 14,
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: s.width - 24);
      final panel = Rect.fromCenter(
        center: Offset(s.width / 2, 108),
        width: text.width + 22,
        height: text.height + 16,
      );
      c.drawRRect(
        RRect.fromRectAndRadius(panel, const Radius.circular(9)),
        Paint()..color = const Color(0xff12394d).withValues(alpha: alpha * .90),
      );
      text.paint(c, panel.center - Offset(text.width / 2, text.height / 2));
    }
  }

  void _drawFish(
    Canvas canvas,
    Offset position,
    double radius,
    int direction,
    int kind,
    double time, {
    required bool player,
  }) {
    final image = atlas;
    if (image == null) {
      fish(canvas, position, radius, direction, kind, time, player: player);
      return;
    }
    final sprite = player ? 4 : (kind >= 4 ? 6 + (kind % 2) : kind % 4);
    final cellWidth = image.width / 4;
    final cellHeight = image.height / 2;
    final source = Rect.fromLTWH(
      (sprite % 4) * cellWidth,
      (sprite ~/ 4) * cellHeight,
      cellWidth,
      cellHeight,
    );
    final bob = math.sin(time * 9) * radius * .035;
    canvas.save();
    canvas.translate(position.dx, position.dy + bob);
    // El atlas mira a la izquierda; se refleja al nadar hacia la derecha.
    canvas.scale(direction > 0 ? -1 : 1, 1);
    final destination = Rect.fromCenter(
      center: Offset.zero,
      width: radius * 3.25,
      height: radius * 2.35,
    );
    canvas.drawImageRect(
      image,
      source,
      destination,
      Paint()..filterQuality = FilterQuality.high,
    );
    canvas.restore();
    if (player) {
      final arrow = Path()
        ..moveTo(position.dx - 5, position.dy - radius * 1.18 - 8)
        ..lineTo(position.dx + 5, position.dy - radius * 1.18 - 8)
        ..lineTo(position.dx, position.dy - radius * 1.18 - 1)
        ..close();
      canvas.drawPath(arrow, Paint()..color = const Color(0xfffbebaa));
    }
  }

  void _minimap(Canvas c, Size s, Rect bounds, Rect view) {
    const width = 88.0, height = 80.0;
    final box = Rect.fromLTWH(s.width - width - 10, 10, width, height);
    final map = box.deflate(4);
    final world = OceanEngine.fullWorld;
    Offset project(Offset p) => Offset(
      map.left + p.dx / world.width * map.width,
      map.top + p.dy / world.height * map.height,
    );
    Rect projectRect(Rect r) =>
        Rect.fromPoints(project(r.topLeft), project(r.bottomRight));
    c.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(8)),
      Paint()..color = const Color(0xc90a2639),
    );
    c.drawRect(projectRect(bounds), Paint()..color = const Color(0xff326c79));
    c.drawRect(
      projectRect(view.intersect(bounds)),
      Paint()
        ..color = const Color(0xffa6e9e3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    c.drawCircle(
      project(game.position),
      2.8,
      Paint()..color = const Color(0xffffd37c),
    );
  }

  static void fish(
    Canvas c,
    Offset p,
    double r,
    int direction,
    int kind,
    double t, {
    required bool player,
  }) {
    if (r <= 0) return;
    final colors = [
      const Color(0xffffa34e),
      const Color(0xff75d9d0),
      const Color(0xffc2a1f0),
      const Color(0xfff4d46d),
      const Color(0xff859bb6),
      const Color(0xffd58a78),
    ];
    final color = player
        ? const Color(0xffffc34f)
        : colors[kind % colors.length];
    final dark = Color.lerp(color, const Color(0xff152d49), .58)!;
    final light = Color.lerp(color, Colors.white, .38)!;
    final shark = kind >= 4 && !player;
    c.save();
    c.translate(p.dx, p.dy);
    c.scale(r * direction, r);
    final tail = Path()
      ..moveTo(-.76, 0)
      ..quadraticBezierTo(-1.15, -.26, -1.46, -.63 + math.sin(t * 11) * .14)
      ..lineTo(-1.35, 0)
      ..lineTo(-1.46, .63 + math.sin(t * 11) * .14)
      ..quadraticBezierTo(-1.09, .28, -.76, 0)
      ..close();
    c.drawPath(tail, Paint()..color = dark);
    final fin = Path()
      ..moveTo(-.48, -.34)
      ..quadraticBezierTo(-.32, -1.04, .04, -.95)
      ..lineTo(.27, -.36)
      ..close();
    c.drawPath(fin, Paint()..color = dark);
    final body = Path()
      ..moveTo(-.98, 0)
      ..cubicTo(-.7, -.67, .45, -.73, shark ? 1.19 : .99, -.11)
      ..quadraticBezierTo(1.17, .12, .79, .35)
      ..cubicTo(.25, .72, -.65, .58, -.98, 0)
      ..close();
    c.drawPath(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [light, color, dark],
        ).createShader(const Rect.fromLTWH(-1, -.75, 2.2, 1.5)),
    );
    c.save();
    c.clipPath(body);
    if (!shark) {
      for (var i = 0; i < 3; i++) {
        final x = -.59 + i * .35;
        final stripe = Path()
          ..moveTo(x, -.7)
          ..quadraticBezierTo(x + .24, -.05, x - .08, .65);
        c.drawPath(
          stripe,
          Paint()
            ..color = dark.withValues(alpha: .48)
            ..style = PaintingStyle.stroke
            ..strokeWidth = .13,
        );
      }
    }
    c.drawOval(
      const Rect.fromLTWH(-.75, .14, 1.6, .55),
      Paint()..color = light.withValues(alpha: .38),
    );
    c.restore();
    final side = Path()
      ..moveTo(.10, .12)
      ..quadraticBezierTo(-.12, .56, -.47, .40)
      ..quadraticBezierTo(-.35, .10, .10, .12)
      ..close();
    c.drawPath(side, Paint()..color = dark);
    c.drawCircle(
      const Offset(.55, -.22),
      .17,
      Paint()..color = const Color(0xfffff9e9),
    );
    c.drawCircle(
      const Offset(.61, -.22),
      .095,
      Paint()..color = const Color(0xff10283b),
    );
    c.drawCircle(const Offset(.64, -.25), .029, Paint()..color = Colors.white);
    final mouth = Path()
      ..moveTo(.72, .19)
      ..quadraticBezierTo(.91, .26, 1.01, .08);
    c.drawPath(
      mouth,
      Paint()
        ..color = dark
        ..style = PaintingStyle.stroke
        ..strokeWidth = .065
        ..strokeCap = StrokeCap.round,
    );
    c.restore();
    if (player) {
      final arrow = Path()
        ..moveTo(p.dx - 5, p.dy - r * .96 - 8)
        ..lineTo(p.dx + 5, p.dy - r * .96 - 8)
        ..lineTo(p.dx, p.dy - r * .96 - 1)
        ..close();
      c.drawPath(arrow, Paint()..color = const Color(0xfffbebaa));
    }
  }

  @override
  bool shouldRepaint(covariant OceanPainter oldDelegate) =>
      oldDelegate.game != game;
}
