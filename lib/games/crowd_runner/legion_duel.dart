import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'crowd_model.dart';
import 'crowd_theater.dart';
import 'legion_units.dart';

class LegionDuel {
  const LegionDuel({
    required this.mode,
    required this.theater,
    required this.allies,
    required this.enemies,
    required this.time,
    required this.intent,
    required this.order,
    required this.timing,
    required this.hitAge,
    required this.loss,
    required this.damage,
    required this.rally,
    required this.result,
    this.orderProgress = 1,
  });
  static const introDuration = .44, hitDuration = .78, exitDuration = .42;
  final LegionMode mode;
  final CrowdTheater theater;
  final int allies, enemies, loss, damage;
  final double time, timing, orderProgress;
  final double? hitAge;
  final LegionThreat intent;
  final LegionOrder? order;
  final bool rally;
  final String result;
  static const blue = Color(0xff64d7dc), red = Color(0xffee8269);
  static const ink = Color(0xff17232e),
      steel = Color(0xffd0dce3),
      gold = Color(0xffffd38b);
  static LegionOrder enemyAction(LegionThreat intent) => switch (intent) {
    LegionThreat.charge => LegionOrder.dash,
    LegionThreat.shield => LegionOrder.guard,
    LegionThreat.volley => LegionOrder.dash,
  };
  static int visible(int count, LegionMode mode) =>
      math.min(math.max(0, count), mode == LegionMode.infantry ? 12 : 6);
  double get _motion => hitAge == null
      ? (1 - timing).clamp(0.0, 1.0).toDouble() * .28
      : math.sin((hitAge!.clamp(0.0, 1.0)) * math.pi);
  void _line(Canvas c, Offset a, Offset b, Color color, double width) =>
      c.drawLine(
        a,
        b,
        Paint()
          ..color = color
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round,
      );
  void _oval(Canvas c, double x, double y, double w, double h, Color color) =>
      c.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: w, height: h),
        Paint()..color = color,
      );
  void _rect(
    Canvas c,
    double x,
    double y,
    double w,
    double h,
    Color color, [
    double radius = 2,
  ]) => c.drawRRect(
    RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(radius)),
    Paint()..color = color,
  );
  void _poly(
    Canvas c,
    List<Offset> points,
    Color fill, {
    Color? edge,
    double width = 1.1,
  }) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    path.close();
    c.drawPath(path, Paint()..color = fill);
    if (edge != null)
      c.drawPath(
        path,
        Paint()
          ..color = edge
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeJoin = StrokeJoin.round,
      );
  }

  void _text(Canvas c, String text, Offset center, double size, Color color) {
    final p = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: FontWeight.w800,
          shadows: const [
            Shadow(color: Colors.black87, blurRadius: 4, offset: Offset(0, 1)),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    p.paint(c, center - Offset(p.width / 2, p.height / 2));
  }

  void paint(Canvas c, Size size) {
    if (size.isEmpty) return;
    final w = size.width, h = size.height;
    final scale = math.min(w / 370, h / 340).clamp(.25, 2.4).toDouble();
    final air = mode == LegionMode.air;
    final sky = air ? const Color(0xff245e8b) : Color(theater.sky);
    final horizon = air ? const Color(0xffa0d5ec) : Color(theater.horizon);
    final floor = air ? const Color(0xff4c86ad) : Color(theater.ground);
    final frame = Offset.zero & size;
    c.save();
    c.clipRect(frame);
    c.drawRect(
      frame,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [sky, horizon, floor],
          stops: const [0, .48, 1],
        ).createShader(frame),
    );
    if (air) {
      for (var i = 0; i < 12; i++) {
        final x =
            ((i * .183 * w - time * 10) % (w + 100) + w + 100) % (w + 100) - 50;
        final y = h * (.32 + (i % 4) * .16);
        for (var j = 0; j < 3; j++) {
          _oval(
            c,
            x + j * 17 * scale,
            y - j * 4 * scale,
            (74 + j * 12) * scale,
            16 * scale,
            const Color(0x55ffffff),
          );
        }
      }
    } else {
      for (var layer = 0; layer < 2; layer++) {
        final pts = <Offset>[Offset(0, h)];
        for (var i = 0; i <= 12; i++) {
          pts.add(
            Offset(
              w * i / 12,
              h * (.43 + layer * .12 + math.sin(i * 1.9 + layer * 3) * .04),
            ),
          );
        }
        pts.add(Offset(w, h));
        _poly(c, pts, Color.lerp(floor, ink, layer == 0 ? 0.27 : 0.12)!);
      }
      final field = Rect.fromLTWH(0, h * .59, w, h * .41);
      c.drawRect(
        field,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(theater.road), Color.lerp(floor, ink, .44)!],
          ).createShader(field),
      );
      for (var i = 0; i < 34; i++) {
        final x = w * ((i * 37 % 101) / 101),
            y = h * (.62 + (i * 23 % 37) / 100);
        _line(
          c,
          Offset(x, y),
          Offset(x + 9 * scale, y),
          const Color(0x227b8585),
          1 * scale,
        );
      }
    }
    final action = order;
    final foe = rally ? LegionOrder.guard : enemyAction(intent);
    final volley = !rally && intent == LegionThreat.volley;
    final centerY = math.max(h * .65, math.min(h * .74, 166 * scale));
    final spacing = math.min(30 * scale, h * .105);
    final ownCenter = Offset(w * .24, centerY),
        foeCenter = Offset(w * .76, centerY);
    _oval(
      c,
      ownCenter.dx,
      centerY + 22 * scale,
      w * .42,
      25 * scale,
      blue.withValues(alpha: .10),
    );
    _oval(
      c,
      foeCenter.dx,
      centerY + 22 * scale,
      w * .42,
      25 * scale,
      red.withValues(alpha: .10),
    );
    _text(
      c,
      'ALIADOS',
      Offset(w * .23, math.max(h * .48, centerY - spacing * 1.5 - 35 * scale)),
      11 * scale,
      blue,
    );
    _text(
      c,
      'ENEMIGO',
      Offset(w * .77, math.max(h * .48, centerY - spacing * 1.5 - 35 * scale)),
      11 * scale,
      red,
    );
    _formation(
      c,
      size,
      ownCenter,
      scale,
      spacing,
      allies,
      loss,
      true,
      action,
      false,
    );
    _formation(
      c,
      size,
      foeCenter,
      scale,
      spacing,
      enemies,
      damage,
      false,
      foe,
      volley,
    );
    if (hitAge != null) {
      final age = hitAge!.clamp(0.0, 1.0).toDouble();
      if (volley) {
        for (var i = 0; i < 7; i++) {
          final t = (age * 1.9 - i * .075).clamp(0.0, 1.0).toDouble();
          if (t == 0 || t == 1) continue;
          final from = foeCenter + Offset(0, -25 * scale + i * 3 * scale);
          final to = ownCenter + Offset(0, -i * 4 * scale);
          final pos =
              Offset.lerp(from, to, t)! +
              Offset(0, -math.sin(t * math.pi) * h * .25);
          _line(c, pos + Offset(16 * scale, -5 * scale), pos, gold, 2 * scale);
          _poly(c, [
            pos,
            pos + Offset(7 * scale, -4 * scale),
            pos + Offset(6 * scale, 5 * scale),
          ], steel);
        }
      } else {
        if (action == LegionOrder.dash)
          _strike(c, ownCenter, foeCenter, scale, age, blue);
        if (foe == LegionOrder.dash)
          _strike(c, foeCenter, ownCenter, scale, age, red);
      }
      if (age > .2) {
        final alpha = (1 - (age - .2) * .8).clamp(0.0, 1.0).toDouble();
        if (action == LegionOrder.guard)
          _shieldFlash(
            c,
            ownCenter + Offset(18 * scale, -12 * scale),
            scale,
            age,
            blue,
          );
        if (foe == LegionOrder.guard)
          _shieldFlash(
            c,
            foeCenter + Offset(-18 * scale, -12 * scale),
            scale,
            age,
            red,
          );
        _text(
          c,
          '−$loss',
          ownCenter + Offset(0, (-34 - age * 17) * scale),
          17 * scale,
          loss == 0 ? blue : gold.withValues(alpha: alpha),
        );
        _text(
          c,
          '−$damage',
          foeCenter + Offset(0, (-34 - age * 17) * scale),
          17 * scale,
          gold.withValues(alpha: alpha),
        );
      }
      _text(
        c,
        result.toUpperCase(),
        Offset(w * .5, h * .35),
        math.min(17 * scale, w / 25),
        gold,
      );
    }
    _text(
      c,
      action == null ? 'ESPERANDO ORDEN' : action.title.toUpperCase(),
      Offset(w * .24, h * .94),
      10 * scale,
      blue,
    );
    _text(
      c,
      rally ? 'GUARDIA' : mode.threatTitle(intent),
      Offset(w * .76, h * .94),
      10 * scale,
      red,
    );
    c.restore();
  }

  void _formation(
    Canvas c,
    Size size,
    Offset center,
    double scale,
    double spacing,
    int count,
    int casualties,
    bool ally,
    LegionOrder? action,
    bool volley,
  ) {
    final n = visible(count, mode);
    final before = visible(count + casualties, mode);
    final resolving = hitAge != null;
    final age = hitAge ?? 0.0;
    final display = resolving ? math.max(n, before) : n;
    final fallCount = resolving && casualties > 0 && display > 0
        ? math.min(
            display,
            math.max(
              1,
              (display * casualties / math.max(1, count + casualties)).ceil(),
            ),
          )
        : 0;
    final direction = ally ? 1.0 : -1.0;
    final pose = Curves.easeOutCubic.transform(
      resolving
          ? 1.0
          : ally
          ? orderProgress
          : ((1 - timing) * 5).clamp(0.0, 1.0).toDouble(),
    );
    final cols = mode == LegionMode.infantry ? 3 : 2;
    final rows = math.max(1, (display / cols).ceil());
    final sizeFactor = mode == LegionMode.infantry
        ? 1.0
        : mode == LegionMode.cavalry
        ? 0.84
        : 0.80;
    for (var i = display - 1; i >= 0; i--) {
      final row = i ~/ cols, col = i % cols;
      final side = (row - (rows - 1) / 2);
      final spread = action == LegionOrder.arc
          ? 1 + .70 * pose
          : action == LegionOrder.guard
          ? 1 - .20 * pose
          : 1.0;
      final lateral =
          (col - (cols - 1) / 2) *
          (mode == LegionMode.infantry ? 24 : 43) *
          scale;
      final closeCombat =
          mode == LegionMode.infantry || mode == LegionMode.cavalry;
      final reach = closeCombat ? size.width * .34 : 20 * scale;
      final lunge = action == LegionOrder.dash && !volley
          ? _motion * reach
          : 0.0;
      final rowSpacing = math.min(
        spacing * spread,
        size.height * .32 / math.max(1, rows - 1),
      );
      final p = Offset(
        center.dx + direction * (lateral * spread + lunge),
        center.dy + side * rowSpacing,
      );
      final clamped = Offset(
        p.dx.clamp(19 * scale, size.width - 19 * scale).toDouble(),
        p.dy.clamp(size.height * .49, size.height * .86).toDouble(),
      );
      final fallen = resolving && i >= display - fallCount;
      if (fallen && age > .82) continue;
      c.save();
      c.translate(clamped.dx, clamped.dy);
      c.scale(direction * scale * sizeFactor, scale * sizeFactor);
      if (fallen) {
        c.translate(-age * 12, age * 12);
        c.rotate(-age * 1.35);
        c.saveLayer(
          const Rect.fromLTWH(-65, -65, 130, 130),
          Paint()
            ..color = Colors.white.withValues(
              alpha: (1 - age).clamp(0.0, 1.0).toDouble(),
            ),
        );
      }
      final color = ally ? blue : red;
      final phase = time * 7 + i * 1.71;
      final guard = action == LegionOrder.guard;
      final attack = action == LegionOrder.dash;
      if (mode != LegionMode.air)
        _oval(c, 0, 2, 36, 8, const Color(0x66152026));
      switch (mode) {
        case LegionMode.infantry:
          _soldier(c, color, guard, attack, phase, volley: volley, pose: pose);
          break;
        case LegionMode.armor:
          _tank(c, color, guard, attack);
          break;
        case LegionMode.cavalry:
          _horse(c, color, guard, attack, phase, pose);
          break;
        case LegionMode.air:
          _jet(c, color, guard, attack, phase);
          break;
      }
      if (fallen) c.restore();
      c.restore();
    }
  }

  void _shield(Canvas c, Offset p, Color color) {
    c.save();
    c.translate(p.dx, p.dy);
    _poly(
      c,
      const [
        Offset(-7, -11),
        Offset(6, -9),
        Offset(8, 3),
        Offset(1, 11),
        Offset(-7, 5),
      ],
      ink,
      edge: steel,
      width: 1.7,
    );
    _poly(c, const [
      Offset(-4, -7),
      Offset(3, -6),
      Offset(5, 3),
      Offset(1, 7),
      Offset(-4, 3),
    ], color);
    _line(c, const Offset(0, -6), const Offset(0, 5), steel, 1.4);
    c.restore();
  }

  void _soldier(
    Canvas c,
    Color color,
    bool guard,
    bool attack,
    double phase, {
    bool volley = false,
    double pose = 1,
  }) {
    final gait = attack ? math.sin(phase) * 4 : 0.0;
    _line(c, const Offset(-3, -12), Offset(-6 + gait, -1), ink, 6);
    _line(c, const Offset(3, -12), Offset(6 - gait, -1), ink, 6);
    _line(c, Offset(-6 + gait, -1), Offset(-2 + gait, -1), steel, 3);
    _line(c, Offset(6 - gait, -1), Offset(10 - gait, -1), steel, 3);
    _poly(
      c,
      const [Offset(-7, -26), Offset(3, -24), Offset(4, -12), Offset(-10, -9)],
      Color.lerp(color, ink, .5)!,
      edge: ink,
    );
    _rect(c, -6, -25, 13, 15, color, 4);
    _line(c, const Offset(-4, -12), const Offset(6, -12), ink, 2.5);
    _oval(c, 2, -30, 12, 13, ink);
    _oval(c, 3, -29, 10, 10, const Color(0xffd3aa87));
    _poly(
      c,
      const [
        Offset(-4, -30),
        Offset(-3, -36),
        Offset(5, -36),
        Offset(9, -30),
        Offset(5, -27),
        Offset(-4, -29),
      ],
      steel,
      edge: ink,
    );
    _line(c, const Offset(4, -30), const Offset(10, -30), ink, 2);
    final hand = guard
        ? Offset.lerp(const Offset(4, -17), const Offset(8, -23), pose)!
        : Offset(attack ? 12 : 4, attack ? -19 : -17);
    _line(c, const Offset(2, -23), hand, steel, 5);
    if (volley) {
      final bow = Path()
        ..moveTo(12, -35)
        ..quadraticBezierTo(28, -23, 12, -10);
      c.drawPath(
        bow,
        Paint()
          ..color = gold
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
      _line(c, const Offset(12, -35), const Offset(7, -23), steel, 1);
      _line(c, const Offset(7, -23), const Offset(12, -10), steel, 1);
      _line(c, const Offset(6, -23), const Offset(27, -23), steel, 1.5);
    } else if (guard) {
      _shield(
        c,
        Offset.lerp(const Offset(-8, -16), const Offset(12, -22), pose)!,
        color,
      );
    } else {
      final a = attack ? Offset(28, -19 - 7 * _motion) : const Offset(12, -34);
      _line(c, hand, a, ink, 4);
      _line(c, hand, a, steel, 2.3);
      _line(
        c,
        hand + const Offset(2, -4),
        hand + const Offset(2, 4),
        gold,
        2.5,
      );
      _shield(c, const Offset(-8, -16), color);
    }
  }

  void _tank(Canvas c, Color color, bool guard, bool attack) {
    final hull = Color.lerp(color, ink, .36)!;
    _rect(c, -24, -12, 48, 14, ink, 7);
    for (var i = 0; i < 6; i++) {
      _oval(c, -17 + i * 7, -5, 7, 7, steel);
      _oval(c, -17 + i * 7, -5, 4, 4, ink);
    }
    _poly(
      c,
      const [
        Offset(-22, -11),
        Offset(-19, -22),
        Offset(15, -22),
        Offset(25, -13),
        Offset(20, -8),
        Offset(-22, -8),
      ],
      hull,
      edge: ink,
    );
    _poly(
      c,
      const [
        Offset(-13, -22),
        Offset(-7, -30),
        Offset(9, -30),
        Offset(15, -23),
      ],
      color,
      edge: ink,
    );
    final recoil = attack ? _motion * 5 : 0.0;
    _line(
      c,
      Offset(8 - recoil, -25),
      Offset(33 - recoil, guard ? -20 : -25),
      ink,
      7,
    );
    _line(
      c,
      Offset(8 - recoil, -26),
      Offset(33 - recoil, guard ? -21 : -26),
      steel,
      3.2,
    );
    if (guard) {
      _poly(
        c,
        const [
          Offset(15, -23),
          Offset(25, -18),
          Offset(25, -8),
          Offset(16, -8),
        ],
        steel,
        edge: ink,
      );
    }
    _rect(c, -18, -18, 6, 3, gold);
  }

  void _horse(
    Canvas c,
    Color color,
    bool guard,
    bool attack,
    double phase,
    double pose,
  ) {
    const coat = Color(0xff966747);
    final stride = attack ? math.sin(phase) * 7 : math.sin(phase) * .9;
    for (final x in [-13.0, 11.0]) {
      _line(c, Offset(x, -13), Offset(x + stride, -1), ink, 4);
      _line(c, Offset(x + stride, -1), Offset(x + stride + 4, -1), steel, 2);
    }
    _line(c, const Offset(-21, -20), Offset(-29, -8 + stride), ink, 4);
    _oval(c, -3, -16, 40, 17, coat);
    _poly(
      c,
      const [
        Offset(10, -20),
        Offset(15, -35),
        Offset(23, -36),
        Offset(29, -26),
        Offset(23, -20),
        Offset(17, -24),
        Offset(17, -12),
      ],
      coat,
      edge: ink,
    );
    _poly(
      c,
      const [
        Offset(17, -34),
        Offset(16, -42),
        Offset(22, -36),
        Offset(24, -41),
        Offset(25, -34),
      ],
      coat,
      edge: ink,
    );
    _oval(c, 23, -32, 3, 3, ink);
    _line(c, const Offset(16, -36), const Offset(12, -23), ink, 3);
    _rect(c, -10, -25, 17, 9, color, 3);
    c.save();
    c.translate(-5, -19);
    c.scale(.75);
    _soldier(c, color, guard, attack, phase, pose: pose);
    c.restore();
    if (attack && !guard)
      _line(c, const Offset(0, -37), const Offset(39, -29), gold, 2.3);
  }

  void _jet(Canvas c, Color color, bool guard, bool attack, double phase) {
    c.translate(0, -12 + math.sin(phase * .6) * 2);
    if (guard) c.rotate(-.13);
    _poly(c, const [
      Offset(-23, -3),
      Offset(-52, -7),
      Offset(-36, 0),
      Offset(-53, 8),
      Offset(-23, 4),
    ], const Color(0x88d8f5ff));
    _poly(
      c,
      const [
        Offset(-25, -5),
        Offset(-23, -18),
        Offset(-13, -17),
        Offset(-7, -5),
      ],
      Color.lerp(color, ink, .28)!,
      edge: ink,
    );
    _poly(
      c,
      const [Offset(-5, -5), Offset(-18, 12), Offset(-6, 12), Offset(13, 1)],
      Color.lerp(color, ink, .25)!,
      edge: ink,
    );
    _poly(
      c,
      const [
        Offset(-26, -6),
        Offset(5, -8),
        Offset(18, -5),
        Offset(33, 0),
        Offset(17, 5),
        Offset(-24, 5),
      ],
      color,
      edge: ink,
    );
    _poly(
      c,
      const [
        Offset(4, -8),
        Offset(11, -13),
        Offset(19, -9),
        Offset(22, -5),
        Offset(6, -5),
      ],
      const Color(0xff29445b),
      edge: steel,
      width: .8,
    );
    _line(c, const Offset(-19, -2), const Offset(24, -1), steel, 1.1);
    _oval(c, -25, 0, 6, 7, ink);
    _oval(c, -27, 0, 4, 4, gold);
    if (attack) _line(c, const Offset(0, 7), const Offset(12, 7), steel, 3);
  }

  void _strike(
    Canvas c,
    Offset from,
    Offset to,
    double scale,
    double age,
    Color color,
  ) {
    final p =
        Offset.lerp(from, to, (age * 1.6).clamp(0.0, 1.0).toDouble())! +
        Offset(0, -15 * scale);
    if (age < .65) {
      final dir = to.dx > from.dx ? 1.0 : -1.0;
      if (mode == LegionMode.infantry || mode == LegionMode.cavalry) {
        if (age > .23) {
          final strikePoint =
              Offset.lerp(from, to, .73)! + Offset(0, -18 * scale);
          final arc = Rect.fromCenter(
            center: strikePoint,
            width: 31 * scale,
            height: 34 * scale,
          );
          c.drawArc(
            arc,
            dir > 0 ? -1.3 : 1.8,
            1.6,
            false,
            Paint()
              ..color = gold
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3 * scale
              ..strokeCap = StrokeCap.round,
          );
        }
      } else {
        _line(
          c,
          p - Offset(dir * 25 * scale, 0),
          p,
          gold,
          mode == LegionMode.armor ? 4 * scale : 2 * scale,
        );
        _oval(c, p.dx, p.dy, 7 * scale, 7 * scale, steel);
      }
    }
    if (age > .22 && age < .78) {
      final radius = (age - .22) * 35 * scale;
      for (var i = 0; i < 8; i++) {
        final angle = i * math.pi / 4;
        final v = Offset(math.cos(angle), math.sin(angle));
        _line(
          c,
          to + Offset(0, -15 * scale) + v * radius,
          to + Offset(0, -15 * scale) + v * (radius + 6 * scale),
          color,
          2 * scale,
        );
      }
    }
  }

  void _shieldFlash(Canvas c, Offset p, double scale, double age, Color color) {
    c.drawOval(
      Rect.fromCenter(
        center: p,
        width: (20 + age * 23) * scale,
        height: (37 + age * 12) * scale,
      ),
      Paint()
        ..color = color.withValues(alpha: (1 - age) * .85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5 * scale,
    );
  }
}
