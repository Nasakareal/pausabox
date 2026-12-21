import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'crowd_model.dart';

enum LegionMode {
  infantry('Infantería', 'Recluta soldados y conquista el paso.'),
  armor('Blindados', 'Refuerza tu columna de tanques.'),
  cavalry('Caballería', 'Dirige la carga de tus jinetes.'),
  air('Escuadrón aéreo', 'Reúne aviones y atraviesa el corredor aéreo.');

  const LegionMode(this.title, this.mission);
  final String title, mission;
  static LegionMode forLevel(int level) {
    const rotation = [
      infantry,
      armor,
      infantry,
      air,
      cavalry,
      armor,
      cavalry,
      air,
      infantry,
      air,
      armor,
      cavalry,
    ];
    return rotation[(math.max(1, level) - 1) % rotation.length];
  }

  String threatTitle(LegionThreat threat) =>
      threat == LegionThreat.volley && (this == armor || this == air)
      ? 'SALVA'
      : threat.title;
  int get visibleLimit => switch (this) {
    infantry => 34,
    armor => 12,
    cavalry => 16,
    air => 11,
  };
  int get columns => switch (this) {
    infantry => 8,
    armor => 4,
    cavalry => 5,
    air => 4,
  };
  double get rowSpacing => switch (this) {
    infantry => .72,
    armor => 1.45,
    cavalry => 1.2,
    air => 2.25,
  };
  double get spread => this == infantry
      ? .105
      : this == air
      ? .24
      : .18;
}

class LegionUnitArt {
  static const assetPath = 'assets/games/legion/march_atlas.png';
  static const cellSize = 192;
  static const frameCount = 4;
  static const teamCount = 4;
  static ui.Image? _atlas;
  static Future<void>? _loading;

  static Future<void> load() async {
    if (_atlas != null) return;
    final pending = _loading ??= _loadAtlas();
    try {
      await pending;
    } catch (_) {
      if (identical(_loading, pending)) _loading = null;
      rethrow;
    }
  }

  static Future<void> _loadAtlas() async {
    final data = await rootBundle.load(assetPath);
    final codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    try {
      final frame = await codec.getNextFrame();
      final image = frame.image;
      if (image.width != cellSize * frameCount ||
          image.height != cellSize * teamCount * LegionMode.values.length) {
        image.dispose();
        throw StateError('Atlas de Legión Rush inválido.');
      }
      _atlas = image;
    } finally {
      codec.dispose();
    }
  }

  static int atlasRow(LegionMode mode, bool ally, LegionBanner banner) =>
      mode.index * teamCount + (ally ? banner.index : teamCount - 1);

  static void drawInfantryBatch(
    Canvas canvas,
    List<({Offset position, double scale, int index})> units,
    double clock, {
    required bool ally,
    required LegionBanner banner,
  }) {
    final atlas = _atlas;
    if (atlas == null || units.isEmpty) return;
    final row = atlasRow(LegionMode.infantry, ally, banner);
    final transforms = <ui.RSTransform>[];
    final sources = <Rect>[];
    for (final unit in units) {
      final phase = clock * 12 + unit.index * 1.7;
      final frame = ((phase / (math.pi / 2)).floor()) % frameCount;
      transforms.add(ui.RSTransform.fromComponents(
        rotation: 0,
        scale: unit.scale * 48 / cellSize,
        anchorX: cellSize / 2,
        anchorY: 146,
        translateX: unit.position.dx,
        translateY: unit.position.dy,
      ));
      sources.add(Rect.fromLTWH(
        (frame * cellSize).toDouble(),
        (row * cellSize).toDouble(),
        cellSize.toDouble(),
        cellSize.toDouble(),
      ));
    }
    canvas.drawAtlas(atlas, transforms, sources, null, null, null,
        Paint()..filterQuality = FilterQuality.low);
  }

  static void draw(
    Canvas c,
    Offset position,
    double scale,
    LegionMode mode,
    Color color,
    double phase, {
    required bool ally,
    required bool fighting,
    required bool commander,
    LegionOrder? order,
    bool roadView = false,
    LegionBanner banner = LegionBanner.dawn,
  }) {
    final atlas = _atlas;
    if (atlas == null || scale <= 0) return;
    final frame = ((phase / (math.pi / 2)).floor()) % frameCount;
    final row = atlasRow(mode, ally, banner);
    final source = Rect.fromLTWH(
      (frame * cellSize).toDouble(),
      (row * cellSize).toDouble(),
      cellSize.toDouble(),
      cellSize.toDouble(),
    );
    final shadowWidth = switch (mode) {
      LegionMode.infantry => 13.0,
      LegionMode.armor => 27.0,
      LegionMode.cavalry => 15.0,
      LegionMode.air => 0.0,
    };
    final shadowHeight = switch (mode) {
      LegionMode.infantry => 5.0,
      LegionMode.armor => 12.0,
      LegionMode.cavalry => 10.0,
      LegionMode.air => 0.0,
    };
    c.save();
    c.translate(position.dx, position.dy);
    c.scale(scale);
    if (shadowWidth > 0) {
      c.drawOval(
        Rect.fromCenter(
          center: const Offset(0, 1.6),
          width: shadowWidth,
          height: shadowHeight,
        ),
        Paint()..color = const Color(0x50111e27),
      );
    }
    if (mode == LegionMode.air) {
      c.translate(0, -7 + math.sin(phase * .35) * .8);
      if (ally) {
        final trailPaint = Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x99e7f6ff), Color(0x00e7f6ff)],
          ).createShader(const Rect.fromLTWH(-8, -4, 16, 17));
        for (final x in [-2.6, 4.5]) {
          final trail = Path()
            ..moveTo(x - .8, -4)
            ..lineTo(x - .6, 13)
            ..lineTo(x + .6, 13)
            ..lineTo(x + .8, -4)
            ..close();
          c.drawPath(trail, trailPaint);
        }
      }
    }
    c.drawImageRect(
      atlas,
      source,
      const Rect.fromLTWH(-24, -36.5, 48, 48),
      Paint()..filterQuality = FilterQuality.medium,
    );
    if (commander) {
      final y = switch (mode) {
        LegionMode.infantry => -31.0,
        LegionMode.armor => -25.0,
        LegionMode.cavalry => -37.0,
        LegionMode.air => -27.0,
      };
      final marker = Path()
        ..moveTo(0, y - 2.5)
        ..lineTo(3, y)
        ..lineTo(0, y + 2.5)
        ..lineTo(-3, y)
        ..close();
      c.drawPath(marker, Paint()..color = const Color(0xffffd38b));
      c.drawPath(
        marker,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = .65,
      );
    }
    c.restore();
  }
}
