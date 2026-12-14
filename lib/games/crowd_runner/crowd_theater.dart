import 'dart:math' as math;
import 'package:flutter/material.dart';

enum CrowdTheater {
  harbor(
    'Puerto industrial',
    0xff193b69,
    0xff81cdeb,
    0xff237f9e,
    0xff425c70,
    0xff7595a6,
  ),
  desert(
    'Cañón del desierto',
    0xff84506a,
    0xffffc486,
    0xffb96740,
    0xff955e43,
    0xffe6b57e,
  ),
  snow(
    'Fortaleza nevada',
    0xff42658c,
    0xffe0f4ff,
    0xffa7c5d9,
    0xff7893a6,
    0xffe4f4ff,
  ),
  city(
    'Distrito neón',
    0xff12132f,
    0xff66528e,
    0xff26304a,
    0xff303951,
    0xff9e70fa,
  ),
  jungle(
    'Templo de la jungla',
    0xff275d59,
    0xffb9db92,
    0xff315e3c,
    0xff86795a,
    0xffc7ba81,
  ),
  volcano(
    'Valle volcánico',
    0xff331b38,
    0xffe46b43,
    0xff402a32,
    0xff4a393c,
    0xffffa449,
  ),
  castle(
    'Reino medieval',
    0xff48618c,
    0xffd9d8b6,
    0xff64865b,
    0xff8a8175,
    0xffd0bd9a,
  ),
  coast(
    'Islas tropicales',
    0xff267da9,
    0xffb8f5ee,
    0xff1aa3a5,
    0xffbda77e,
    0xffffe1ab,
  ),
  ruins(
    'Ciudad abandonada',
    0xff576071,
    0xffb9b9a0,
    0xff696b61,
    0xff555a5d,
    0xffb5b39e,
  ),
  space(
    'Colonia lunar',
    0xff101329,
    0xff3f4b75,
    0xff585b71,
    0xff464c63,
    0xff95d9ff,
  ),
  canyon(
    'Mina de cristal',
    0xff342458,
    0xff9d7aca,
    0xff493965,
    0xff5b507b,
    0xffbc94ff,
  ),
  autumn(
    'Bosque de otoño',
    0xff7d6466,
    0xffffd3a0,
    0xff997342,
    0xff87735b,
    0xffffc366,
  );

  const CrowdTheater(
    this.title,
    this.sky,
    this.horizon,
    this.ground,
    this.road,
    this.accent,
  );
  final String title;
  final int sky, horizon, ground, road, accent;
  String get commander => switch (this) {
    CrowdTheater.harbor => 'El Almirante de hierro',
    CrowdTheater.desert => 'El Escorpión de arena',
    CrowdTheater.snow => 'La Guardia de escarcha',
    CrowdTheater.city => 'El Centinela neón',
    CrowdTheater.jungle => 'El Guardián del templo',
    CrowdTheater.volcano => 'El Titán de ceniza',
    CrowdTheater.castle => 'El Rey de bronce',
    CrowdTheater.coast => 'La Sombra del arrecife',
    CrowdTheater.ruins => 'El Vigía sin reino',
    CrowdTheater.space => 'El Custodio lunar',
    CrowdTheater.canyon => 'El Coloso de cristal',
    CrowdTheater.autumn => 'El Señor del ocaso',
  };

  String get mission => switch (this) {
    CrowdTheater.harbor => 'Recupera el paso de los muelles.',
    CrowdTheater.desert => 'Atraviesa el desfiladero antes del ocaso.',
    CrowdTheater.snow => 'Reúne a la guardia y recupera la fortaleza.',
    CrowdTheater.city => 'Abre una ruta por el distrito sitiado.',
    CrowdTheater.jungle => 'Recupera el estandarte del templo.',
    CrowdTheater.volcano => 'Cruza el valle de ceniza.',
    CrowdTheater.castle => 'Reconquista el puente del reino.',
    CrowdTheater.coast => 'Asegura el paso de las islas.',
    CrowdTheater.ruins => 'Reúne a los guardianes dispersos.',
    CrowdTheater.space => 'Restablece la ruta lunar.',
    CrowdTheater.canyon => 'Recupera el cristal del estandarte.',
    CrowdTheater.autumn => 'Defiende el último camino de otoño.',
  };

  static CrowdTheater forLevel(int level) =>
      values[(math.max(1, level) - 1) % values.length];
}

class CrowdScenery {
  CrowdScenery(
    this.zone,
    this.size,
    this.distance,
    this.time,
    this.level,
    this.project,
  );
  final CrowdTheater zone;
  final Size size;
  final double distance, time;
  final int level;
  final Offset Function(double, double) project;
  Color get ground => Color(zone.ground);
  Color get road => Color(zone.road);
  Color get accent => Color(zone.accent);
  double get _w => size.width;
  double get _h => size.height;
  bool get _night =>
      zone == CrowdTheater.city ||
      zone == CrowdTheater.space ||
      zone == CrowdTheater.canyon;
  void _poly(Canvas c, List<Offset> pts, Color color) {
    final p = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final pt in pts.skip(1)) {
      p.lineTo(pt.dx, pt.dy);
    }
    c.drawPath(p..close(), Paint()..color = color);
  }

  void _rect(Canvas c, double x, double y, double w, double h, Color color) =>
      c.drawRect(Rect.fromLTWH(x, y, w, h), Paint()..color = color);
  void _line(Canvas c, Offset a, Offset b, Color color, double width) =>
      c.drawLine(
        a,
        b,
        Paint()
          ..color = color
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round,
      );
  void _circle(Canvas c, Offset p, double r, Color color) =>
      c.drawCircle(p, r, Paint()..color = color);
  void _oval(Canvas c, Offset p, double w, double h, Color color) => c.drawOval(
    Rect.fromCenter(center: p, width: w, height: h),
    Paint()..color = color,
  );
  void background(Canvas c) {
    final sky = Color(zone.sky), horizon = Color(zone.horizon);
    final cycle = (math.max(1, level) - 1) ~/ CrowdTheater.values.length;
    final tint = cycle % 3 == 1
        ? const Color(0xffdb886d)
        : cycle % 3 == 2
        ? const Color(0xff6c83bc)
        : horizon;
    final rect = Offset.zero & size;
    c.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(sky, tint, .12)!,
            Color.lerp(horizon, tint, .16)!,
            ground,
            Color.lerp(ground, Colors.black, .30)!,
          ],
          stops: const [0, .22, .34, 1],
        ).createShader(rect),
    );
    final sun = Offset(_w * .78, _h * .115);
    if (_night) {
      for (var i = 0; i < 40; i++) {
        _circle(
          c,
          Offset(
            _w * ((i * .371 + .04) % 1),
            _h * (.012 + (i * .193 % 1) * .18),
          ),
          i % 7 == 0 ? 1.5 : .65,
          Colors.white70,
        );
      }
    }
    final glow = Rect.fromCircle(center: sun, radius: _w * .32);
    c.drawCircle(
      sun,
      _w * .32,
      Paint()
        ..shader = RadialGradient(
          colors: [
            accent.withValues(alpha: .30),
            accent.withValues(alpha: .07),
            Colors.transparent,
          ],
        ).createShader(glow),
    );
    _circle(c, sun, _w * .09, accent.withValues(alpha: .13));
    _circle(
      c,
      sun,
      _w * .065,
      _night ? const Color(0xffd3e5ff) : const Color(0xffffe0af),
    );
    for (var i = 0; i < 7; i++) {
      final x = _w * ((i * .219 + .11) % 1), y = _h * (.055 + (i * .071) % .13);
      final cloud = Rect.fromCenter(
        center: Offset(x, y),
        width: _w * (.25 + (i % 3) * .09),
        height: _h * .048,
      );
      c.drawOval(
        cloud,
        Paint()
          ..shader = RadialGradient(
            colors: [
              horizon.withValues(alpha: _night ? .08 : .18),
              Colors.transparent,
            ],
          ).createShader(cloud),
      );
    }
    for (var layer = 0; layer < 3; layer++) {
      final baseline = _h * (.18 + layer * .031);
      final tone = Color.lerp(sky, ground, .30 + layer * .28)!;
      for (var i = -1; i < 10; i++) {
        final x = _w * (i * .125 + layer * .055);
        final height = _h * (.025 + ((i * 7 + layer * 3).abs() % 5) * .012);
        if (zone == CrowdTheater.city ||
            zone == CrowdTheater.harbor ||
            zone == CrowdTheater.ruins ||
            zone == CrowdTheater.castle) {
          _rect(c, x, baseline - height, _w * .095, height, tone);
          if (zone == CrowdTheater.castle) {
            for (var j = 0; j < 3; j++) {
              _rect(
                c,
                x + j * _w * .035,
                baseline - height - _h * .008,
                _w * .024,
                _h * .009,
                tone,
              );
            }
          }
          if (zone == CrowdTheater.city) {
            for (var j = 0; j < 3; j++) {
              _rect(
                c,
                x + _w * .018,
                baseline - height + height * (.2 + j * .25),
                _w * .017,
                1.5,
                accent.withValues(alpha: .65),
              );
            }
          }
        } else if (zone == CrowdTheater.coast) {
          _oval(c, Offset(x, baseline), _w * .18, height * .55, tone);
        } else {
          final peak = Offset(x + _w * .055, baseline - height * 1.5);
          _poly(c, [
            Offset(x - _w * .065, baseline),
            peak,
            Offset(x + _w * .15, baseline),
          ], tone);
          if (zone == CrowdTheater.snow) {
            _poly(c, [
              peak,
              peak + Offset(-_w * .027, height * .45),
              peak + Offset(_w * .027, height * .45),
            ], const Color(0xfff2faff));
          }
        }
      }
    }
    final fog = Rect.fromLTWH(0, _h * .13, _w, _h * .20);
    c.drawRect(
      fog,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            horizon.withValues(alpha: .20),
            Colors.transparent,
          ],
        ).createShader(fog),
    );
    for (var i = 0; i < 48; i++) {
      final y = _h * (.31 + ((i * .119 + distance * .008) % 1) * .69);
      final xx = _w * ((i * .371 + .09) % 1);
      final length = 5 + y / _h * 20;
      _line(
        c,
        Offset(xx, y),
        Offset(xx + length, y),
        accent.withValues(
          alpha: (zone == CrowdTheater.coast || zone == CrowdTheater.harbor)
              ? .38
              : .15,
        ),
        1.2,
      );
    }
  }

  void roadTile(Canvas c, double near, double far, int tile) {
    final dark = Color.lerp(road, Colors.black, .07)!;
    final light = Color.lerp(road, accent, .06)!;
    _poly(c, [
      project(-1, far),
      project(1, far),
      project(1, near),
      project(-1, near),
    ], tile.isEven ? light : dark);
    final k = 1 / (1 + math.max(-3.0, near) * .10);
    final lineColor = accent.withValues(alpha: .52);
    for (var i = 0; i < 8; i++) {
      final x = ((tile * 47 + i * 17) % 97) / 49 - .98;
      final z = near + (far - near) * ((i * .618 + .2) % 1);
      final p = project(x, z);
      final shade = i.isEven
          ? Colors.black.withValues(alpha: .13)
          : accent.withValues(alpha: .16);
      _line(c, p, p + Offset((2 + i % 4) * k, 1.4 * k), shade, math.max(.5, k));
    }
    if (zone == CrowdTheater.castle ||
        zone == CrowdTheater.jungle ||
        zone == CrowdTheater.canyon) {
      for (var i = 0; i < 5; i++) {
        final x = -1.0 + i * .4 + (tile.isEven ? 0 : .13);
        _line(
          c,
          project(x, near),
          project(x, far),
          Colors.black.withValues(alpha: .17),
          1.4 * k,
        );
      }
      _line(
        c,
        project(-1, near),
        project(1, near),
        Colors.black.withValues(alpha: .22),
        1.5 * k,
      );
    } else if (zone == CrowdTheater.coast ||
        zone == CrowdTheater.harbor ||
        zone == CrowdTheater.space) {
      _line(
        c,
        project(-1, near),
        project(1, near),
        Colors.black.withValues(alpha: .28),
        2 * k,
      );
      if (zone == CrowdTheater.space) {
        _line(
          c,
          project(-.86, near),
          project(-.86, far),
          accent.withValues(alpha: .8),
          2 * k,
        );
      }
    } else if (zone == CrowdTheater.desert ||
        zone == CrowdTheater.snow ||
        zone == CrowdTheater.autumn ||
        zone == CrowdTheater.volcano) {
      for (var i = 0; i < 3; i++) {
        final x = ((tile * 17 + i * 7) % 19) / 10 - .9;
        final p = project(x, (near + far) / 2);
        _line(c, p, p + Offset(5 * k, 1.5 * k), lineColor, 1.2 * k);
      }
    }
    final z = (near + far) / 2;
    _poly(c, [
      project(-.012, far),
      project(.012, far),
      project(.012, z),
      project(-.012, z),
    ], lineColor);
    for (final side in [-1.0, 1.0]) {
      _line(c, project(side, near), project(side, far), lineColor, 2.3 * k);
      if (zone == CrowdTheater.harbor ||
          zone == CrowdTheater.coast ||
          zone == CrowdTheater.space ||
          zone == CrowdTheater.city) {
        final a = project(side, near), b = project(side, far);
        final k2 = 1 / (1 + math.max(-3.0, far) * .10);
        _line(c, a, a - Offset(0, 15 * k), lineColor, 2 * k);
        _line(
          c,
          a - Offset(0, 15 * k),
          b - Offset(0, 15 * k2),
          lineColor,
          2 * k,
        );
      }
    }
  }

  void roadside(Canvas c) {
    final start = (distance / 7).floor();
    for (var i = 8; i >= 0; i--) {
      final n = start + i;
      final z = n * 7.0 - distance;
      if (z < 0 || z > 56) continue;
      final k = 1 / (1 + z * .10) * (_w / 365).clamp(.65, 1.5).toDouble();
      for (final side in [-1.0, 1.0]) {
        final salt = n * 19 + (side < 0 ? 3 : 11);
        final p = project(side * (1.27 + (salt % 3) * .22), z);
        if (p.dx < -80 * k || p.dx > _w + 80 * k) continue;
        c.save();
        c.translate(p.dx, p.dy);
        c.scale(k);
        final shadow = Rect.fromCenter(
          center: const Offset(4, 1),
          width: 84,
          height: 24,
        );
        c.drawOval(
          shadow,
          Paint()
            ..shader = RadialGradient(
              colors: const [
                Color(0x77111a20),
                Color(0x33111a20),
                Colors.transparent,
              ],
            ).createShader(shadow),
        );
        _prop(c, salt);
        c.restore();
      }
    }
  }

  void _prop(Canvas c, int salt) {
    final dark = Color.lerp(ground, Colors.black, .38)!;
    switch (zone) {
      case CrowdTheater.harbor:
        final color = salt.isEven
            ? const Color(0xffc26449)
            : const Color(0xff3a7988);
        _rect(c, -32, -33, 64, 33, color);
        _poly(c, [
          const Offset(-32, -33),
          const Offset(-19, -43),
          const Offset(45, -43),
          const Offset(32, -33),
        ], Color.lerp(color, Colors.white, .25)!);
        for (var i = 0; i < 7; i++) {
          _line(
            c,
            Offset(-27 + i * 8.0, -29),
            Offset(-27 + i * 8.0, -3),
            dark,
            1.8,
          );
        }
        break;
      case CrowdTheater.desert:
        _poly(c, [
          const Offset(-30, 0),
          const Offset(-24, -30),
          const Offset(-7, -42),
          const Offset(20, -36),
          const Offset(34, 0),
        ], const Color(0xffb86d48));
        _poly(c, [
          const Offset(-24, -30),
          const Offset(-7, -42),
          const Offset(20, -36),
          const Offset(0, -27),
        ], accent);
        _line(
          c,
          const Offset(18, 0),
          const Offset(18, -32),
          const Color(0xff4c7855),
          6,
        );
        _line(
          c,
          const Offset(18, -14),
          const Offset(29, -24),
          const Color(0xff4c7855),
          5,
        );
        break;
      case CrowdTheater.snow:
        _rect(c, -3, -35, 6, 35, dark);
        for (var i = 0; i < 3; i++) {
          final y = -17.0 - i * 19;
          _poly(c, [
            Offset(-25 + i * 4.0, y),
            Offset(0, y - 35),
            Offset(25 - i * 4.0, y),
          ], const Color(0xff3e6a79));
          _poly(c, [
            Offset(0, y - 35),
            Offset(-12 + i * 2.0, y - 16),
            Offset(12 - i * 2.0, y - 16),
          ], const Color(0xffe7f7ff));
        }
        break;
      case CrowdTheater.city:
        _rect(c, -24, -76, 48, 76, const Color(0xff26304a));
        _rect(c, -24, -76, 48, 3, accent);
        for (var i = 0; i < 5; i++) {
          for (var j = 0; j < 2; j++) {
            _rect(
              c,
              -17 + j * 23.0,
              -65 + i * 12.0,
              10,
              4,
              (i + j + salt) % 3 == 0
                  ? const Color(0xff6fe9ff)
                  : accent.withValues(alpha: .7),
            );
          }
        }
        break;
      case CrowdTheater.jungle:
        _rect(c, -5, -63, 10, 63, const Color(0xff685341));
        for (var i = 0; i < 5; i++) {
          _oval(
            c,
            Offset(-24 + i * 12.0, -65.0 + (i % 2) * 8),
            39,
            23,
            Color.lerp(
              const Color(0xff2b6338),
              const Color(0xff70a450),
              i * .18,
            )!,
          );
        }
        _rect(c, 12, -21, 22, 21, const Color(0xffa59d78));
        _rect(c, 9, -26, 28, 6, accent);
        break;
      case CrowdTheater.volcano:
        _poly(c, [
          const Offset(-35, 0),
          const Offset(-19, -41),
          const Offset(3, -49),
          const Offset(27, -34),
          const Offset(37, 0),
        ], const Color(0xff35282c));
        _line(
          c,
          const Offset(-3, -44),
          const Offset(7, -20),
          const Color(0xffff802f),
          3,
        );
        _line(
          c,
          const Offset(7, -20),
          const Offset(-4, -5),
          const Color(0xffffb047),
          2,
        );
        _oval(c, const Offset(15, 1), 34, 7, const Color(0xfff16d26));
        break;
      case CrowdTheater.castle:
        _rect(c, -23, -63, 46, 63, const Color(0xff99918a));
        for (var i = 0; i < 4; i++) {
          _rect(c, -27 + i * 14.0, -72, 11, 13, accent);
        }
        _rect(c, -5, -49, 10, 16, dark);
        for (var i = 0; i < 4; i++) {
          _line(
            c,
            Offset(-22, -12 - i * 11.0),
            Offset(22, -12 - i * 11.0),
            dark.withValues(alpha: .45),
            1,
          );
        }
        break;
      case CrowdTheater.coast:
        _line(
          c,
          const Offset(-8, 0),
          const Offset(5, -65),
          const Color(0xff947253),
          8,
        );
        for (var i = 0; i < 6; i++) {
          final a = i * math.pi / 3;
          final end = Offset(5 + math.cos(a) * 34, -64 + math.sin(a) * 20);
          _line(c, const Offset(5, -65), end, const Color(0xff31885a), 7);
        }
        _circle(c, const Offset(5, -60), 5, const Color(0xffa87c50));
        break;
      case CrowdTheater.ruins:
        _poly(c, [
          const Offset(-29, 0),
          const Offset(-29, -66),
          const Offset(-4, -66),
          const Offset(6, -49),
          const Offset(27, -54),
          const Offset(27, 0),
        ], const Color(0xff85847c));
        for (var i = 0; i < 3; i++) {
          _rect(c, -20, -49 + i * 15.0, 11, 9, dark);
          _rect(c, 9, -40 + i * 12.0, 10, 7, dark);
        }
        _poly(c, [
          const Offset(-37, 0),
          const Offset(-22, -14),
          const Offset(-4, 0),
        ], dark);
        break;
      case CrowdTheater.space:
        _oval(c, const Offset(0, -11), 66, 31, const Color(0xff92a9bd));
        _oval(c, const Offset(0, -21), 50, 31, const Color(0xff7db4cd));
        _line(
          c,
          const Offset(-28, -11),
          const Offset(28, -11),
          const Color(0xff4a5a74),
          3,
        );
        _line(c, const Offset(13, -30), const Offset(13, -51), accent, 2);
        _circle(c, const Offset(13, -51), 3, accent);
        break;
      case CrowdTheater.canyon:
        for (var i = 0; i < 3; i++) {
          final x = -24.0 + i * 23;
          final h = 35.0 + (salt + i * 13) % 24;
          _poly(c, [
            Offset(x - 10, 0),
            Offset(x - 9, -h * .6),
            Offset(x, -h),
            Offset(x + 10, -h * .6),
            Offset(x + 10, 0),
          ], Color.lerp(const Color(0xff735ab6), accent, i * .25)!);
          _poly(c, [
            Offset(x, -h),
            Offset(x + 10, -h * .6),
            Offset(x + 10, 0),
            Offset(x, 0),
          ], const Color(0xff54418d));
        }
        break;
      case CrowdTheater.autumn:
        _rect(c, -4, -53, 8, 53, const Color(0xff664e41));
        for (var i = 0; i < 4; i++) {
          _circle(
            c,
            Offset(-17 + i * 11.0, -43.0 - (i % 2) * 17),
            19,
            Color.lerp(
              const Color(0xffbc5840),
              const Color(0xffffbd55),
              i * .26,
            )!,
          );
        }
        break;
    }
  }

  void atmosphere(Canvas c) {
    final color = switch (zone) {
      CrowdTheater.snow => Colors.white,
      CrowdTheater.volcano => const Color(0xffffad43),
      CrowdTheater.autumn => const Color(0xffffad56),
      CrowdTheater.canyon => accent,
      CrowdTheater.desert => const Color(0xffe3bf8d),
      _ => Colors.transparent,
    };
    final dust = color == Colors.transparent ? accent : color;
    for (var i = 0; i < 24; i++) {
      final x =
          _w *
          ((i * .371 + time * (zone == CrowdTheater.desert ? .045 : .018)) % 1);
      final y =
          _h *
          ((i * .193 + time * (zone == CrowdTheater.volcano ? -.028 : .035)) %
              1);
      final p = Offset(x, y);
      if (zone == CrowdTheater.autumn) {
        _oval(c, p, 4.0 + i % 3, 2, dust.withValues(alpha: .45));
      } else {
        _circle(
          c,
          p,
          .8 + i % 3 * .65,
          dust.withValues(alpha: color == Colors.transparent ? .13 : .35),
        );
      }
    }
  }
}
