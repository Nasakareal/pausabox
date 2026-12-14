import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'paint_model.dart';
import 'sand_flow.dart';
import 'belt_geometry.dart';

const _stageSize = Size(360, 402);
const _tray = Rect.fromLTWH(7, 5, 346, 346);
const _bucketSize = Size(30, 28);
const _slotPitch = 38.0;
const _slotWidth = 35.0;
const _textureScale = 4.0;
int _grainCount(PaintPuzzle puzzle) => puzzle.visualGrains;

double _random(int seed) {
  var v = (seed + 0x9e3779b9) & 0xffffffff;
  v = ((v ^ (v >>> 16)) * 0x45d9f3b) & 0xffffffff;
  v = ((v ^ (v >>> 16)) * 0x45d9f3b) & 0xffffffff;
  v ^= v >>> 16;
  return (v & 0xffffff) / 16777216;
}

final _trayGrainsDark = _trayGrains(0);
final _trayGrainsLight = _trayGrains(1);
Float32List _trayGrains(int parity) {
  final points = <double>[];
  for (var i = parity; i < 640; i += 2) {
    points.addAll([
      _tray.left + _random(i * 11 + 7) * _tray.width,
      _tray.top + _random(i * 13 + 107) * _tray.height,
    ]);
  }
  return Float32List.fromList(points);
}

double _unit(double value) => value.clamp(0.0, 1.0).toDouble();
Color _shade(Color color, double value) => value >= 0
    ? Color.lerp(color, Colors.white, _unit(value))!
    : Color.lerp(color, const Color(0xff3c2822), _unit(-value))!;

Rect _artRect(PaintPuzzle puzzle) {
  final scale = math.min(336 / puzzle.width, 336 / puzzle.height);
  return Rect.fromCenter(
    center: _tray.center,
    width: scale * puzzle.width,
    height: scale * puzzle.height,
  );
}

Rect _cellRect(PaintPuzzle puzzle, int index) {
  final art = _artRect(puzzle);
  final w = art.width / puzzle.width, h = art.height / puzzle.height;
  return Rect.fromLTWH(
    art.left + index % puzzle.width * w,
    art.top + index ~/ puzzle.width * h,
    w,
    h,
  );
}

Offset _grainOrigin(Rect cell, int index, int grain, int count) {
  final seed = index * 731 + grain * 37 + 301;
  final x = ((grain * 7 % count) + _random(seed)) / count;
  final y = 1 - (grain + _random(seed + 11)) / count;
  return Offset(cell.left + x * cell.width, cell.top + y * cell.height);
}

Offset _slotCenter(int slot) => Offset(
  _stageSize.width / 2 + (slot - (PaintBoard.maxSlots - 1) / 2) * _slotPitch,
  376,
);
Offset _mouth(int slot) => _slotCenter(slot) + const Offset(0, -11);

class SandStage extends StatefulWidget {
  const SandStage({
    super.key,
    required this.board,
    required this.buckets,
    required this.flow,
    required this.animation,
    this.idleBelt,
    this.onExtraSlot,
    this.watchingAd = false,
  });
  final PaintBoard board;
  final List<PaintBucket?> buckets;
  final SandFlow? flow;
  final Animation<double> animation;
  final Animation<double>? idleBelt;
  final VoidCallback? onExtraSlot;
  final bool watchingAd;
  @override
  State<SandStage> createState() => _SandStageState();
}

class _SandStageState extends State<SandStage> {
  PaintPuzzle? _puzzle;
  final Map<int, ui.Picture> _tiles = {};
  _SandScene? _scene;
  ui.Image? _texture;
  PaintBoard? _board;
  SandFlow? _flow;

  @override
  void dispose() {
    _scene?.dispose();
    _texture?.dispose();
    for (final tile in _tiles.values) {
      tile.dispose();
    }
    super.dispose();
  }

  ui.Image? _makeTexture(PaintPuzzle puzzle) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(_textureScale);
    for (var index = 0; index < puzzle.art.length; index++) {
      if (puzzle.art[index] < 0) continue;
      _paintGrainTile(canvas, puzzle, index);
    }
    final picture = recorder.endRecording();
    try {
      return picture.toImageSync(
        (_stageSize.width * _textureScale).round(),
        (_stageSize.height * _textureScale).round(),
      );
    } catch (_) {
      return null;
    } finally {
      picture.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final puzzle = widget.board.puzzle;
    if (!identical(_puzzle, puzzle)) {
      _scene?.dispose();
      _scene = null;
      for (final tile in _tiles.values) {
        tile.dispose();
      }
      _tiles.clear();
      _texture?.dispose();
      _texture = puzzle.fullCard && !puzzle.naturalSand
          ? _makeTexture(puzzle)
          : null;
      _puzzle = puzzle;
    }
    if (_scene == null ||
        !identical(_board, widget.board) ||
        !identical(_flow, widget.flow)) {
      _scene?.dispose();
      _scene = _SandScene(widget.board, widget.flow, _tiles, _texture);
      _board = widget.board;
      _flow = widget.flow;
    }
    return Semantics(
      label:
          '${puzzle.title}. ${widget.board.remaining} porciones de arena restantes. '
          '${widget.buckets.whereType<PaintBucket>().length} cubetas activas de ${widget.board.slotCapacity}.',
      child: AspectRatio(
        aspectRatio: _stageSize.aspectRatio,
        child: LayoutBuilder(
          builder: (_, constraints) {
            final scale = constraints.maxWidth / _stageSize.width;
            final nextSlot = widget.board.slotCapacity;
            return Stack(
              children: [
                Positioned.fill(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      isComplex: true,
                      willChange: widget.flow != null || puzzle.conveyor,
                      painter: _StagePainter(
                        _scene!,
                        widget.buckets,
                        widget.animation,
                        widget.idleBelt,
                      ),
                    ),
                  ),
                ),
                if (!puzzle.conveyor && widget.board.canUnlockSlot)
                  Positioned(
                    left: (_slotCenter(nextSlot).dx - _slotPitch / 2) * scale,
                    top: 354 * scale,
                    width: _slotPitch * scale,
                    height: 44 * scale,
                    child: Semantics(
                      button: true,
                      label: 'Ver anuncio para añadir un espacio',
                      child: Material(
                        color: const Color(0xffece9ff),
                        borderRadius: BorderRadius.circular(10),
                        child: InkWell(
                          key: const ValueKey('paint-extra-slot'),
                          onTap: widget.onExtraSlot,
                          borderRadius: BorderRadius.circular(10),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(3, 2, 3, 2),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (widget.watchingAd)
                                    const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 1.8,
                                      ),
                                    )
                                  else
                                    const Icon(
                                      Icons.ondemand_video_rounded,
                                      size: 15,
                                      color: Color(0xff5546a0),
                                    ),
                                  const Text(
                                    '+1',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xff5546a0),
                                      height: 1,
                                    ),
                                  ),
                                  const Text(
                                    'Anuncio',
                                    style: TextStyle(
                                      fontSize: 7.4,
                                      color: Color(0xff7767b7),
                                      height: 1,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

const _shades = [-.28, -.14, -.04, .07, .19, .33];

double _smooth(double t) {
  final v = _unit(t);
  return v * v * (3 - 2 * v);
}

ui.Picture _grainTile(PaintPuzzle puzzle, int index) {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  _paintGrainTile(canvas, puzzle, index);
  return recorder.endRecording();
}

void _paintGrainTile(Canvas canvas, PaintPuzzle puzzle, int index) {
  final rect = _cellRect(puzzle, index);
  final color = Color(puzzle.palette[puzzle.art[index]]);
  final paint = Paint();
  final grainSize = puzzle.slowSand
      ? .28
      : puzzle.fineSand
      ? .42
      : (rect.width / 5.0).clamp(.82, 2.2).toDouble();
  if (!puzzle.fineSand) {
    canvas.drawRect(rect.inflate(.05), paint..color = _shade(color, -.07));
  }
  for (var g = 0; g < _grainCount(puzzle); g++) {
    final pos = _grainOrigin(rect, index, g, _grainCount(puzzle));
    canvas.drawCircle(
      pos,
      grainSize * (.30 + _random(index * 719 + g * 43) * .18),
      paint
        ..color = _shade(color, _shades[(g * 7 + index * 3) % _shades.length]),
    );
  }
}

class _MovingColumn {
  _MovingColumn(this.initial, this.remaining, this.events, this.oldRemoved);
  final List<int> initial, remaining;
  final List<SandRelease> events;
  final int oldRemoved;

  double shift(PaintPuzzle puzzle, int rank, double now) {
    if (puzzle.fullCard) {
      final index = initial[rank];
      var distance = oldRemoved.toDouble();
      for (final event in events) {
        if (event.index < index) break;
        distance += _unit((now - event.start) / SandRelease.spread);
        if (event.index == index) break;
      }
      return distance * _artRect(puzzle).height / puzzle.height;
    }
    final source = initial[rank] ~/ puzzle.width;
    var pos = (initial[rank + oldRemoved] ~/ puzzle.width).toDouble();
    for (var k = 0; k < events.length; k++) {
      final event = events[k];
      if (event.index == initial[rank] || event.index < initial[rank]) break;
      final prev = initial[rank + oldRemoved + k] ~/ puzzle.width;
      final next = initial[rank + oldRemoved + k + 1] ~/ puzzle.width;
      pos += (next - prev) * _smooth((now - event.start - 12) / 104);
    }
    return (pos - source) * _artRect(puzzle).height / puzzle.height;
  }
}

class _SandScene {
  _SandScene(this.board, this.flow, this.tiles, this.texture) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final puzzle = board.puzzle;
    if (puzzle.granular) {
      staticSurface = recorder.endRecording();
      granularPositions = board.grainPositions;
      if (puzzle.naturalSand) _prepareNatural();
      for (final event in flow?.releases ?? const <SandRelease>[]) {
        byIndex[event.index] = event;
      }
      return;
    }
    for (var c = 0; c < puzzle.width; c++) {
      final initial = <int>[], remaining = <int>[];
      for (var r = 0; r < puzzle.height; r++) {
        final index = r * puzzle.width + c;
        if (puzzle.art[index] >= 0) initial.add(index);
        if (board.cells[index] >= 0) remaining.add(index);
      }
      final events = flow?.byColumn[c] ?? const <SandRelease>[];
      final column = _MovingColumn(
        initial,
        remaining,
        events,
        initial.length - remaining.length,
      );
      columns.add(column);
      if (events.isNotEmpty) {
        moving.add(column);
        continue;
      }
      if (texture != null) continue;
      for (var rank = 0; rank < remaining.length; rank++) {
        final index = remaining[rank];
        final dy = column.shift(puzzle, rank, 0);
        drawTile(canvas, index, dy);
      }
    }
    staticSurface = recorder.endRecording();
    for (final event in flow?.releases ?? const <SandRelease>[]) {
      byIndex[event.index] = event;
    }
  }
  final PaintBoard board;
  final SandFlow? flow;
  final Map<int, ui.Picture> tiles;
  final ui.Image? texture;
  final List<_MovingColumn> columns = [];
  final List<_MovingColumn> moving = [];
  final Map<int, SandRelease> byIndex = {};
  late final ui.Picture staticSurface;
  List<int> granularPositions = const [];
  late final Float32List _atlasTransforms = Float32List(puzzle.art.length * 4);
  late final Float32List _atlasRects = Float32List(puzzle.art.length * 4);
  PaintPuzzle get puzzle => board.puzzle;

  void drawTile(Canvas canvas, int index, double dy) {
    final picture = tiles.putIfAbsent(index, () => _grainTile(puzzle, index));
    canvas.save();
    canvas.translate(0, dy);
    canvas.drawPicture(picture);
    canvas.restore();
  }

  ui.Picture? _naturalStatic;
  final List<(int, int, int)> _naturalMoving = [];
  final List<double> _naturalX = [], _naturalY = [], _naturalDelay = [];
  final List<int> _naturalGroup = [];
  late final List<Float32List> _naturalBuffers;
  late final List<int> _naturalUsed;
  late final List<Paint> _naturalPaints;

  void _prepareNatural() {
    final p = puzzle;
    final art = _artRect(p);
    final w = art.width / p.width, h = art.height / p.height;
    final frames = flow?.avalanches ?? const <SandAvalanche>[];
    final before = frames.isEmpty ? granularPositions : frames.first.before;
    final after = frames.isEmpty ? before : frames.first.after;
    final groups = List.generate(p.colorCount * 3, (_) => <double>[]);
    final counts = List<int>.filled(groups.length, 0);
    for (var id = 0; id < before.length; id++) {
      final from = before[id];
      if (from < 0) continue;
      final to = after[id];
      final group = p.art[id] * 3 + id % 3;
      final jx = (_random(id * 19 + 11) - .5) * w * .32;
      final jy = (_random(id * 23 + 71) - .5) * h * .32;
      final x = art.left + (from % p.width + .5) * w + jx;
      final y = art.top + (from ~/ p.width + .5) * h + jy;
      if (from == to) {
        groups[group].addAll([x, y]);
      } else {
        _naturalMoving.add((id, from, to));
        _naturalX.add(jx);
        _naturalY.add(jy);
        _naturalGroup.add(group);
        _naturalDelay.add(
          (1 - (from ~/ p.width) / (p.height - 1)) * .26 +
              _random(id * 31 + 7) * .18,
        );
        counts[group]++;
      }
    }
    _naturalPaints = List.generate(
      groups.length,
      (i) => Paint()
        ..color = _shade(Color(p.palette[i ~/ 3]), const [-.13, .0, .13][i % 3])
        ..strokeCap = StrokeCap.round
        ..strokeWidth = w * 1.16,
    );
    _naturalBuffers = List.generate(
      groups.length,
      (i) => Float32List(counts[i] * 2),
    );
    _naturalUsed = List<int>.filled(groups.length, 0);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    for (var i = 0; i < groups.length; i++) {
      if (groups[i].isNotEmpty) {
        canvas.drawRawPoints(
          ui.PointMode.points,
          Float32List.fromList(groups[i]),
          _naturalPaints[i],
        );
      }
    }
    _naturalStatic = recorder.endRecording();
  }

  void _drawNatural(Canvas canvas, double now) {
    final picture = _naturalStatic;
    if (picture != null) canvas.drawPicture(picture);
    if (_naturalMoving.isEmpty) return;
    final frame = flow!.avalanches.first;
    final phase = _unit((now - frame.start) / (frame.end - frame.start));
    final art = _artRect(puzzle);
    final w = art.width / puzzle.width, h = art.height / puzzle.height;
    _naturalUsed.fillRange(0, _naturalUsed.length, 0);
    for (var i = 0; i < _naturalMoving.length; i++) {
      final (id, from, to) = _naturalMoving[i];
      final release = to < 0 ? byIndex[id] : null;
      if (release != null && now >= release.departure(1, 3)) continue;
      final end = to >= 0 ? to : release!.origin!;
      final delay = _naturalDelay[i];
      final t = release == null
          ? _unit((phase - delay) / (1 - delay))
          : _unit(
              (now - frame.start) /
                  math.max(1.0, release.departure(1, 3) - frame.start),
            );
      final smooth = t * t * (3 - 2 * t);
      final drift = math.sin(math.pi * t) * _naturalX[i] * 1.8;
      final x =
          art.left +
          (from % puzzle.width +
                  .5 +
                  (end % puzzle.width - from % puzzle.width) * smooth) *
              w +
          _naturalX[i] +
          drift;
      final y =
          art.top +
          (from ~/ puzzle.width +
                  .5 +
                  (end ~/ puzzle.width - from ~/ puzzle.width) * smooth) *
              h +
          _naturalY[i];
      final group = _naturalGroup[i], at = _naturalUsed[group];
      _naturalBuffers[group][at] = x;
      _naturalBuffers[group][at + 1] = y;
      _naturalUsed[group] = at + 2;
    }
    for (var i = 0; i < _naturalUsed.length; i++) {
      if (_naturalUsed[i] > 0) {
        canvas.drawRawPoints(
          ui.PointMode.points,
          Float32List.sublistView(_naturalBuffers[i], 0, _naturalUsed[i]),
          _naturalPaints[i],
        );
      }
    }
  }

  void dispose() {
    staticSurface.dispose();
    _naturalStatic?.dispose();
  }

  void drawSand(Canvas canvas, double now) {
    if (puzzle.naturalSand) {
      _drawNatural(canvas, now);
      return;
    }
    if (puzzle.granular) {
      _drawGranular(canvas, now);
      return;
    }
    final image = texture;
    if (image != null) {
      final art = _artRect(puzzle);
      final w = art.width / puzzle.width, h = art.height / puzzle.height;
      final paint = Paint()
        ..isAntiAlias = false
        ..filterQuality = ui.FilterQuality.low;
      for (var c = 0; c < columns.length; c++) {
        final column = columns[c];
        var removed = column.oldRemoved.toDouble();
        for (final event in column.events) {
          removed += _unit((now - event.start) / SandRelease.spread);
        }
        final height = art.height - removed * h;
        if (height <= .001) continue;
        final source = Rect.fromLTWH(art.left + c * w, art.top, w, height);
        final pixelSource = Rect.fromLTRB(
          source.left * _textureScale,
          source.top * _textureScale,
          source.right * _textureScale,
          source.bottom * _textureScale,
        );
        canvas.drawImageRect(
          image,
          pixelSource,
          source.shift(Offset(0, removed * h)),
          paint,
        );
      }
      return;
    }
    canvas.drawPicture(staticSurface);
    final n = _grainCount(puzzle);
    final radius = (_artRect(puzzle).width / puzzle.width / 8)
        .clamp(.74, 1.65)
        .toDouble();
    final groups = <int, List<double>>{};
    for (final column in moving) {
      for (var rank = 0; rank < column.remaining.length; rank++) {
        final index = column.remaining[rank];
        final event = byIndex[index];
        if (event != null && now >= event.start + SandRelease.spread) continue;
        if (puzzle.fullCard) {
          final dy = column.shift(puzzle, rank, now);
          final rect = _cellRect(puzzle, index);
          if (event == null || now < event.start) {
            drawTile(canvas, index, dy);
          } else {
            final remainingFraction =
                1 - _unit((now - event.start) / SandRelease.spread);
            canvas.save();
            canvas.clipRect(
              Rect.fromLTWH(
                rect.left,
                rect.top + dy,
                rect.width,
                rect.height * remainingFraction,
              ),
            );
            drawTile(canvas, index, dy);
            canvas.restore();
          }
          continue;
        }
        final offsets = List<double>.generate(
          3,
          (g) => column.shift(puzzle, rank, now - g * 9),
        );
        final releasing = event != null && now >= event.start;
        if (!releasing && (offsets.first - offsets.last).abs() < .09) {
          drawTile(canvas, index, offsets.first);
          continue;
        }
        final rect = _cellRect(puzzle, index);
        for (var g = 0; g < n; g++) {
          if (event != null && now >= event.departure(g, n)) continue;
          final p = _grainOrigin(rect, index, g, n) + Offset(0, offsets[g % 3]);
          final group =
              board.cells[index] * _shades.length +
              (g * 7 + index * 3) % _shades.length;
          (groups[group] ??= <double>[]).addAll([p.dx, p.dy]);
        }
      }
    }
    for (final entry in groups.entries) {
      final color = Color(puzzle.palette[entry.key ~/ _shades.length]);
      canvas.drawRawPoints(
        ui.PointMode.points,
        Float32List.fromList(entry.value),
        Paint()
          ..color = _shade(color, _shades[entry.key % _shades.length])
          ..strokeCap = StrokeCap.round
          ..strokeWidth = radius * 2.1,
      );
    }
  }

  void _drawGranular(Canvas canvas, double now) {
    var before = granularPositions;
    List<int>? after;
    SandAvalanche? movingFrame;
    for (final frame in flow?.avalanches ?? const <SandAvalanche>[]) {
      if (now < frame.start) break;
      if (now >= frame.end) {
        before = frame.after;
      } else {
        before = frame.before;
        after = frame.after;
        movingFrame = frame;
        break;
      }
    }
    final image = texture;
    final transforms = _atlasTransforms;
    final rects = _atlasRects;
    var used = 0;
    final art = _artRect(puzzle);
    final w = art.width / puzzle.width, h = art.height / puzzle.height;
    final frame = movingFrame;
    final phase = frame == null
        ? 0.0
        : _unit((now - frame.start) / (frame.end - frame.start));
    final loose = <int, List<double>>{};
    Offset position(int index) => Offset(
      art.left + index % puzzle.width * w,
      art.top + index ~/ puzzle.width * h,
    );
    for (var id = 0; id < before.length; id++) {
      final from = before[id];
      if (from < 0) continue;
      final to = after == null ? from : after[id];
      var point = position(from);
      var fraction = 1.0;
      if (to >= 0 && to != from) {
        final lateral = from % puzzle.width != to % puzzle.width;
        final delay = puzzle.slowSand ? _random(id * 37 + 9) * .24 : 0.0;
        final localPhase = _unit((phase - delay) / (1 - delay));
        final speed = lateral
            ? _smooth(localPhase)
            : math.pow(localPhase, 1.12).toDouble();
        point = Offset.lerp(point, position(to), speed)!;
      } else if (to < 0) {
        final event = byIndex[id]!;
        final activeFrame = frame!;
        final move = _smooth(
          (now - activeFrame.start) /
              math.max(1.0, event.start - activeFrame.start),
        );
        point = Offset.lerp(point, position(event.origin!), move)!;
        fraction = 1 - _unit((now - event.start) / event.releaseSpread);
        if (fraction <= 0) continue;
        point += Offset(0, h * (1 - fraction));
      }
      final source = _cellRect(puzzle, id);
      if (puzzle.slowSand && to != from && phase > 0 && phase < 1) {
        final count = _grainCount(puzzle);
        final initial = position(from);
        final finish = to >= 0 ? position(to) : position(byIndex[id]!.origin!);
        final event = to < 0 ? byIndex[id]! : null;
        for (var g = 0; g < count; g++) {
          if (event != null && now >= event.departure(g, count)) continue;
          final seed = id * 311 + g * 41;
          final lag = _random(seed) * .26;
          final t = event != null
              ? _unit(
                  (now - frame!.start) /
                      math.max(1.0, event.departure(g, count) - frame.start),
                )
              : _unit((phase - lag) / (1 - lag));
          final offset = _grainOrigin(source, id, g, count) - source.topLeft;
          final center = Offset.lerp(initial, finish, _smooth(t))! + offset;
          final drift =
              math.sin(math.pi * t) * (_random(seed + 1) - .5) * w * .65;
          final group =
              puzzle.art[id] * _shades.length +
              (g * 7 + id * 3) % _shades.length;
          (loose[group] ??= <double>[]).addAll([center.dx + drift, center.dy]);
        }
        continue;
      }
      if (image != null) {
        transforms[used] = 1 / _textureScale;
        transforms[used + 1] = 0;
        transforms[used + 2] = point.dx;
        transforms[used + 3] = point.dy;
        rects[used] = source.left * _textureScale;
        rects[used + 1] = source.top * _textureScale;
        rects[used + 2] = source.right * _textureScale;
        rects[used + 3] =
            (source.top + source.height * fraction) * _textureScale;
        used += 4;
      } else {
        final tile = tiles.putIfAbsent(id, () => _grainTile(puzzle, id));
        canvas.save();
        canvas.clipRect(Rect.fromLTWH(point.dx, point.dy, w, h * fraction));
        canvas.translate(point.dx - source.left, point.dy - source.top);
        canvas.drawPicture(tile);
        canvas.restore();
      }
    }
    if (image != null && used > 0) {
      canvas.drawRawAtlas(
        image,
        Float32List.sublistView(transforms, 0, used),
        Float32List.sublistView(rects, 0, used),
        null,
        null,
        null,
        Paint()
          ..isAntiAlias = false
          ..filterQuality = ui.FilterQuality.low,
      );
    }
    for (final entry in loose.entries) {
      final color = Color(puzzle.palette[entry.key ~/ _shades.length]);
      canvas.drawRawPoints(
        ui.PointMode.points,
        Float32List.fromList(entry.value),
        Paint()
          ..color = _shade(color, _shades[entry.key % _shades.length])
          ..strokeCap = StrokeCap.round
          ..strokeWidth = .92,
      );
    }
  }

  void drawStreams(Canvas canvas, double now) {
    final plan = flow;
    if (plan == null) return;
    final n = _grainCount(puzzle);
    final radius = puzzle.naturalSand
        ? .59
        : puzzle.fineSand
        ? .22
        : (_artRect(puzzle).width / puzzle.width / 9.8)
              .clamp(.70, 1.5)
              .toDouble();
    final groups = <int, List<double>>{};
    final columnMap = {
      for (final c in moving) c.initial.first % puzzle.width: c,
    };
    for (final event in plan.releases) {
      if (now < event.start || now >= event.end) continue;
      final index = event.index;
      final rect = _cellRect(puzzle, event.origin ?? index);
      final column = puzzle.granular ? null : columnMap[index % puzzle.width]!;
      final rank = column?.remaining.indexOf(index) ?? 0;
      for (var g = 0; g < n; g++) {
        final depart = event.departure(g, n);
        final phase = (now - depart) / event.travel;
        if (phase < 0 || phase >= 1) continue;
        final seed = index * 311 + g * 19;
        final start =
            _grainOrigin(rect, index, g, n) +
            Offset(
              0,
              column?.shift(
                    puzzle,
                    rank,
                    depart - (puzzle.fullCard ? 0 : (g % 3) * 9),
                  ) ??
                  0.0,
            );
        final dest = puzzle.conveyor
            ? Offset(
                BeltGeometry.center(
                  event.slot,
                  board.beltTick * BeltGeometry.stepMs + event.arrival(g, n),
                  slow: puzzle.slowSand,
                ),
                365,
              )
            : _mouth(event.slot);
        final target =
            dest +
            Offset((_random(seed + 12) - .5) * 10, _random(seed + 2) * 4);
        final sway =
            math.sin(math.pi * phase) *
            (_random(seed + 5) - .5) *
            (puzzle.conveyor ? 1.1 : 4.0);
        final settle = puzzle.slowSand ? 0.0 : math.sin(math.pi * phase) * 6.0;
        final horizontal = _smooth((phase - .34) / .66);
        final vertical = math
            .pow(phase, puzzle.slowSand ? 1.22 : 1.82)
            .toDouble();
        final y = ui.lerpDouble(start.dy, target.dy, vertical)! - settle;
        final x = ui.lerpDouble(start.dx, target.dx, horizontal)! + sway;
        final group =
            event.bucket.color * _shades.length +
            (g * 7 + index * 3) % _shades.length;
        (groups[group] ??= <double>[]).addAll([x, y]);
      }
    }
    for (final entry in groups.entries) {
      final color = Color(puzzle.palette[entry.key ~/ _shades.length]);
      canvas.drawRawPoints(
        ui.PointMode.points,
        Float32List.fromList(entry.value),
        Paint()
          ..color = _shade(color, _shades[entry.key % _shades.length])
          ..strokeCap = StrokeCap.round
          ..strokeWidth = radius * 1.75,
      );
    }
  }
}

class _StagePainter extends CustomPainter {
  _StagePainter(this.scene, this.buckets, this.animation, this.idleBelt)
    : super(
        repaint: Listenable.merge([animation, if (idleBelt != null) idleBelt]),
      );
  final _SandScene scene;
  final List<PaintBucket?> buckets;
  final Animation<double> animation;
  final Animation<double>? idleBelt;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(
      size.width / _stageSize.width,
      size.height / _stageSize.height,
    );
    final frame = RRect.fromRectAndRadius(
      _tray.inflate(4),
      const Radius.circular(19),
    );
    canvas.drawRRect(
      frame.shift(const Offset(0, 3)),
      Paint()
        ..color = const Color(0x2a38281d)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawRRect(
      frame,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xfff1ede7), Color(0xffa69c91)],
        ).createShader(_tray),
    );
    final inside = RRect.fromRectAndRadius(
      _tray.deflate(5),
      const Radius.circular(13),
    );
    canvas.drawRRect(
      inside,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xffeeebe6), Color(0xffd5d1c9)],
        ).createShader(_tray),
    );
    final flow = scene.flow;
    final now = animation.value * (flow?.duration ?? 0);
    final conveyor = scene.puzzle.conveyor;
    final period = scene.puzzle.slowSand
        ? BeltGeometry.slowPeriodMs
        : BeltGeometry.periodMs;
    final beltTime =
        scene.board.beltTick * BeltGeometry.stepMs +
        (flow != null && (scene.puzzle.liveBelt || flow.releases.isNotEmpty)
            ? now
            : (idleBelt?.value ?? 0) * period);
    canvas.save();
    canvas.clipRRect(inside);
    final background = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = .7;
    canvas.drawRawPoints(
      ui.PointMode.points,
      _trayGrainsDark,
      background..color = const Color(0x217c6649),
    );
    canvas.drawRawPoints(
      ui.PointMode.points,
      _trayGrainsLight,
      background..color = const Color(0x45ffffff),
    );
    scene.drawSand(canvas, now);
    canvas.restore();
    final platform = RRect.fromRectAndRadius(
      const Rect.fromLTWH(8, 358, 344, 39),
      const Radius.circular(12),
    );
    canvas.drawRRect(platform, Paint()..color = const Color(0xffa8aebc));
    canvas.drawRRect(
      platform.deflate(2),
      Paint()..color = const Color(0xffe0e3eb),
    );
    canvas.save();
    canvas.clipRRect(platform.deflate(4));
    final belt = Paint()
      ..color = const Color(0x22818a9f)
      ..strokeWidth = 2;
    for (var x = -30.0; x < 390; x += 18) {
      final offset = conveyor
          ? (-beltTime * BeltGeometry.width / period) % 18
          : flow == null
          ? 0.0
          : now / 22 % 18;
      canvas.drawLine(
        Offset(x + offset, 361),
        Offset(x + offset - 14, 391),
        belt,
      );
    }
    canvas.restore();
    canvas.save();
    canvas.clipRect(const Rect.fromLTWH(0, 352, 360, 50));
    for (var slot = 0; slot < buckets.length; slot++) {
      final bucket = buckets[slot];
      if (conveyor && slot >= scene.board.slotCapacity) continue;
      final x = conveyor
          ? BeltGeometry.center(slot, beltTime, slow: scene.puzzle.slowSand)
          : _slotCenter(slot).dx;
      final positions = <double>[
        x,
        if (conveyor && x < 20) x + 360,
        if (conveyor && x > 340) x - 360,
      ];
      for (final dx in positions) {
        final center = Offset(dx, 376);
        final well = Rect.fromCenter(
          center: center + const Offset(0, 1),
          width: _slotWidth,
          height: 35,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(well, const Radius.circular(8)),
          Paint()..color = const Color(0xfff1f2f7),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(well.deflate(1.4), const Radius.circular(7)),
          Paint()
            ..color = const Color(0xffc7cbd6)
            ..style = PaintingStyle.stroke
            ..strokeWidth = .8,
        );
        if (bucket == null) {
          if (slot >= scene.board.slotCapacity) {
            final lock = Paint()
              ..color = const Color(0xffa2a9b9)
              ..strokeWidth = 1.3
              ..style = PaintingStyle.stroke;
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromCenter(
                  center: center + const Offset(0, 3),
                  width: 9,
                  height: 7,
                ),
                const Radius.circular(2),
              ),
              lock,
            );
            canvas.drawArc(
              Rect.fromCenter(
                center: center + const Offset(0, -2),
                width: 7,
                height: 8,
              ),
              math.pi,
              math.pi,
              false,
              lock,
            );
            continue;
          }
          final p = Paint()
            ..color = const Color(0xffa2a9b9)
            ..strokeWidth = 1.4
            ..strokeCap = StrokeCap.round;
          canvas.drawLine(
            center + const Offset(-4, 4),
            center + const Offset(4, 4),
            p,
          );
          canvas.drawLine(center, center + const Offset(0, 8), p);
          continue;
        }
        final color = Color(scene.puzzle.palette[bucket.color]);
        final count = _grainCount(scene.puzzle);
        final arrived = flow?.arrivedFor(bucket.id, now, count) ?? 0.0;
        final recent =
            arrived - (flow?.arrivedFor(bucket.id, now - 55, count) ?? 0.0);
        final amount = (bucket.filled + arrived)
            .clamp(0.0, bucket.capacity.toDouble())
            .toDouble();
        final end = flow?.finishedAt[bucket.id];
        final exit = end == null
            ? 0.0
            : _unit((now - end) / (scene.puzzle.liveBelt ? 50 : 165));
        if (exit >= 1) continue;
        final entry = !conveyor && flow?.entrySlot == slot
            ? _smooth(now / 105)
            : 1.0;
        final lift = 14 * (1 - entry) - 18 * exit * exit;
        final scale =
            (.77 + .23 * entry) * (1 + .09 * math.sin(exit * math.pi));
        canvas.save();
        canvas.translate(center.dx + 5 * exit, center.dy + lift - 3.5);
        canvas.scale(scale);
        canvas.translate(-_bucketSize.width / 2, -_bucketSize.height / 2);
        if (exit > 0) {
          canvas.saveLayer(
            Offset.zero & _bucketSize,
            Paint()..color = Colors.white.withValues(alpha: 1 - exit),
          );
        }
        paintSandBucket(
          canvas,
          _bucketSize,
          color,
          amount / bucket.target,
          activity: _unit(recent / 3),
        );
        if (exit > 0) canvas.restore();
        canvas.restore();
        if (exit < .5) {
          _drawText(
            canvas,
            scene.puzzle.liveBelt
                ? '${(amount * 100 / bucket.target).floor().clamp(0, 100)}%'
                : '${(amount + .00001).floor()}/${bucket.capacity}',
            center + const Offset(0, 14),
            bucket.capacity >= 1000 ? 6.0 : 7.5,
            const Color(0xff55473c),
          );
        }
        if (exit > 0) {
          for (var i = 0; i < 8; i++) {
            final a = i * math.pi / 4;
            final pos =
                center + Offset(math.cos(a), math.sin(a)) * (10 + 14 * exit);
            canvas.drawCircle(
              pos,
              1.8 * (1 - exit),
              Paint()..color = _shade(color, .30).withValues(alpha: 1 - exit),
            );
          }
        }
      }
    }
    canvas.restore();
    scene.drawStreams(canvas, now);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _StagePainter oldDelegate) => true;
}

void _drawText(
  Canvas canvas,
  String text,
  Offset center,
  double size,
  Color color,
) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        color: color,
        fontSize: size,
        fontWeight: FontWeight.w800,
      ),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout(maxWidth: _slotWidth - 2);
  painter.paint(canvas, center - Offset(painter.width / 2, painter.height / 2));
  painter.dispose();
}

void paintSandBucket(
  Canvas canvas,
  Size size,
  Color color,
  double fill, {
  double activity = 0,
}) {
  final w = size.width, h = size.height;
  final rim = Rect.fromLTWH(w * .12, h * .10, w * .76, h * .26);
  final body = Path()
    ..moveTo(w * .12, h * .23)
    ..lineTo(w * .23, h * .82)
    ..quadraticBezierTo(w * .5, h * .98, w * .77, h * .82)
    ..lineTo(w * .88, h * .23)
    ..quadraticBezierTo(w * .5, h * .40, w * .12, h * .23)
    ..close();
  canvas.drawOval(
    Rect.fromLTWH(w * .20, h * .83, w * .60, h * .12),
    Paint()
      ..color = const Color(0x2f423124)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
  );
  final handle = Path()
    ..moveTo(w * .15, h * .25)
    ..cubicTo(w * .02, -h * .17, w * .98, -h * .17, w * .85, h * .25);
  canvas.drawPath(
    handle,
    Paint()
      ..color = const Color(0xff8e857a)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * .031
      ..strokeCap = StrokeCap.round,
  );
  canvas.drawOval(rim, Paint()..color = _shade(color, -.25));
  canvas.drawOval(
    rim.deflate(w * .038),
    Paint()
      ..shader = LinearGradient(
        colors: [_shade(color, -.35), _shade(color, .48)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(rim),
  );
  canvas.drawPath(
    body,
    Paint()
      ..shader = LinearGradient(
        colors: [_shade(color, .12), _shade(color, .32), _shade(color, -.13)],
        stops: const [0, .44, 1],
      ).createShader(Offset.zero & size),
  );
  canvas.save();
  canvas.clipPath(body);
  if (fill > 0) {
    final level = h * (.86 - .55 * _unit(fill));
    final mound = h * (.025 + .012 * activity);
    final sand = Path()
      ..moveTo(0, level + mound)
      ..quadraticBezierTo(w * .32, level - mound * 2, w * .49, level - mound)
      ..quadraticBezierTo(w * .72, level + mound * .25, w, level + mound)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      sand,
      Paint()
        ..shader = LinearGradient(
          colors: [_shade(color, .23), color, _shade(color, -.25)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTWH(0, level, w, math.max(1.0, h - level))),
    );
    canvas.save();
    canvas.clipPath(sand);
    final grain = Paint();
    for (var i = 0; i < 140; i++) {
      final x = w * (.14 + _random(i * 19 + 1) * .72);
      final y = level - mound + _random(i * 23 + 11) * (h - level + mound);
      grain.color = _shade(color, (_random(i * 17 + 73) - .45) * .75);
      canvas.drawCircle(
        Offset(x, y),
        w * (.007 + .009 * _random(i * 7 + 9)),
        grain,
      );
    }
    canvas.restore();
    canvas.drawPath(
      Path()
        ..moveTo(0, level + mound)
        ..quadraticBezierTo(w * .32, level - mound * 2, w * .49, level - mound)
        ..quadraticBezierTo(w * .72, level + mound * .25, w, level + mound),
      Paint()
        ..color = _shade(color, .36)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * .014,
    );
  }
  canvas.drawPath(
    body,
    Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.white.withValues(alpha: .16),
          Colors.white.withValues(alpha: .03),
          _shade(color, -.26).withValues(alpha: .16),
        ],
        stops: const [0, .40, 1],
      ).createShader(Offset.zero & size),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(w * .26, h * .42, w * .065, h * .29),
      Radius.circular(w * .025),
    ),
    Paint()..color = Colors.white.withValues(alpha: .40),
  );
  canvas.restore();
  canvas.drawPath(
    body,
    Paint()
      ..color = _shade(color, -.09)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * .018,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(w * .34, h * .42, w * .32, h * .10),
      Radius.circular(w * .02),
    ),
    Paint()..color = color,
  );
  if (fill > .87) {
    final top = Rect.fromCenter(
      center: Offset(w * .5, h * .23),
      width: w * .65,
      height: h * .17,
    );
    canvas.drawOval(top, Paint()..color = _shade(color, .12));
    for (var i = 0; i < 55; i++) {
      final a = _random(i * 29 + 53) * math.pi * 2,
          r = math.sqrt(_random(i * 37 + 17));
      canvas.drawCircle(
        top.center +
            Offset(
              math.cos(a) * top.width / 2 * r,
              math.sin(a) * top.height / 2 * r,
            ),
        w * .009,
        Paint()..color = _shade(color, (_random(i * 73 + 2) - .45) * .6),
      );
    }
  }
  canvas.drawOval(
    rim,
    Paint()
      ..color = _shade(color, .18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * .033,
  );
  canvas.drawArc(
    rim,
    .10,
    math.pi - .20,
    false,
    Paint()
      ..color = _shade(color, .23)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * .023,
  );
  for (final x in [.15, .85]) {
    canvas.drawCircle(
      Offset(w * x, h * .26),
      w * .024,
      Paint()..color = _shade(color, -.2),
    );
  }
}

class SandBucketIcon extends CustomPainter {
  const SandBucketIcon(this.color, this.fill);
  final Color color;
  final double fill;
  @override
  void paint(Canvas canvas, Size size) =>
      paintSandBucket(canvas, size, color, fill);
  @override
  bool shouldRepaint(covariant SandBucketIcon oldDelegate) =>
      color != oldDelegate.color || fill != oldDelegate.fill;
}
