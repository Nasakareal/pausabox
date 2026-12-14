import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:typed_data';
import 'room_art.dart';
import 'package:flutter/material.dart';
import 'room_state.dart';

const roomAvatarColors = [
  Color(0xff497c80),
  Color(0xffa95a55),
  Color(0xff7771a5),
  Color(0xffb28a4d),
];
const roomFloorColors = [
  Color(0xff956454),
  Color(0xff9d6036),
  Color(0xff75726e),
  Color(0xff49575c),
  Color(0xff748a69),
  Color(0xff894455),
  Color(0xffb7b9b0),
  Color(0xff888380),
  Color(0xff9d353c),
  Color(0xffa27759),
  Color(0xff7280b0),
  Color(0xff7d7d7b),
  Color(0xff8d7e59),
  Color(0xff808569),
  Color(0xff222027),
  Color(0xff167aa6),
  Color(0xff5b6d72),
  Color(0xff52767c),
  Color(0xff5a9ac8),
  Color(0xffe7e0d3),
  Color(0xff5d4b48),
  Color(0xff58575a),
  Color(0xff456e88),
  Color(0xff261c15),
  Color(0xffad8053),
  Color(0xff98764c),
  Color(0xffb3c1c7),
  Color(0xffcedade),
  Color(0xff3b546e),
  Color(0xff3b546e),
  Color(0xff3d3e44),
  Color(0xffc584b2),
  Color(0xffb89680),
  Color(0xffb1b3aa),
  Color(0xffb8521b),
  Color(0xff764a72),
  Color(0xff86acce),
  Color(0xff7f7f7c),
  Color(0xffc5e5d5),
  Color(0xff817e7c),
  Color(0xffa44b35),
  Color(0xffa777ab),
  Color(0xffc1c2b5),
  Color(0xffdfdddd),
  Color(0xff9c5f35),
  Color(0xffd1bf26),
];
const roomWallColors = [
  Color(0xffbcb5a6),
  Color(0xff4e8230),
  Color(0xffaa846b),
  Color(0xff4d5d63),
  Color(0xffced2c3),
  Color(0xffda65d3),
  Color(0xff81827f),
  Color(0xff9b5e33),
  Color(0xfffbfbf7),
  Color(0xff6f7eaf),
  Color(0xffb7c9cb),
  Color(0xffa67a57),
  Color(0xff787043),
  Color(0xffc1ad70),
  Color(0xff1d1b23),
  Color(0xff96acad),
  Color(0xff77a1a6),
  Color(0xffc2c0b2),
  Color(0xff5599c8),
  Color(0xff9a8066),
  Color(0xffa8a5a3),
  Color(0xff4f8597),
  Color(0xff964d66),
  Color(0xff353e50),
  Color(0xffc89f70),
  Color(0xff986c4f),
  Color(0xffcb9b67),
  Color(0xffc48626),
  Color(0xffa681a1),
  Color(0xffca4750),
  Color(0xffa2dcc7),
  Color(0xff35515e),
  Color(0xff538e9b),
  Color(0xff3b4140),
  Color(0xffd2c49a),
  Color(0xffab4f37),
  Color(0xff9154b4),
  Color(0xffe2e1e1),
  Color(0xff98562f),
  Color(0xff906551),
  Color(0xffd8c626),
  Color(0xffaba291),
  Color(0xffa3a093),
  Color(0xffa29f94),
  Color(0xff8b897c),
  Color(0xffc3ab76),
  Color(0xff9f9e94),
  Color(0xffb3b4ab),
  Color(0xffb8b3a2),
  Color(0xffbbb7a8),
  Color(0xffa69e8e),
  Color(0xffc2c0b2),
  Color(0xffc0bdb0),
  Color(0xffb2a899),
  Color(0xffb0a494),
  Color(0xffb3b0a3),
  Color(0xffc7baaa),
];

class RoomProjection {
  RoomProjection(this.viewport, this.n, {this.minX = 0, this.minY = 0}) {
    scale = math.min(
      viewport.width / (n * 64 + 44),
      viewport.height / (n * 32 + 118),
    );
    origin = Offset(
      viewport.width / 2,
      (viewport.height - (n * 32 + 76) * scale) / 2 + 76 * scale,
    );
  }
  final Size viewport;
  final int n, minX, minY;
  factory RoomProjection.forRoom(
    Size size,
    RoomState room, {
    bool expanding = false,
  }) {
    final cells = {...room.tiles, if (expanding) ...room.expansionCells};
    final minX = cells.map((c) => c.x).reduce(math.min),
        minY = cells.map((c) => c.y).reduce(math.min);
    final n = math.max(
      cells.map((c) => c.x).reduce(math.max) - minX + 1,
      cells.map((c) => c.y).reduce(math.max) - minY + 1,
    );
    return RoomProjection(size, n, minX: minX, minY: minY);
  }
  late final double scale;
  late final Offset origin;
  Offset point(double x, double y, [double z = 0]) =>
      origin +
      Offset(
        ((x - minX) - (y - minY)) * 32 * scale,
        ((x - minX + y - minY) * 16 - z) * scale,
      );
  RoomCell unboundedCellAt(Offset p) {
    final x = (p.dx - origin.dx) / (32 * scale);
    final y = (p.dy - origin.dy) / (16 * scale);
    return RoomCell(((x + y) / 2).floor() + minX, ((y - x) / 2).floor() + minY);
  }

  RoomCell? cellAt(Offset p) {
    final c = unboundedCellAt(p);
    return c.x >= minX && c.y >= minY && c.x < minX + n && c.y < minY + n
        ? c
        : null;
  }

  Rect? spriteBounds(RoomFurniture f) {
    final cell = f.cell;
    if (cell == null) {
      return null;
    }
    final spec =
        roomSpriteSizes['${f.kind}_r${f.rotation}'] ?? roomSpriteSizes[f.kind];
    if (spec == null) {
      return null;
    }
    final long = roomProduct(f.kind).long;
    final w = long && f.rotation.isOdd ? 2.0 : 1.0;
    final d = long && f.rotation.isEven ? 2.0 : 1.0;
    final center = point(cell.x + w / 2, cell.y + d / 2);
    final factor = math.min(1.0, (long ? 90.0 : 60.0) / spec.$1);
    final dw = spec.$1 * scale * factor;
    final dh = spec.$2 * scale * factor;
    final bottom = f.walkable
        ? center.dy + dh / 2
        : center.dy + math.min(dw / 4, (long ? 21 : 12) * scale);
    return Rect.fromLTWH(center.dx - dw / 2, bottom - dh, dw, dh);
  }

  Rect bounds(RoomFurniture f) {
    final sprite = spriteBounds(f);
    if (sprite != null) {
      return sprite;
    }
    final c = f.cell!;
    final w = roomProduct(f.kind).long && f.rotation.isOdd ? 2.0 : 1.0;
    final d = roomProduct(f.kind).long && f.rotation.isEven ? 2.0 : 1.0;
    final corners = [
      point(c.x.toDouble(), c.y.toDouble()),
      point(c.x + w, c.y.toDouble()),
      point(c.x.toDouble(), c.y + d),
      point(c.x + w, c.y + d),
    ];
    final height = _height(f);
    return Rect.fromLTRB(
      corners.map((v) => v.dx).reduce(math.min) + 5 * scale,
      corners.map((v) => v.dy).reduce(math.min) - height * scale,
      corners.map((v) => v.dx).reduce(math.max) - 5 * scale,
      corners.map((v) => v.dy).reduce(math.max),
    );
  }

  double _height(RoomFurniture f) => switch (f.kind) {
    'lamp' => 57.0,
    'shelf' => 55.0,
    'computer' => 48.0,
    'arcade' => 65.0,
    'tv' => 44.0,
    'aquarium' => 43.0,
    'plant' => 40.0,
    'trophy' => 38.0,
    'bed' => 24.0,
    'chair' => 35.0,
    'sofa' => 34.0,
    'rug' => 0.0,
    'desk' || 'table' => 22.0,
    'fridge' || 'wardrobe' => 57.0,
    'stove' => 30.0,
    'speaker' => 40.0,
    _ => 25.0,
  };
  bool hits(RoomFurniture f, Offset p) {
    final sprite = spriteBounds(f);
    if (sprite != null) {
      return sprite.inflate(2 * scale).contains(p);
    }
    final c = f.cell!;
    final x = c.x.toDouble(), y = c.y.toDouble();
    final w = roomProduct(f.kind).long && f.rotation.isOdd ? 2.0 : 1.0;
    final d = roomProduct(f.kind).long && f.rotation.isEven ? 2.0 : 1.0;
    final z = _height(f);
    final silhouette = Path()
      ..addPolygon([
        point(x, y, z),
        point(x + w, y, z),
        point(x + w, y),
        point(x + w, y + d),
        point(x, y + d),
        point(x, y + d, z),
      ], true);
    return silhouette.contains(p);
  }

  RoomFurniture? furnitureAt(RoomState state, Offset p) {
    final items =
        state.furniture.where((f) => f.cell != null && !f.walkable).toList()
          ..sort((a, b) => depth(b).compareTo(depth(a)));
    for (final item in items) {
      if (hits(item, p)) {
        return item;
      }
    }
    return null;
  }

  static double depth(RoomFurniture f) =>
      f.footprint.map((c) => (c.x + c.y).toDouble()).reduce(math.max) + .5;
}

class RoomScene extends CustomPainter {
  RoomScene({
    required this.state,
    required this.player,
    required this.walking,
    required this.step,
    required this.facing,
    required this.editing,
    this.target,
    this.selected,
    this.dragged,
    this.dragCell,
    this.dragValid = false,
    this.dragOffset = Offset.zero,
    this.expanding = false,
    this.wallSide,
    this.art = const {},
  });
  final Map<String, ui.Image> art;
  final RoomState state;
  final Offset player;
  final bool walking, editing, expanding;
  final int? wallSide;
  final double step;
  final int facing;
  final RoomCell? target;
  final int? selected;
  final RoomFurniture? dragged;
  final RoomCell? dragCell;
  final bool dragValid;
  final Offset dragOffset;
  late Canvas _canvas;
  late RoomProjection _p;
  Color _shade(Color c, double factor) => Color.fromARGB(
    255,
    (c.r * 255 * factor).round().clamp(0, 255),
    (c.g * 255 * factor).round().clamp(0, 255),
    (c.b * 255 * factor).round().clamp(0, 255),
  );
  void _poly(List<Offset> pts, Color fill, {Color? edge}) {
    final path = Path()..addPolygon(pts, true);
    _canvas.drawPath(path, Paint()..color = fill);
    if (edge != null) {
      _canvas.drawPath(
        path,
        Paint()
          ..color = edge
          ..style = PaintingStyle.stroke
          ..strokeWidth = .75 * _p.scale,
      );
    }
  }

  void _line(Offset a, Offset b, Color color, [double width = 1]) =>
      _canvas.drawLine(
        a,
        b,
        Paint()
          ..color = color
          ..strokeWidth = width * _p.scale,
      );
  void _box(
    double x,
    double y,
    double w,
    double d,
    double z,
    double h,
    Color c, {
    Color? top,
  }) {
    final a = _p.point(x, y, z + h),
        b = _p.point(x + w, y, z + h),
        cc = _p.point(x + w, y + d, z + h),
        e = _p.point(x, y + d, z + h);
    final bb = _p.point(x + w, y, z),
        cb = _p.point(x + w, y + d, z),
        eb = _p.point(x, y + d, z);
    final edge = _shade(c, .65);
    _poly([e, cc, cb, eb], _shade(c, .78), edge: edge);
    _poly([b, cc, cb, bb], _shade(c, .59), edge: edge);
    _poly([a, b, cc, e], top ?? c, edge: edge);
  }

  void _rect(Offset p, double w, double h, Color color) => _canvas.drawRect(
    Rect.fromLTWH(p.dx, p.dy, w * _p.scale, h * _p.scale),
    Paint()..color = color,
  );
  void _shadow(double x, double y, double w, double d) => _poly([
    _p.point(x, y),
    _p.point(x + w, y),
    _p.point(x + w, y + d),
    _p.point(x, y + d),
  ], const Color(0x290b1019));
  List<Offset> _edge(RoomCell c, int side, [double z = 0]) {
    final x = c.x.toDouble(), y = c.y.toDouble();
    return switch (side) {
      0 => [_p.point(x, y, z), _p.point(x + 1, y, z)],
      1 => [_p.point(x + 1, y, z), _p.point(x + 1, y + 1, z)],
      2 => [_p.point(x, y + 1, z), _p.point(x + 1, y + 1, z)],
      _ => [_p.point(x, y, z), _p.point(x, y + 1, z)],
    };
  }

  void _wall(RoomCell c, int side, int style, double h) {
    final color = roomWallColors[style];
    final base = _edge(c, side), top = _edge(c, side, h);
    final texture = art['wall_${style}_flat'];
    if (texture != null) {
      final start = top[0].dx <= top[1].dx ? top[0] : top[1];
      final end = top[0].dx <= top[1].dx ? top[1] : top[0];
      final delta = end - start;
      final height = base[0].dy - top[0].dy;
      final face = Path()..addPolygon([top[0], top[1], base[1], base[0]], true);
      _poly([top[0], top[1], base[1], base[0]], color);
      _canvas.save();
      _canvas.clipPath(face, doAntiAlias: false);
      _canvas.translate(start.dx, start.dy);
      _canvas.transform(
        Float64List.fromList([
          delta.dx,
          delta.dy,
          0,
          0,
          0,
          height,
          0,
          0,
          0,
          0,
          1,
          0,
          0,
          0,
          0,
          1,
        ]),
      );
      _canvas.drawImageRect(
        texture,
        Rect.fromLTWH(
          0,
          0,
          texture.width.toDouble(),
          texture.height.toDouble(),
        ),
        const Rect.fromLTWH(0, 0, 1, 1),
        Paint()..filterQuality = FilterQuality.none,
      );
      _canvas.restore();
      _line(top[0], top[1], _shade(color, 1.15), 1.1);
      _line(base[0], base[1], _shade(color, .65), 1);
      return;
    }
    if (style == 11) {
      final doorTop = _edge(c, side, h);
      for (final segment in [(0.0, .14), (.86, 1.0)]) {
        _poly(
          [
            Offset.lerp(base[0], base[1], segment.$1)!,
            Offset.lerp(base[0], base[1], segment.$2)!,
            Offset.lerp(doorTop[0], doorTop[1], segment.$2)!,
            Offset.lerp(doorTop[0], doorTop[1], segment.$1)!,
          ],
          color,
          edge: _shade(color, .65),
        );
      }
      final bar = _edge(c, side, h * .83);
      _poly(
        [bar[0], bar[1], doorTop[1], doorTop[0]],
        color,
        edge: _shade(color, .65),
      );
      return;
    }
    _poly([base[0], base[1], top[1], top[0]], color, edge: _shade(color, .65));
    if (style == 10) {
      final low = _edge(c, side, h * .3), high = _edge(c, side, h * .83);
      final a = Offset.lerp(low[0], low[1], .17)!,
          b = Offset.lerp(low[0], low[1], .83)!,
          d = Offset.lerp(high[0], high[1], .17)!,
          e = Offset.lerp(high[0], high[1], .83)!;
      _poly(
        [a, b, e, d],
        const Color(0xff789cae),
        edge: const Color(0xff544d43),
      );
      _line(
        Offset.lerp(a, b, .5)!,
        Offset.lerp(d, e, .5)!,
        const Color(0xff544d43),
        1.5,
      );
      _line(
        Offset.lerp(a, d, .5)!,
        Offset.lerp(b, e, .5)!,
        const Color(0xff544d43),
        1.5,
      );
    }
    if ([2, 8].contains(style)) {
      for (var z = 10.0; z < h; z += 10) {
        final e = _edge(c, side, z);
        _line(e[0], e[1], _shade(color, .7), .8);
        final t = _edge(c, side, math.min(h, z + 10));
        _line(
          Offset.lerp(e[0], e[1], .5)!,
          Offset.lerp(t[0], t[1], .5)!,
          _shade(color, .7),
          .8,
        );
      }
    } else if (style == 7) {
      for (final t in [.25, .5, .75]) {
        _line(
          Offset.lerp(base[0], base[1], t)!,
          Offset.lerp(top[0], top[1], t)!,
          _shade(color, .7),
          .8,
        );
      }
    } else if (style == 9) {
      final e = _edge(c, side, h * .65);
      _line(e[0], e[1], const Color(0xff9d92ff), 2);
    }
    final trim = _edge(c, side, 4);
    _poly([base[0], base[1], trim[1], trim[0]], _shade(color, .65));
  }

  @override
  void paint(Canvas canvas, Size size) {
    _canvas = canvas;
    _p = RoomProjection.forRoom(size, state, expanding: expanding);
    if (_p.scale <= 0) {
      return;
    }
    final tiles = state.tiles.toList()
      ..sort((a, b) => (a.x + a.y).compareTo(b.x + b.y));
    for (final c in tiles) {
      final x = c.x.toDouble(), y = c.y.toDouble();
      final style = state.floorAt(c);
      final base = roomFloorColors[style];
      final color = style == 7 && (c.x + c.y).isOdd
          ? const Color(0xff34353b)
          : _shade(base, .91 + ((c.x * 17 + c.y * 31) % 7) * .025);
      if (!state.inside(state.adjacent(c, 1))) {
        _poly([
          _p.point(x + 1, y),
          _p.point(x + 1, y + 1),
          _p.point(x + 1, y + 1, -9),
          _p.point(x + 1, y, -9),
        ], _shade(base, .55));
      }
      if (!state.inside(state.adjacent(c, 2))) {
        _poly([
          _p.point(x, y + 1),
          _p.point(x + 1, y + 1),
          _p.point(x + 1, y + 1, -9),
          _p.point(x, y + 1, -9),
        ], _shade(base, .68));
      }
      _poly(
        [
          _p.point(x, y),
          _p.point(x + 1, y),
          _p.point(x + 1, y + 1),
          _p.point(x, y + 1),
        ],
        color,
        edge: _shade(base, .7),
      );
      final texture = art['floor_$style'];
      if (texture != null) {
        final a = _p.point(x, y);
        canvas.save();
        canvas.clipPath(
          Path()..addPolygon([
            _p.point(x, y),
            _p.point(x + 1, y),
            _p.point(x + 1, y + 1),
            _p.point(x, y + 1),
          ], true),
          doAntiAlias: false,
        );
        canvas.drawImageRect(
          texture,
          Rect.fromLTWH(
            0,
            0,
            texture.width.toDouble(),
            texture.height.toDouble(),
          ),
          Rect.fromLTWH(
            a.dx - 32 * _p.scale,
            a.dy,
            64 * _p.scale,
            32 * _p.scale,
          ),
          Paint()..filterQuality = FilterQuality.none,
        );
        canvas.restore();
      } else if ([0, 1, 9].contains(style)) {
        for (final t in [.25, .5, .75]) {
          _line(
            _p.point(x, y + t),
            _p.point(x + 1, y + t),
            _shade(color, .75),
            .65,
          );
        }
        _line(
          _p.point(x + .45, y),
          _p.point(x + .45, y + .25),
          _shade(color, .75),
          .65,
        );
      } else if ([2, 3, 5, 10].contains(style)) {
        final ink = style == 10 ? const Color(0xff62e0e2) : _shade(color, .7);
        _line(_p.point(x + .5, y), _p.point(x + .5, y + 1), ink, .8);
        _line(_p.point(x, y + .5), _p.point(x + 1, y + .5), ink, .8);
      } else if ([4, 6, 8, 11].contains(style)) {
        for (var i = 0; i < 8; i++) {
          final a = ((i * 37 + c.x * 13) % 83 + 8) / 100,
              b = ((i * 53 + c.y * 17) % 83 + 8) / 100;
          canvas.drawCircle(
            _p.point(x + a, y + b),
            _p.scale * (style == 11 ? 1.7 : .9),
            Paint()..color = _shade(color, i.isEven ? .75 : 1.15),
          );
        }
      }
      if (editing) {
        canvas.drawCircle(
          _p.point(x + .5, y + .5),
          1.5 * _p.scale,
          Paint()..color = const Color(0x99fff2cf),
        );
        if (wallSide != null) {
          final edge = _edge(c, wallSide!);
          _line(edge[0], edge[1], const Color(0xffa7cfb1), 2);
        }
      }
    }
    if (expanding) {
      for (final c in state.expansionCells) {
        final x = c.x.toDouble(), y = c.y.toDouble();
        _poly(
          [
            _p.point(x, y),
            _p.point(x + 1, y),
            _p.point(x + 1, y + 1),
            _p.point(x, y + 1),
          ],
          const Color(0x554fc997),
          edge: const Color(0xff79e2ae),
        );
        final center = _p.point(x + .5, y + .5);
        canvas.drawLine(
          center - Offset(5 * _p.scale, 0),
          center + Offset(5 * _p.scale, 0),
          Paint()
            ..color = const Color(0xffb5f4d4)
            ..strokeWidth = 2 * _p.scale,
        );
        canvas.drawLine(
          center - Offset(0, 5 * _p.scale),
          center + Offset(0, 5 * _p.scale),
          Paint()
            ..color = const Color(0xffb5f4d4)
            ..strokeWidth = 2 * _p.scale,
        );
      }
    }
    final drawnEdges = <String>{};
    final foregroundWalls = <(RoomCell, int, int)>[];
    final innerWalls = <(RoomCell, int, int, double)>[];
    for (final c in tiles) {
      for (var side = 0; side < 4; side++) {
        final style = state.wallAt(c, side);
        if (style == null || !drawnEdges.add(state.edgeKey(c, side))) {
          continue;
        }
        final inside = state.inside(state.adjacent(c, side));
        if (inside) {
          innerWalls.add((
            c,
            side,
            style,
            c.x + c.y + (side == 1 || side == 2 ? 1.5 : .5),
          ));
        } else if (side == 0 || side == 3) {
          _wall(c, side, style, 70);
        } else {
          foregroundWalls.add((c, side, style));
        }
      }
    }
    innerWalls.sort((a, b) => a.$4.compareTo(b.$4));
    for (final f in state.furniture.where(
      (f) => f.cell != null && f.walkable && f.id != dragged?.id,
    )) {
      _furniture(f);
    }
    final t = target;
    if (t != null) {
      final x = t.x.toDouble(), y = t.y.toDouble();
      _poly(
        [
          _p.point(x + .12, y + .12),
          _p.point(x + .88, y + .12),
          _p.point(x + .88, y + .88),
          _p.point(x + .12, y + .88),
        ],
        const Color(0x6673d6ac),
        edge: const Color(0xff9aebc2),
      );
    }
    final items =
        state.furniture
            .where((f) => f.cell != null && !f.walkable && f.id != dragged?.id)
            .toList()
          ..sort(
            (a, b) =>
                RoomProjection.depth(a).compareTo(RoomProjection.depth(b)),
          );
    final layers = <(double, void Function())>[
      for (final f in items) (RoomProjection.depth(f), () => _furniture(f)),
      (player.dx + player.dy + .6, _avatar),
      for (final wall in innerWalls)
        (wall.$4, () => _wall(wall.$1, wall.$2, wall.$3, 34)),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    for (final layer in layers) {
      layer.$2();
    }
    for (final wall in foregroundWalls) {
      _wall(wall.$1, wall.$2, wall.$3, 16);
    }
    final item = dragged;
    final cell = dragCell;
    if (item != null && cell != null) {
      final ghost = item.at(cell);
      final color = dragValid
          ? const Color(0xff7aefaf)
          : const Color(0xffff7777);
      canvas.saveLayer(null, Paint()..color = const Color(0xbfffffff));
      canvas.translate(dragOffset.dx, dragOffset.dy);
      _furniture(ghost, highlight: false);
      canvas.restore();
      for (final c in ghost.footprint) {
        final x = c.x.toDouble(), y = c.y.toDouble();
        _poly(
          [
            _p.point(x, y),
            _p.point(x + 1, y),
            _p.point(x + 1, y + 1),
            _p.point(x, y + 1),
          ],
          color.withAlpha(65),
          edge: color,
        );
      }
    }
  }

  void _furniture(RoomFurniture f, {bool highlight = true}) {
    final cell = f.cell!;
    final x = cell.x.toDouble(), y = cell.y.toDouble();
    final long = roomProduct(f.kind).long;
    final w = long && f.rotation.isOdd ? 1.84 : .84,
        d = long && f.rotation.isEven ? 1.84 : .84;
    if (highlight && selected == f.id) {
      _poly(
        [
          _p.point(x, y),
          _p.point(x + w + .16, y),
          _p.point(x + w + .16, y + d + .16),
          _p.point(x, y + d + .16),
        ],
        const Color(0x88f4cc75),
        edge: const Color(0xfff4cc75),
      );
    }
    final baseImage = art[f.kind];
    if (baseImage != null) {
      final rotated = art['${f.kind}_r${f.rotation}'];
      final image = rotated ?? baseImage;
      final center = _p.point(x + (w + .16) / 2, y + (d + .16) / 2);
      final rect =
          _p.spriteBounds(f) ??
          Rect.fromCenter(
            center: center,
            width: 40 * _p.scale,
            height: 40 * _p.scale,
          );
      if (!f.walkable) {
        _canvas.drawOval(
          Rect.fromCenter(
            center: center + Offset(0, 2 * _p.scale),
            width: math.min(rect.width * .8, (long ? 58 : 32) * _p.scale),
            height: (long ? 12 : 8) * _p.scale,
          ),
          Paint()..color = const Color(0x26000000),
        );
      }
      _canvas.save();
      if (rotated == null && f.rotation.isOdd) {
        _canvas.translate(center.dx * 2, 0);
        _canvas.scale(-1, 1);
      }
      _canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        rect,
        Paint()..filterQuality = FilterQuality.none,
      );
      _canvas.restore();
      return;
    }
    void box(
      double u,
      double v,
      double ww,
      double dd,
      double z,
      double h,
      Color color, {
      Color? top,
    }) {
      double xx = u, yy = v, a = ww, b = dd;
      if (f.rotation == 1) {
        xx = (long ? 2.0 : 1.0) - v - dd;
        yy = u;
        a = dd;
        b = ww;
      }
      if (f.rotation == 2) {
        xx = 1 - u - ww;
        yy = (long ? 2.0 : 1.0) - v - dd;
      }
      if (f.rotation == 3) {
        xx = v;
        yy = 1 - u - ww;
        a = dd;
        b = ww;
      }
      _box(x + xx, y + yy, a, b, z, h, color, top: top);
    }

    const wood = Color(0xff84614b),
        cream = Color(0xffd4c7a5),
        dark = Color(0xff43434c),
        teal = Color(0xff4e8983);
    _shadow(x + .06, y + .06, w, d);
    switch (f.kind) {
      case 'computer':
        for (final u in [.12, .77]) {
          for (final v in [.12, .77]) {
            box(u, v, .11, .11, 0, 18, wood);
          }
        }
        box(.06, .06, .88, .88, 18, 4, wood, top: const Color(0xffb18b64));
        box(.22, .13, .59, .48, 22, 24, cream);
        box(.29, .51, .45, .065, 27, 15, const Color(0xff3b4e4b));
        box(.34, .58, .35, .018, 30, 9, const Color(0xff70ad8b));
        box(.23, .67, .55, .18, 22, 2, const Color(0xffb6aa8d));
        for (var i = 0; i < 5; i++) {
          box(.27 + i * .09, .69, .06, .09, 24, 1, const Color(0xff7d796c));
        }
        box(.79, .69, .1, .14, 22, 2, cream);
        break;
      case 'bed':
        box(.08, .08, .84, 1.84, 0, 8, wood);
        box(.09, .12, .82, 1.76, 8, 7, cream);
        box(.11, .55, .78, 1.28, 15, 4, teal);
        box(.19, .22, .62, .29, 15, 4, const Color(0xffeee1c5));
        box(.08, .06, .84, .12, 8, 16, wood);
        break;
      case 'crate':
        box(.14, .14, .72, .72, 0, 19, wood, top: const Color(0xffb28b5d));
        box(.19, .19, .62, .62, 19, 2, const Color(0xff9d7651));
        box(.23, .23, .12, .54, 21, 1, wood);
        box(.65, .23, .12, .54, 21, 1, wood);
        break;
      case 'rug':
        box(.04, .04, .92, .92, 0, 1, const Color(0xff85595c));
        box(.13, .13, .74, .74, 1, .4, const Color(0xffc59870));
        box(.22, .22, .56, .56, 1.4, .4, const Color(0xff657c78));
        break;
      case 'plant':
        box(.29, .29, .42, .42, 0, 12, const Color(0xffa46d51));
        box(.26, .26, .48, .48, 12, 3, const Color(0xffc18a66));
        box(.32, .32, .36, .36, 15, 1, const Color(0xff503d31));
        box(.46, .46, .07, .07, 16, 19, const Color(0xff688453));
        for (final leaf in [
          (.26, .35, 22.0),
          (.54, .36, 27.0),
          (.36, .54, 32.0),
          (.41, .32, 36.0),
        ]) {
          box(leaf.$1, leaf.$2, .24, .20, leaf.$3, 4, const Color(0xff72945c));
        }
        break;
      case 'lamp':
        box(.31, .31, .38, .38, 0, 3, dark);
        box(.47, .47, .06, .06, 3, 37, wood);
        box(.24, .24, .52, .52, 40, 13, const Color(0xffe1c38e));
        box(.30, .30, .40, .40, 53, 3, cream);
        break;
      case 'shelf':
        box(.08, .09, .84, .42, 0, 5, wood);
        box(.08, .09, .09, .42, 5, 48, wood);
        box(.83, .09, .09, .42, 5, 48, wood);
        box(.08, .09, .84, .08, 5, 48, wood);
        for (final z in [5.0, 21.0, 37.0, 53.0]) {
          box(.08, .09, .84, .42, z, 2, wood);
          if (z < 53) {
            for (var i = 0; i < 4; i++) {
              box(
                .22 + i * .13,
                .22,
                .10,
                .19,
                z + 2,
                9.0 + (i % 3) * 2.0,
                [teal, const Color(0xffad7461), cream, dark][i],
              );
            }
          }
        }
        break;
      case 'chair':
      case 'sofa':
        final len = long ? 1.84 : .84;
        box(.08, .08, .84, len, 0, 8, wood);
        box(.08, .08, .84, len, 8, 10, teal);
        box(.08, .08, .15, len, 18, 14, teal);
        box(.23, .08, .68, .13, 18, 8, teal);
        box(.23, len - .05, .68, .13, 18, 8, teal);
        box(.26, .22, .58, len - .28, 18, 3, const Color(0xff78a39b));
        break;
      case 'tv':
        box(.09, .14, .82, .72, 0, 14, wood);
        box(.14, .18, .72, .53, 14, 24, dark);
        box(.21, .69, .51, .04, 19, 15, const Color(0xff788d96));
        box(.75, .69, .05, .04, 18, 3, cream);
        break;
      case 'arcade':
        box(.10, .11, .80, .78, 0, 19, const Color(0xff4e596f));
        box(.12, .13, .76, .58, 19, 40, const Color(0xff536e8b));
        box(.19, .68, .61, .06, 31, 21, dark);
        box(.23, .73, .51, .025, 34, 14, const Color(0xff79b29c));
        box(.10, .69, .80, .23, 21, 5, const Color(0xffc09c66));
        box(.28, .78, .07, .07, 26, 5, const Color(0xffc86860));
        box(.65, .80, .08, .08, 26, 2, teal);
        box(.14, .13, .72, .58, 57, 5, const Color(0xffd2ac6d));
        break;
      case 'aquarium':
        box(.10, .16, .80, .68, 0, 16, wood);
        box(
          .12,
          .18,
          .76,
          .64,
          16,
          22,
          const Color(0xff639caa),
          top: const Color(0xffa4c6bd),
        );
        box(.15, .77, .70, .035, 18, 3, const Color(0xffc9b285));
        box(.33, .79, .11, .025, 28, 4, const Color(0xffe1a76c));
        box(.58, .79, .09, .025, 24, 3, const Color(0xffe5c38b));
        box(.12, .18, .76, .64, 38, 2, dark);
        break;
      case 'desk':
      case 'table':
        final h = f.kind == 'desk' ? 20.0 : 12.0;
        for (final u in [.12, .76]) {
          for (final v in [.12, .76]) {
            box(u, v, .12, .12, 0, h, wood);
          }
        }
        box(.06, .06, .88, .88, h, 4, wood, top: const Color(0xffb18b64));
        if (f.kind == 'desk') {
          box(.12, .12, .28, .7, 8, 12, wood);
        }
        break;
      case 'fridge':
        box(.08, .10, .84, .77, 0, 55, const Color(0xffbdccc9));
        box(.12, .86, .76, .04, 3, 33, const Color(0xffe0e4d8));
        box(.12, .86, .76, .04, 38, 14, const Color(0xffe0e4d8));
        box(.73, .91, .07, .03, 21, 11, dark);
        box(.73, .91, .07, .03, 40, 8, dark);
        break;
      case 'stove':
        box(.08, .08, .84, .84, 0, 24, const Color(0xffb4b9b2));
        box(.08, .08, .84, .84, 24, 3, dark);
        for (final u in [.18, .55]) {
          for (final v in [.18, .55]) {
            box(u, v, .26, .26, 27, 1, const Color(0xff777775));
          }
        }
        box(.16, .93, .68, .025, 5, 13, dark);
        box(.24, .96, .52, .025, 8, 7, const Color(0xff7c9297));
        break;
      case 'wardrobe':
        box(.07, .08, .86, .75, 0, 55, wood, top: const Color(0xffad815e));
        for (final u in [.12, .53]) {
          box(u, .84, .35, .05, 3, 48, const Color(0xffaa825e));
        }
        for (final u in [.41, .54]) {
          box(u, .91, .035, .04, 23, 8, cream);
        }
        break;
      case 'speaker':
        box(.22, .20, .56, .56, 0, 39, dark);
        box(.29, .78, .42, .035, 5, 16, const Color(0xff777977));
        box(.35, .82, .30, .02, 8, 10, const Color(0xff32343b));
        box(.36, .78, .28, .03, 25, 9, const Color(0xff96938a));
        break;
      case 'trophy':
        box(.22, .22, .56, .56, 0, 12, wood);
        box(.31, .31, .38, .38, 12, 3, dark);
        box(.45, .45, .10, .10, 15, 6, const Color(0xffb89450));
        box(.33, .33, .34, .34, 21, 12, const Color(0xffd4ad5c));
        box(.27, .39, .06, .20, 24, 6, const Color(0xffd4ad5c));
        box(.67, .39, .06, .20, 24, 6, const Color(0xffd4ad5c));
        break;
    }
  }

  void _avatar() {
    final x = player.dx + .5, y = player.dy + .5;
    final p = _p.point(x, y);
    final s = _p.scale;
    final bob = walking ? math.sin(step * math.pi * 2).abs() * 2 : 0.0;
    final stride = walking ? math.sin(step * math.pi * 2) * 3 : 0.0;
    _canvas.drawOval(
      Rect.fromCenter(center: p, width: 23 * s, height: 9 * s),
      Paint()..color = const Color(0x430b1019),
    );
    Offset o(double dx, double dy) => p + Offset(dx * s, (dy - bob) * s);
    const shoes = Color(0xff2c333e),
        skin = Color(0xffdab08a),
        hair = Color(0xff514037);
    _rect(o(-7, -10 + stride), 6, 9, shoes);
    _rect(o(1, -10 - stride), 6, 9, shoes);
    _rect(o(-9, -24), 18, 15, roomAvatarColors[state.avatar]);
    _rect(o(-12, -22 + stride), 4, 12, skin);
    _rect(o(8, -22 - stride), 4, 12, skin);
    _rect(o(-8, -39), 16, 15, skin);
    _rect(o(-9, -41), 18, 7, hair);
    _rect(o(-9, -35), 3, 7, hair);
    if (facing == 0 || facing == 1) {
      _rect(o(facing == 0 ? -4 : 2, -32), 2, 2, shoes);
      _rect(o(facing == 0 ? 3 : -5, -32), 2, 2, shoes);
      _rect(o(-2, -27), 4, 1, const Color(0xffa46e63));
    } else {
      _rect(o(-7, -35), 14, 9, hair);
    }
    _rect(o(-6, -24), 12, 2, const Color(0xffd4c5a5));
  }

  @override
  bool shouldRepaint(covariant RoomScene oldDelegate) => true;
}

class RoomItemPreview extends CustomPainter {
  const RoomItemPreview(this.keyName);
  final String keyName;
  @override
  void paint(Canvas canvas, Size size) {
    final state = RoomState.initial({});
    final scene = RoomScene(
      state: state,
      player: Offset.zero,
      walking: false,
      step: 0,
      facing: 0,
      editing: false,
    );
    scene._canvas = canvas;
    scene._p = RoomProjection(size, 1);
    if (keyName.startsWith('floor_')) {
      final index = int.parse(keyName.substring(6));
      final p = scene._p;
      scene._poly(
        [p.point(0, 0), p.point(1, 0), p.point(1, 1), p.point(0, 1)],
        roomFloorColors[index],
        edge: Colors.white54,
      );
      for (final t in [.25, .5, .75]) {
        scene._line(p.point(0, t), p.point(1, t), Colors.white24);
      }
    } else if (keyName.startsWith('wall_')) {
      scene._wall(
        const RoomCell(0, 0),
        3,
        int.parse(keyName.split('_')[1]),
        65,
      );
    } else {
      scene._furniture(RoomFurniture(-1, keyName, const RoomCell(0, 0)));
    }
  }

  @override
  bool shouldRepaint(covariant RoomItemPreview oldDelegate) =>
      oldDelegate.keyName != keyName;
}
