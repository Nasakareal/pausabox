import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/material.dart';
import 'resin_model.dart';
import 'resin_finish_model.dart';

class ResinPalette {
  const ResinPalette(this.title, this.colors, this.names, this.codes);
  final String title;
  final List<Color> colors;
  final List<String> names, codes;
}

const resinPalettes = [
  ResinPalette(
    'Mar de nácar',
    [
      Color(0xff168a94),
      Color(0xffe49e9d),
      Color(0xffdcb579),
      Color(0xff655d94),
    ],
    ['Laguna', 'Coral', 'Ámbar', 'Lavanda'],
    ['L', 'C', 'A', 'V'],
  ),
  ResinPalette(
    'Ágata imperial',
    [
      Color(0xff305d53),
      Color(0xffc7a373),
      Color(0xffddd4bb),
      Color(0xff793d43),
    ],
    ['Jade', 'Oro', 'Perla', 'Rubí'],
    ['J', 'O', 'P', 'R'],
  ),
  ResinPalette(
    'Océano nocturno',
    [
      Color(0xff135b77),
      Color(0xff8fbab9),
      Color(0xfff4c879),
      Color(0xff313d66),
    ],
    ['Abisal', 'Espuma', 'Arena', 'Índigo'],
    ['A', 'E', 'R', 'I'],
  ),
  ResinPalette(
    'Jardín mineral',
    [
      Color(0xff7c829c),
      Color(0xffcb90a3),
      Color(0xffd3b78a),
      Color(0xff557d62),
    ],
    ['Pizarra', 'Ópalo', 'Miel', 'Bosque'],
    ['P', 'O', 'M', 'B'],
  ),
  ResinPalette(
    'Obsidiana dorada',
    [
      Color(0xff434653),
      Color(0xffc29865),
      Color(0xffe2d4ba),
      Color(0xff86574c),
    ],
    ['Humo', 'Bronce', 'Marfil', 'Cobre'],
    ['H', 'B', 'M', 'C'],
  ),
  ResinPalette(
    'Aurora boreal',
    [
      Color(0xff267e76),
      Color(0xff8667ad),
      Color(0xffd3c7e4),
      Color(0xffdc8f70),
    ],
    ['Esmeralda', 'Amatista', 'Cristal', 'Salmón'],
    ['E', 'A', 'C', 'S'],
  ),
];
ResinPalette resinPalette(int level) =>
    resinPalettes[((level - 1) ~/ 4) % resinPalettes.length];
Color resinMix(List<int> pigments, int level) {
  if (pigments.isEmpty) {
    return const Color(0xff3b4147);
  }
  final colors = resinPalette(level).colors;
  var result = colors[pigments.first];
  for (var i = 1; i < pigments.length; i++) {
    result = Color.lerp(result, colors[pigments[i]], 1 / (i + 1))!;
  }
  return result;
}

class ResinTextures {
  static final List<ui.Image?> _images = List.filled(3, null);
  static Future<void>? _loading;
  static Future<void> load() => _loading ??= Future.wait([
    for (var i = 0; i < 3; i++) _load(i),
  ]).then<void>((_) {});
  static Future<void> _load(int i) async {
    try {
      final bytes = await rootBundle.load(
        'assets/illustrations/resin_texture_$i.png',
      );
      final codec = await ui.instantiateImageCodec(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );
      _images[i] = (await codec.getNextFrame()).image;
      codec.dispose();
    } catch (_) {}
  }

  static ui.Image? forLevel(int level) => _images[((level - 1) ~/ 4) % 3];
}

class ResinArt extends CustomPainter {
  ResinArt({
    required this.board,
    this.reference = false,
    this.selected = 0,
    this.pouring,
    this.progress = 0,
    this.polished = false,
    this.highlight,
    this.toolStage = 0,
    this.treated = const <int>{},
    this.toolPosition,
    this.guide = false,
    this.finishWork,
  });
  final ResinBoard board;
  final bool reference, polished, guide;
  final ResinFinishWork? finishWork;
  final int selected, toolStage;
  final int? highlight;
  final ResinMove? pouring;
  final double progress;
  final Set<int> treated;
  final Offset? toolPosition;
  static const width = 340.0, height = 340.0;
  static const moldRect = Rect.fromLTRB(37, 64, 303, 314);
  static const center = Offset(170, 189);
  static final Map<ResinMold, List<double>> _radii = {};
  static final Map<String, ui.Picture> _surfaceCache = {};
  static const _turn = math.pi * 2;

  static Path silhouette(ResinMold mold) {
    final p = Path();
    switch (mold) {
      case ResinMold.circle:
        p.addOval(moldRect.deflate(5));
        break;
      case ResinMold.heart:
        p.moveTo(170, 310);
        p.cubicTo(128, 278, 39, 213, 39, 143);
        p.cubicTo(39, 63, 127, 58, 170, 121);
        p.cubicTo(213, 58, 301, 63, 301, 143);
        p.cubicTo(301, 213, 212, 278, 170, 310);
        p.close();
        break;
      case ResinMold.hexagon:
        p.moveTo(109, 69);
        p.lineTo(231, 69);
        p.lineTo(299, 189);
        p.lineTo(231, 309);
        p.lineTo(109, 309);
        p.lineTo(41, 189);
        p.close();
        break;
      case ResinMold.shell:
        p.moveTo(170, 307);
        p.cubicTo(122, 307, 38, 227, 40, 155);
        p.cubicTo(40, 108, 78, 73, 104, 101);
        p.cubicTo(115, 67, 147, 61, 170, 87);
        p.cubicTo(193, 61, 225, 67, 236, 101);
        p.cubicTo(262, 73, 300, 108, 300, 155);
        p.cubicTo(302, 227, 218, 307, 170, 307);
        p.close();
        break;
    }
    return p;
  }

  static double _start(int chamber, int count) =>
      -math.pi / 2 - math.pi / count + _turn * chamber / count;
  static double _radius(ResinMold mold, double angle) {
    final radii = _radii.putIfAbsent(mold, () {
      final path = silhouette(mold);
      return List.generate(720, (i) {
        final a = i * _turn / 720;
        final direction = Offset(math.cos(a), math.sin(a));
        var lo = 0.0, hi = 200.0;
        for (var j = 0; j < 14; j++) {
          final mid = (lo + hi) / 2;
          if (path.contains(center + direction * mid)) {
            lo = mid;
          } else {
            hi = mid;
          }
        }
        return lo;
      });
    });
    final f = ((angle % _turn + _turn) % _turn) * 720 / _turn;
    final i = f.floor() % 720;
    return radii[i] + (radii[(i + 1) % 720] - radii[i]) * (f - f.floor());
  }

  static Offset _point(ResinMold mold, double a, double fraction) =>
      center + Offset(math.cos(a), math.sin(a)) * (_radius(mold, a) * fraction);
  static Offset chamberPoint(
    ResinDesign design,
    int chamber, [
    double fraction = .67,
  ]) => _point(
    design.mold,
    _start(chamber, design.chambers) + math.pi / design.chambers,
    fraction,
  );
  static int? hit(Offset local, Size size, ResinDesign design) {
    if (size.width <= 0 || size.height <= 0) {
      return null;
    }
    final p = Offset(
      local.dx * width / size.width,
      local.dy * height / size.height,
    );
    if (!silhouette(design.mold).contains(p)) {
      return null;
    }
    final delta = p - center;
    final actual = math.atan2(delta.dy, delta.dx);
    final fraction = (delta.distance / _radius(design.mold, actual))
        .clamp(0.0, 1.0)
        .toDouble();
    var angle = actual;
    for (var i = 0; i < 16; i++) {
      angle =
          actual -
          math.sin(fraction * 8.4 + design.level * .71 + angle * 2) *
              .24 *
              math.sin(math.pi * fraction);
    }
    final relative = (angle - _start(0, design.chambers) + _turn * 2) % _turn;
    return (relative / _turn * design.chambers)
        .floor()
        .clamp(0, design.chambers - 1)
        .toInt();
  }

  static Offset taskPoint(ResinDesign design, ResinFinishTask task) => _point(
    design.mold,
    _start(task.chamber, design.chambers) +
        _turn / design.chambers * task.angle,
    task.radius,
  );

  double _warpedAngle(double angle, double fraction) {
    final phase = board.design.level * .71;
    return angle +
        math.sin(fraction * 8.4 + phase + angle * 2) *
            .24 *
            math.sin(math.pi * fraction);
  }

  Offset _organicPoint(double angle, double fraction) {
    final phase = board.design.level * .71;
    final warped =
        fraction +
        math.sin(math.pi * fraction) *
            (.105 * math.sin(angle * 5 + phase) +
                .046 * math.sin(angle * 11 - phase));
    final r = warped.clamp(0.0, 1.0).toDouble();
    return _point(board.design.mold, _warpedAngle(angle, r), r);
  }

  Path _cell(int c, double inner, double outer, {double gap = 0}) {
    final design = board.design;
    final start = _start(c, design.chambers) + gap;
    final end = _start(c + 1, design.chambers) - gap;
    final p = Path();
    final points = <Offset>[
      for (var i = 0; i <= 44; i++)
        _organicPoint(start + (end - start) * i / 44, outer),
      for (var i = 1; i <= 18; i++)
        _organicPoint(end, outer + (inner - outer) * i / 18),
      for (var i = 43; i >= 0; i--)
        _organicPoint(start + (end - start) * i / 44, inner),
      for (var i = 1; i < 18; i++)
        _organicPoint(start, inner + (outer - inner) * i / 18),
    ];
    p.moveTo(points.first.dx, points.first.dy);
    for (final pt in points.skip(1)) {
      p.lineTo(pt.dx, pt.dy);
    }
    return p..close();
  }

  Paint _paint(Color c) => Paint()..color = c;
  Paint _stroke(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round;
  void _text(
    Canvas canvas,
    String text,
    Offset position,
    Color color,
    double font,
  ) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: font,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, position - Offset(tp.width / 2, tp.height / 2));
  }

  void _liquid(
    Canvas canvas,
    Path region,
    List<int> pigments,
    int seed,
    bool finished,
  ) {
    final bounds = region.getBounds();
    if (bounds.width < .2 || bounds.height < .2) {
      return;
    }
    final ordered = [...pigments]..sort();
    final mixed = resinMix(ordered, board.design.level);
    final light = Color.lerp(mixed, const Color(0xfffff6df), .52)!;
    final deep = Color.lerp(mixed, const Color(0xff141b34), .48)!;
    canvas.drawPath(
      region,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.65, -.8),
          radius: 1.4,
          colors: [light, mixed, deep, mixed],
          stops: const [0, .32, .78, 1],
        ).createShader(bounds),
    );
    canvas.save();
    canvas.clipPath(region);
    final rng = math.Random(seed);
    final finish = (board.design.level - 1) ~/ 4 % 3;
    final world = silhouette(board.design.mold).getBounds();
    for (var k = 0; k < 12; k++) {
      final y = world.top - 85 + k * 37.0;
      final wave = 28 + rng.nextDouble() * 54;
      final ribbon = Path()
        ..moveTo(world.left - 40, y + 15)
        ..cubicTo(
          world.left + 65,
          y - wave,
          world.right - 120,
          y + wave,
          world.right + 30,
          y - 18,
        );
      final base = ordered.length > 1 && k % 3 == 0
          ? resinPalette(board.design.level).colors[ordered[k % ordered.length]]
          : (k.isEven ? light : deep);
      final brush = _stroke(
        base.withValues(alpha: k.isEven ? .30 : .20),
        5 + rng.nextDouble() * 14,
      );
      canvas.drawPath(ribbon, brush);
      if (finish != 1 && k % 3 == 0) {
        canvas.drawPath(
          ribbon,
          _stroke(const Color(0xff8e5b27).withValues(alpha: .24), 2.2),
        );
        canvas.drawPath(
          ribbon.shift(const Offset(0, -.8)),
          _stroke(const Color(0xffffe7a6).withValues(alpha: .57), .85),
        );
      }
    }
    for (var k = 0; k < (finish == 2 ? 90 : 45); k++) {
      final pt = Offset(
        bounds.left + rng.nextDouble() * bounds.width,
        bounds.top + rng.nextDouble() * bounds.height,
      );
      final r = .25 + rng.nextDouble() * 1.15;
      canvas.drawCircle(
        pt,
        r,
        _paint(
          (k % 3 == 0 ? const Color(0xffffdf99) : Colors.white).withValues(
            alpha: .12 + rng.nextDouble() * .45,
          ),
        ),
      );
    }
    if (!board.full && !reference) {
      final texture = ResinTextures.forLevel(board.design.level);
      if (texture != null) {
        canvas.drawImageRect(
          texture,
          Rect.fromLTWH(
            0,
            0,
            texture.width.toDouble(),
            texture.height.toDouble(),
          ),
          world,
          Paint()
            ..filterQuality = FilterQuality.low
            ..blendMode = BlendMode.softLight
            ..color = Colors.white.withValues(alpha: .65),
        );
      }
    }
    canvas.restore();
  }

  void _surface(Canvas canvas, Path shape, Rect bounds, bool finished) {
    canvas.save();
    canvas.clipPath(shape);
    final texture = ResinTextures.forLevel(board.design.level);
    if (texture != null) {
      canvas.drawImageRect(
        texture,
        Rect.fromLTWH(
          0,
          0,
          texture.width.toDouble(),
          texture.height.toDouble(),
        ),
        bounds,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..blendMode = BlendMode.softLight
          ..color = Colors.white.withValues(alpha: .82),
      );
    }
    final random = math.Random(board.design.level * 1249);
    for (var i = 0; i < 8; i++) {
      final y = bounds.top - 50 + i * 44.0;
      final p = Path()
        ..moveTo(bounds.left - 25, y + 38)
        ..cubicTo(
          bounds.left + 72,
          y - 68,
          bounds.right - 62,
          y + 112,
          bounds.right + 30,
          y - 8,
        );
      canvas.drawPath(
        p,
        _stroke(Colors.white.withValues(alpha: .11), 11)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
      canvas.drawPath(
        p,
        _stroke(
          const Color(0xffffe5ab).withValues(alpha: finished ? .32 : .19),
          .65,
        ),
      );
    }
    for (var i = 0; i < 380; i++) {
      final pt = Offset(
        bounds.left + random.nextDouble() * bounds.width,
        bounds.top + random.nextDouble() * bounds.height,
      );
      final r = .2 + random.nextDouble() * .8;
      canvas.drawCircle(
        pt,
        r,
        _paint(Colors.white.withValues(alpha: .06 + random.nextDouble() * .19)),
      );
    }
    final shade = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-.42, -.6),
        radius: 1.18,
        colors: [
          Colors.white.withValues(alpha: .15),
          Colors.transparent,
          Colors.black.withValues(alpha: .27),
        ],
        stops: const [0, .56, 1],
      ).createShader(bounds);
    canvas.drawPath(shape, shade);
    final reflection = Path()
      ..moveTo(bounds.left - 20, bounds.top + 30)
      ..cubicTo(
        bounds.left + 70,
        bounds.top - 45,
        bounds.right - 45,
        bounds.top + 72,
        bounds.right + 20,
        bounds.top + 45,
      )
      ..lineTo(bounds.right + 20, bounds.top + 60)
      ..cubicTo(
        bounds.right - 45,
        bounds.top + 92,
        bounds.left + 70,
        bounds.top - 27,
        bounds.left - 20,
        bounds.top + 48,
      )
      ..close();
    canvas.drawPath(
      reflection,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: .05),
            Colors.white.withValues(alpha: finished ? .61 : .34),
            Colors.white.withValues(alpha: .02),
          ],
        ).createShader(bounds)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    canvas.restore();
  }

  void _finishTargets(Canvas canvas, ResinFinishWork work) {
    for (final task in work.tasks) {
      final pt = taskPoint(board.design, task);
      final done = work.completed.contains(task.index);
      if (work.stage == 1) {
        if (done) {
          continue;
        }
        final r = 3.8 + (task.index % 3) * 1.3;
        canvas.drawCircle(
          pt,
          r + 2,
          _paint(Colors.black.withValues(alpha: .22))
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
        );
        canvas.drawCircle(
          pt,
          r,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-.55, -.65),
              colors: [
                Colors.white.withValues(alpha: .88),
                Colors.transparent,
                Colors.black.withValues(alpha: .45),
              ],
              stops: const [0, .35, 1],
            ).createShader(Rect.fromCircle(center: pt, radius: r)),
        );
        canvas.drawCircle(
          pt,
          r,
          _stroke(Colors.white.withValues(alpha: .72), .8),
        );
        canvas.drawCircle(
          pt - Offset(r * .35, r * .35),
          1.2,
          _paint(Colors.white),
        );
      } else if (work.stage == 2) {
        final target = task.index == work.next;
        if (!done) {
          final sectorWidth = _turn / board.design.chambers;
          final a =
              _start(task.chamber, board.design.chambers) +
              sectorWidth * task.angle;
          final arc = Path();
          for (var j = 0; j <= 15; j++) {
            final point = _point(
              board.design.mold,
              a + sectorWidth * (j / 15 - .5) * .30,
              .99,
            );
            if (j == 0) {
              arc.moveTo(point.dx, point.dy);
            } else {
              arc.lineTo(point.dx, point.dy);
            }
          }
          canvas.drawPath(arc, _stroke(const Color(0xff3c4449), 9));
          canvas.drawPath(arc, _stroke(const Color(0xffadb5bc), 6));
          canvas.drawPath(
            arc.shift(const Offset(0, -1.3)),
            _stroke(Colors.white54, 1.2),
          );
        }
        canvas.drawCircle(
          pt,
          target ? 7.0 : 3.3,
          _paint(
            done
                ? const Color(0xff81e4ba)
                : target
                ? const Color(0xffffdd90)
                : Colors.white38,
          ),
        );
        if (target) {
          canvas.drawCircle(pt, 12, _stroke(const Color(0xffffdd90), 1.4));
        }
      } else if (!done) {
        canvas.drawCircle(
          pt,
          17,
          _paint(const Color(0xffd7dcdf).withValues(alpha: .35))
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
        );
        for (var i = 0; i < 5; i++) {
          canvas.drawLine(
            pt + Offset(-10.0 + i * 3, -6),
            pt + Offset(-3.0 + i * 3, 5),
            _stroke(Colors.white.withValues(alpha: .48), .65),
          );
        }
      }
    }
  }

  void _paintBase(
    Canvas canvas,
    bool compact,
    bool finished,
    bool fullSurface,
  ) {
    final design = board.design;
    final shape = silhouette(design.mold);
    final bounds = shape.getBounds();
    if (!compact) {
      final mat = RRect.fromRectAndRadius(
        const Rect.fromLTRB(6, 35, 334, 334),
        const Radius.circular(26),
      );
      canvas.drawRRect(mat, _paint(const Color(0xff222630)));
      canvas.drawRRect(
        mat,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xff5b4b42), Color(0xff2b2929), Color(0xff51443b)],
          ).createShader(mat.outerRect),
      );
      canvas.save();
      canvas.clipRRect(mat);
      final grain = math.Random(872);
      for (var i = 0; i < 150; i++) {
        final y = 37 + grain.nextDouble() * 299;
        final a = grain.nextDouble() * 9;
        final p = Path()
          ..moveTo(0, y)
          ..cubicTo(100, y + a, 220, y - a, 340, y + 3);
        canvas.drawPath(
          p,
          _stroke(
            (i.isEven ? Colors.black : const Color(0xffedc9a3)).withValues(
              alpha: .045 + grain.nextDouble() * .07,
            ),
            .5 + grain.nextDouble() * 1.3,
          ),
        );
      }
      for (var i = 0; i < 3; i++) {
        canvas.drawLine(
          Offset(8, 110.0 + i * 97),
          Offset(333, 110.0 + i * 97),
          _stroke(Colors.black.withValues(alpha: .25), 1),
        );
      }
      canvas.restore();
      canvas.drawRRect(
        mat.deflate(2),
        _stroke(const Color(0xff858b93).withValues(alpha: .38), 1),
      );
    }
    canvas.drawShadow(
      shape.shift(const Offset(0, 11)),
      Colors.black,
      17,
      false,
    );
    if (fullSurface && finished) {
      for (var i = 10; i > 0; i--) {
        canvas.drawPath(
          shape.shift(Offset(0, i.toDouble())),
          _paint(
            Color.lerp(
              const Color(0xff35291f),
              const Color(0xffac8661),
              (10 - i) / 10,
            )!,
          ),
        );
      }
    }
    if (!finished && toolStage != 2) {
      canvas.drawPath(shape, _stroke(const Color(0xff151820), 19));
      canvas.drawPath(
        shape.shift(const Offset(0, -1)),
        _stroke(const Color(0xffa8b1b4), 13),
      );
      canvas.drawPath(shape, _stroke(const Color(0xff676d77), 8));
    }
    canvas.drawPath(
      shape,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.45, -.7),
          colors: [Color(0xff707784), Color(0xff343944), Color(0xff242936)],
        ).createShader(bounds),
    );
    canvas.save();
    canvas.clipPath(shape);
    if (fullSurface) {
      canvas.saveLayer(
        bounds.inflate(4),
        Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: 3.0, sigmaY: 3.0),
      );
    }
    for (var c = 0; c < design.chambers; c++) {
      for (var l = 0; l < design.layers; l++) {
        final inner = l / design.layers;
        final outer = (l + 1) / design.layers;
        final region = _cell(c, inner, outer);
        final values = reference ? design.target[c][l] : board.layer(c, l);
        final active =
            pouring?.chamber == c &&
            board.contents(c).length ~/ design.doses == l;
        final flow = active
            ? ((progress - .19) / .69).clamp(0.0, 1.0).toDouble()
            : 0.0;
        final fill = ((values.length + flow) / design.doses)
            .clamp(0.0, 1.0)
            .toDouble();
        if (!finished && toolStage == 0) {
          canvas.drawPath(
            region,
            _paint(Colors.black.withValues(alpha: (l + c).isEven ? .19 : .09)),
          );
          if (guide || design.level <= 2) {
            canvas.drawPath(
              region,
              _stroke(Colors.white.withValues(alpha: .17), .7),
            );
          }
        }
        if (fill > 0) {
          final pigments = [
            ...values,
            if (active && flow > 0) pouring!.pigment,
          ];
          final liquid = _cell(c, inner, inner + (outer - inner) * fill);
          _liquid(
            canvas,
            liquid,
            pigments,
            design.level * 193 + c * 13 + l * 71,
            finished,
          );
          if (active && flow > 0 && flow < 1) {
            final edge = Path();
            for (var i = 0; i <= 40; i++) {
              final angle =
                  _start(c, design.chambers) + _turn / design.chambers * i / 40;
              final pt = _organicPoint(angle, inner + (outer - inner) * fill);
              if (i == 0) {
                edge.moveTo(pt.dx, pt.dy);
              } else {
                edge.lineTo(pt.dx, pt.dy);
              }
            }
            canvas.drawPath(
              edge,
              _stroke(Colors.white.withValues(alpha: .28), 2.0),
            );
            canvas.drawPath(
              edge,
              _stroke(Colors.white.withValues(alpha: .16), 4.5)
                ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
            );
          }
        }
      }
      if (!finished && c == highlight) {
        final sector = _cell(c, 0, 1, gap: .014);
        canvas.drawPath(
          sector,
          _paint(const Color(0xffffdf8a).withValues(alpha: .12)),
        );
        canvas.drawPath(sector, _stroke(const Color(0xffffdf8a), 2.5));
      }
      if (finishWork == null && toolStage == 2 && !treated.contains(c)) {
        final rim = _cell(c, .91, 1);
        canvas.drawPath(
          rim,
          _paint(const Color(0xff858a93).withValues(alpha: .94)),
        );
        canvas.drawPath(rim, _stroke(Colors.white54, 1.1));
      }
      if (finishWork == null && toolStage > 0) {
        final sector = _cell(c, 0, 1);
        if (!treated.contains(c)) {
          canvas.drawPath(
            sector,
            _paint(
              (toolStage == 1
                      ? const Color(0xffeee4da)
                      : const Color(0xff10151e))
                  .withValues(alpha: toolStage == 1 ? .29 : .25),
            ),
          );
          if (toolStage == 1) {
            final pt = chamberPoint(design, c, .68);
            for (var i = 0; i < 5; i++) {
              final bubble =
                  pt + Offset(math.sin(i * 2.4) * 22, math.cos(i * 2.4) * 22);
              canvas.drawCircle(
                bubble,
                3.0 + i % 3,
                _stroke(Colors.white.withValues(alpha: .7), 1),
              );
              canvas.drawCircle(
                bubble - const Offset(1, -1),
                1,
                _paint(Colors.white.withValues(alpha: .7)),
              );
            }
          }
        } else {
          canvas.drawPath(
            sector,
            _stroke(const Color(0xffb4f1d0).withValues(alpha: .65), 1.6),
          );
        }
      }
    }
    if (fullSurface) {
      canvas.restore();
      _surface(canvas, shape, bounds, finished);
    }
    canvas.restore();
    canvas.drawPath(
      shape,
      _stroke(
        finished ? const Color(0xffe7cfa7) : const Color(0xffbabfc5),
        finished ? 1.6 : 2.0,
      ),
    );
    canvas.drawPath(
      shape.shift(const Offset(0, -1.5)),
      _stroke(Colors.white.withValues(alpha: .48), .8),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / width, size.height / height);
    final design = board.design;
    final finished = reference || polished || toolStage >= 3;
    final fullSurface = reference || polished || board.full;
    final compact = reference || polished;
    if (compact) {
      canvas.translate(0, -18);
    }
    if (fullSurface && pouring == null && highlight == null) {
      final key =
          '${design.level}:$reference:$polished:$toolStage:$guide:${finishWork != null}:${treated.join(',')}:${ResinTextures.forLevel(design.level) != null}:${reference ? 'target' : board.moves.map((m) => '${m.chamber}-${m.pigment}').join(',')}';
      var picture = _surfaceCache.remove(key);
      if (picture == null) {
        final recorder = ui.PictureRecorder();
        _paintBase(Canvas(recorder), compact, finished, fullSurface);
        picture = recorder.endRecording();
      }
      _surfaceCache[key] = picture;
      if (_surfaceCache.length > 20) {
        _surfaceCache.remove(_surfaceCache.keys.first)?.dispose();
      }
      canvas.drawPicture(picture);
    } else {
      _paintBase(canvas, compact, finished, fullSurface);
    }
    if (finishWork != null) {
      canvas.save();
      canvas.clipPath(silhouette(design.mold));
      _finishTargets(canvas, finishWork!);
      canvas.restore();
    }
    if (!compact) {
      if (toolStage == 0) {
        for (var c = 0; c < design.chambers; c++) {
          final pt = chamberPoint(design, c, .78);
          final complete = toolStage > 0
              ? treated.contains(c)
              : board.chamberCorrect(c);
          canvas.drawCircle(
            pt,
            12,
            _paint(
              complete
                  ? const Color(0xff27624d)
                  : const Color(0xff181c28).withValues(alpha: .84),
            ),
          );
          canvas.drawCircle(
            pt,
            12,
            _stroke(
              complete
                  ? const Color(0xffb4f1d0)
                  : Colors.white.withValues(alpha: .55),
              1,
            ),
          );
          _text(canvas, complete ? '✓' : '${c + 1}', pt, Colors.white, 12);
        }
      }
      if (toolStage == 0 && pouring != null) {
        final move = pouring!;
        final color = resinPalette(design.level).colors[move.pigment];
        final end = chamberPoint(
          design,
          move.chamber,
          .45 +
              .45 *
                  (board.contents(move.chamber).length ~/ design.doses + 1) /
                  design.layers,
        );
        final cup = Offset(
          end.dx.clamp(33.0, 307.0).toDouble(),
          math.max(24.0, end.dy - 105),
        );
        final tilt = 1.22 * math.sin(progress * math.pi);
        if (progress > .18 && progress < .89) {
          final start =
              cup +
              Offset(
                24 * math.cos(tilt) + 23 * math.sin(tilt),
                24 * math.sin(tilt) - 23 * math.cos(tilt),
              );
          final stream = Path()
            ..moveTo(start.dx, start.dy)
            ..cubicTo(
              start.dx + 12,
              start.dy + 32,
              end.dx + 5,
              end.dy - 16,
              end.dx,
              end.dy,
            );
          canvas.drawPath(
            stream,
            _stroke(Color.lerp(color, Colors.black, .2)!, 8),
          );
          canvas.drawPath(stream, _stroke(color, 5.5));
          canvas.drawPath(
            stream.shift(const Offset(-1.6, 0)),
            _stroke(Colors.white.withValues(alpha: .7), 1.3),
          );
          for (var i = 0; i < 9; i++) {
            final t = (progress * 3 + i / 9) % 1;
            final pt =
                end +
                Offset(math.cos(i * 2.4) * t * 22, math.sin(i * 2.4) * t * 13);
            canvas.drawCircle(
              pt,
              2.4 * (1 - t),
              _paint(color.withValues(alpha: 1 - t)),
            );
          }
          canvas.drawOval(
            Rect.fromCenter(
              center: end,
              width: 12 + 22 * flowFor(progress),
              height: 6 + 10 * flowFor(progress),
            ),
            _stroke(Colors.white.withValues(alpha: .4), 1.2),
          );
        }
        canvas.save();
        canvas.translate(cup.dx, cup.dy);
        canvas.rotate(tilt);
        final cupShape = Path()
          ..moveTo(-23, -19)
          ..lineTo(19, -19)
          ..lineTo(24, -23)
          ..lineTo(21, -12)
          ..lineTo(15, 20)
          ..quadraticBezierTo(0, 25, -15, 20)
          ..close();
        canvas.drawShadow(cupShape, Colors.black, 5, false);
        canvas.drawPath(
          cupShape,
          _paint(const Color(0xffb9dce5).withValues(alpha: .55)),
        );
        canvas.save();
        canvas.clipPath(cupShape);
        canvas.save();
        canvas.rotate(-tilt);
        final liquidY = -5 + progress * 19;
        canvas.drawRect(
          Rect.fromLTRB(-42, liquidY, 42, 44),
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.lerp(color, Colors.white, .55)!,
                color,
                Color.lerp(color, Colors.black, .28)!,
              ],
            ).createShader(const Rect.fromLTRB(-42, -10, 42, 44)),
        );
        canvas.drawOval(
          Rect.fromCenter(center: Offset(0, liquidY), width: 69, height: 3.8),
          _paint(Color.lerp(color, Colors.white, .56)!),
        );
        canvas.restore();
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(-15, -16, -11, 16),
            const Radius.circular(2),
          ),
          _paint(Colors.white.withValues(alpha: .56)),
        );
        for (var i = 0; i < 4; i++) {
          canvas.drawLine(
            Offset(10, -9.0 + i * 7),
            Offset(17, -9.0 + i * 7),
            _stroke(Colors.white.withValues(alpha: .55), .8),
          );
        }
        canvas.restore();
        canvas.drawPath(cupShape, _stroke(const Color(0xffd7e9e8), 1.7));
        canvas.drawOval(
          const Rect.fromLTRB(-23, -22, 20, -15),
          _stroke(Colors.white.withValues(alpha: .8), 1.4),
        );
        canvas.restore();
      } else if (toolStage > 0 && toolPosition != null) {
        final pt = toolPosition!;
        final glow = toolStage == 1
            ? const Color(0xffffbd76)
            : const Color(0xffdbf9ff);
        canvas.drawCircle(
          pt,
          29,
          Paint()
            ..shader = RadialGradient(
              colors: [glow.withValues(alpha: .55), glow.withValues(alpha: 0)],
            ).createShader(Rect.fromCircle(center: pt, radius: 29)),
        );
        canvas.drawCircle(pt, 19, _stroke(glow.withValues(alpha: .85), 1.8));
        if (toolStage == 1) {
          final flame = Path()
            ..moveTo(pt.dx, pt.dy + 10)
            ..quadraticBezierTo(pt.dx - 14, pt.dy + 2, pt.dx - 2, pt.dy - 13)
            ..quadraticBezierTo(pt.dx + 1, pt.dy - 3, pt.dx + 8, pt.dy - 7)
            ..quadraticBezierTo(pt.dx + 16, pt.dy + 8, pt.dx, pt.dy + 10)
            ..close();
          canvas.drawPath(
            flame,
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: const [
                  Color(0xfffaf4cd),
                  Color(0xffffb54e),
                  Color(0xffed6433),
                ],
              ).createShader(flame.getBounds()),
          );
        } else if (toolStage == 2) {
          canvas.save();
          canvas.translate(pt.dx, pt.dy);
          canvas.rotate(-.65);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTRB(-3, -20, 3, 3),
              const Radius.circular(2),
            ),
            _paint(const Color(0xffba986f)),
          );
          canvas.drawPath(
            Path()
              ..moveTo(-6, 3)
              ..lineTo(6, 3)
              ..lineTo(10, 15)
              ..lineTo(-10, 15)
              ..close(),
            _paint(const Color(0xffe7edf2)),
          );
          canvas.restore();
        } else {
          canvas.save();
          canvas.translate(pt.dx, pt.dy);
          canvas.rotate(.3);
          final cloth = RRect.fromRectAndRadius(
            const Rect.fromLTRB(-13, -10, 13, 10),
            const Radius.circular(5),
          );
          canvas.drawRRect(cloth, _paint(const Color(0xff93d2d6)));
          for (var i = -9.0; i <= 9; i += 4) {
            canvas.drawLine(
              Offset(i, -7),
              Offset(i, 7),
              _stroke(Colors.white38, .8),
            );
          }
          canvas.restore();
        }
      }
    }
    canvas.restore();
  }

  double flowFor(double p) => math.sin(p * math.pi).abs();

  @override
  bool shouldRepaint(covariant ResinArt old) =>
      old.board != board ||
      old.reference != reference ||
      old.selected != selected ||
      old.pouring != pouring ||
      old.progress != progress ||
      old.polished != polished ||
      old.highlight != highlight ||
      old.toolStage != toolStage ||
      old.treated != treated ||
      old.toolPosition != toolPosition ||
      old.guide != guide ||
      old.finishWork != finishWork;
}

class PigmentArt extends CustomPainter {
  const PigmentArt(this.color, this.fill, this.active);
  final Color color;
  final double fill;
  final bool active;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 54, size.height / 70);
    final body = RRect.fromRectAndRadius(
      const Rect.fromLTRB(9, 19, 45, 65),
      const Radius.circular(11),
    );
    canvas.drawOval(
      const Rect.fromLTRB(5, 61, 49, 69),
      Paint()..color = Colors.black26,
    );
    canvas.drawRRect(
      body,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xffb2c1c7), Color(0xff4b535c), Color(0xff849099)],
        ).createShader(body.outerRect),
    );
    canvas.save();
    canvas.clipRRect(body);
    final r = Rect.fromLTRB(
      9,
      65 - 42 * fill.clamp(0.0, 1.0).toDouble(),
      45,
      65,
    );
    canvas.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Color.lerp(color, Colors.white, .44)!,
            color,
            Color.lerp(color, Colors.black, .35)!,
          ],
        ).createShader(body.outerRect),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(13, 25, 18, 60),
        const Radius.circular(3),
      ),
      Paint()..color = Colors.white38,
    );
    canvas.restore();
    canvas.drawRRect(
      body,
      Paint()
        ..color = (active ? const Color(0xffffe4a2) : Colors.white54)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(17, 10, 37, 24),
        const Radius.circular(4),
      ),
      Paint()..color = const Color(0xffc6c8c8),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(14, 4, 40, 15),
        const Radius.circular(4),
      ),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xff22242b), Color(0xff62616a), Color(0xff282a32)],
        ).createShader(const Rect.fromLTRB(14, 4, 40, 15)),
    );
    for (var i = 17.0; i < 40; i += 4) {
      canvas.drawLine(
        Offset(i, 7),
        Offset(i, 13),
        Paint()
          ..color = Colors.black26
          ..strokeWidth = 1,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant PigmentArt old) =>
      old.color != color || old.fill != fill || old.active != active;
}
