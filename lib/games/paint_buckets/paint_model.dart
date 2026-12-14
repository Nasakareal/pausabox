import 'dart:math';
import 'sand_artwork.dart';
import 'sand_physics.dart';
import 'belt_geometry.dart';

class _PaintRandom {
  _PaintRandom(int seed) : _state = seed % 2147483646 + 1;
  int _state;
  int nextInt(int max) {
    _state = (_state * 48271) % 2147483647;
    return _state % max;
  }
}

int? _firstMatching(List<int> indices, List<int> cells, int color) {
  for (final i in indices) {
    if (cells[i] == color) return i;
  }
  return null;
}

List<int> _heads(List<int> cells, int width, int height) {
  final result = List<int>.filled(width, -1);
  for (var c = 0; c < width; c++) {
    for (var r = height - 1; r >= 0; r--) {
      final index = r * width + c;
      if (cells[index] >= 0) {
        result[c] = index;
        break;
      }
    }
  }
  return result;
}

int _nextAbove(List<int> cells, int width, int index) {
  for (var i = index - width; i >= 0; i -= width) {
    if (cells[i] >= 0) return i;
  }
  return -1;
}

int? _matchHead(
  List<int> heads,
  List<int> cells,
  int color, {
  bool levelFirst = false,
}) {
  int? best;
  for (final index in heads) {
    if (index >= 0 && cells[index] == color) {
      if (!levelFirst) return index;
      if (best == null || index > best) best = index;
    }
  }
  return best;
}

class PaintBucket {
  const PaintBucket(
    this.id,
    this.color,
    this.capacity, [
    this.filled = 0,
    this.quota,
  ]);
  final int id, color, capacity, filled;
  final int? quota;
  int get target => quota ?? capacity;
  bool get full => filled >= target;
  PaintBucket addDrop() => addGrains(1);
  PaintBucket addGrains(int count) =>
      PaintBucket(id, color, capacity, filled + count, quota);
}

class PaintPuzzle {
  PaintPuzzle._(
    this.level,
    this.width,
    this.height,
    this.colorCount,
    this.art,
    this.lanes,
    this.solution,
    this.palette,
    this.title,
    this.version,
  ) : total = art.where((c) => c >= 0).length;
  final int level, width, height, colorCount;
  final List<int> art;
  final List<List<PaintBucket>> lanes;
  final List<int> solution;
  final List<int> palette;
  final String title;
  final int version;
  bool get legacy => version == 1;
  bool get fullCard => version >= 3;
  bool get granular => version >= 6;
  bool get fineSand => version >= 7;
  int get visualGrains => naturalSand
      ? 3
      : fineSand
      ? 8
      : legacy
      ? 40
      : 22;
  bool get conveyor => version >= 8;
  bool get liveBelt => version >= 9;
  bool get slowSand => version >= 10;
  bool get naturalSand => version >= 12;
  static const latestVersion = 12;
  static const uniformCapacity = 2592;
  final int total;
  static const legacyPalette = [
    0xffed6577,
    0xff4fb4b0,
    0xfff4bb4e,
    0xff7c79dc,
    0xff74b95e,
    0xffe58e49,
  ];

  static PaintPuzzle _generateFour(int level) {
    final previous = _generateArt(level, fullCard: true);
    final ordered = previous.lanes.expand((lane) => lane).toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    final random = _PaintRandom(81721 + level * 3923);
    final lanes = List.generate(4, (_) => <PaintBucket>[]);
    final solution = <int>[];
    final order = [0, 1, 2, 3];
    for (var i = 0; i < ordered.length; i++) {
      if (i % 4 == 0) {
        for (var j = order.length - 1; j > 0; j--) {
          final k = random.nextInt(j + 1);
          final temp = order[j];
          order[j] = order[k];
          order[k] = temp;
        }
      }
      final lane = order[i % 4];
      lanes[lane].add(ordered[i]);
      solution.add(lane);
    }
    return PaintPuzzle._(
      level,
      previous.width,
      previous.height,
      previous.colorCount,
      previous.art,
      List<List<PaintBucket>>.unmodifiable(
        lanes.map((lane) => List<PaintBucket>.unmodifiable(lane)),
      ),
      List<int>.unmodifiable(solution),
      previous.palette,
      previous.title,
      4,
    );
  }

  static PaintPuzzle _generateBalanced(int level) {
    final base = _generateArt(level, fullCard: true);
    final random = _PaintRandom(19731 + level * 4129);
    final remaining = List<int>.of(base.art);
    final lanes = List.generate(4, (_) => <PaintBucket>[]);
    final solution = <int>[];
    final target = level <= 8
        ? 240
        : level <= 24
        ? 220
        : max(150, 220 - (level - 25) ~/ 8);
    var left = base.total;
    while (left > 0) {
      final counts = _accessibleCounts(remaining, base.width, base.height);
      final colors = counts.keys.toList()
        ..sort((a, b) {
          final byCount = counts[b]!.compareTo(counts[a]!);
          return byCount == 0 ? a.compareTo(b) : byCount;
        });
      final color = colors.first;
      final available = counts[color]!;
      final quantity = min(available, target * 4);
      final parts = min(4, max(1, (quantity / target).ceil()));
      final order = [0, 1, 2, 3];
      final rotation = random.nextInt(4);
      final preferred = List<int>.generate(4, (i) => (i + rotation) % 4);
      order.sort((a, b) {
        final byLength = lanes[a].length.compareTo(lanes[b].length);
        return byLength == 0
            ? preferred.indexOf(a).compareTo(preferred.indexOf(b))
            : byLength;
      });
      final heads = _heads(remaining, base.width, base.height);
      for (var i = 0; i < parts; i++) {
        final capacity = quantity ~/ parts + (i < quantity % parts ? 1 : 0);
        final lane = order[i];
        lanes[lane].add(PaintBucket(solution.length, color, capacity));
        solution.add(lane);
        for (var j = 0; j < capacity; j++) {
          final index = _matchHead(heads, remaining, color, levelFirst: true)!;
          remaining[index] = -1;
          heads[index % base.width] = _nextAbove(remaining, base.width, index);
        }
        left -= capacity;
      }
    }
    return PaintPuzzle._(
      level,
      base.width,
      base.height,
      base.colorCount,
      base.art,
      List<List<PaintBucket>>.unmodifiable(
        lanes.map((lane) => List<PaintBucket>.unmodifiable(lane)),
      ),
      List<int>.unmodifiable(solution),
      base.palette,
      base.title,
      5,
    );
  }

  static PaintPuzzle _generateUniformV9(int level) {
    final previous = _generateGranular(level, fine: true, conveyor: true);
    final totals = List<int>.filled(previous.colorCount, 0);
    for (final color in previous.art) {
      if (color >= 0) totals[color]++;
    }
    final parts = totals.map((n) => (n + 1152 - 1) ~/ 1152).toList();
    final assigned = List<int>.filled(previous.colorCount, 0);
    final extracted = List<int>.filled(previous.colorCount, 0);
    final issued = List<int>.filled(previous.colorCount, 0);
    final lanes = List.generate(4, (_) => <PaintBucket>[]);
    final solution = <int>[];
    final random = _PaintRandom(38917 + level * 4129);
    final order = [0, 1, 2, 3];
    final old = previous.lanes.expand((lane) => lane).toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    for (final fragment in old) {
      final color = fragment.color;
      extracted[color] += fragment.target;
      while (assigned[color] < extracted[color]) {
        final n = parts[color];
        final quota =
            totals[color] ~/ n + (issued[color] < totals[color] % n ? 1 : 0);
        issued[color]++;
        assigned[color] += quota;
        if (solution.length % 4 == 0) {
          for (var j = 3; j > 0; j--) {
            final k = random.nextInt(j + 1);
            final temp = order[j];
            order[j] = order[k];
            order[k] = temp;
          }
        }
        final lane = order[solution.length % 4];
        lanes[lane].add(PaintBucket(solution.length, color, 1152, 0, quota));
        solution.add(lane);
      }
    }
    return PaintPuzzle._(
      level,
      previous.width,
      previous.height,
      previous.colorCount,
      previous.art,
      List<List<PaintBucket>>.unmodifiable(
        lanes.map((lane) => List<PaintBucket>.unmodifiable(lane)),
      ),
      List<int>.unmodifiable(solution),
      SandArtwork.vividPalette(level, previous.palette),
      previous.title,
      9,
    );
  }

  static PaintPuzzle generate(int level) {
    final base = _generateArt(level, fullCard: true);
    final width = base.width * 3, height = base.height * 3;
    final art = _fineArtwork(base, scale: 3);
    final pile = SandPile(art, width, height, diagonal: true);
    final lanes = List.generate(3, (_) => <PaintBucket>[]);
    final solution = <int>[];
    final random = _PaintRandom(38917 + level * 4129);
    final order = [0, 1, 2];
    var left = art.where((c) => c >= 0).length;
    var tick = 0;
    while (left > 0) {
      final counts = pile.accessibleCounts;
      final colors = counts.keys.toList()
        ..sort((a, b) {
          final count = counts[b]!.compareTo(counts[a]!);
          return count == 0 ? a.compareTo(b) : count;
        });
      final color = colors.first;
      var quantity = 0, elapsed = 0;
      while (quantity < uniformCapacity && pile.canTake(color)) {
        final (first, last) = BeltGeometry.columns(
          0,
          tick + elapsed,
          width,
          slow: true,
        );
        for (
          var n = 0;
          n < BeltGeometry.slowBatch && quantity < uniformCapacity;
          n++
        ) {
          if (pile.take(color, first: first, last: last) == null) break;
          quantity++;
        }
        elapsed++;
      }
      if (quantity == 0) throw StateError('Arena inaccesible');
      tick = (tick + elapsed) % BeltGeometry.slowSteps;
      if (solution.length % 3 == 0) {
        for (var j = 2; j > 0; j--) {
          final k = random.nextInt(j + 1);
          final temp = order[j];
          order[j] = order[k];
          order[k] = temp;
        }
      }
      final lane = order[solution.length % 3];
      lanes[lane].add(
        PaintBucket(solution.length, color, uniformCapacity, 0, quantity),
      );
      solution.add(lane);
      left -= quantity;
    }
    return PaintPuzzle._(
      level,
      width,
      height,
      base.colorCount,
      art,
      List<List<PaintBucket>>.unmodifiable(
        lanes.map((lane) => List<PaintBucket>.unmodifiable(lane)),
      ),
      List<int>.unmodifiable(solution),
      SandArtwork.vividPalette(level, base.palette),
      base.title,
      latestVersion,
    );
  }

  static List<int> _fineArtwork(PaintPuzzle base, {int scale = 2}) {
    final width = base.width, height = base.height;
    final scaledWidth = width * scale;
    final art = List<int>.filled(scaledWidth * height * scale, 0);
    int at(int x, int y) =>
        base.art[y.clamp(0, height - 1).toInt() * width +
            x.clamp(0, width - 1).toInt()];
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final center = at(x, y), top = at(x, y - 1), bottom = at(x, y + 1);
        final left = at(x - 1, y), right = at(x + 1, y);
        for (var sy = 0; sy < scale; sy++) {
          for (var sx = 0; sx < scale; sx++) {
            var color = center;
            if (top != bottom && left != right) {
              if (sx == 0 && sy == 0 && left == top) color = left;
              if (sx == scale - 1 && sy == 0 && right == top) color = right;
              if (sx == 0 && sy == scale - 1 && left == bottom) color = left;
              if (sx == scale - 1 && sy == scale - 1 && right == bottom) {
                color = right;
              }
            }
            art[(y * scale + sy) * scaledWidth + x * scale + sx] = color;
          }
        }
      }
    }
    return List<int>.unmodifiable(art);
  }

  static PaintPuzzle _generateGranular(
    int level, {
    required bool fine,
    bool conveyor = false,
  }) {
    final base = _generateArt(level, fullCard: true);
    final width = fine ? base.width * 2 : base.width;
    final height = fine ? base.height * 2 : base.height;
    final art = fine ? _fineArtwork(base) : base.art;
    final pile = SandPile(art, width, height);
    final random = _PaintRandom(29731 + level * 4129);
    final lanes = List.generate(4, (_) => <PaintBucket>[]);
    final solution = <int>[];
    final target = level <= 8
        ? 230
        : level <= 24
        ? 205
        : max(150, 205 - (level - 25) ~/ 8);
    final order = [0, 1, 2, 3];
    var left = art.length;
    var tick = 0;
    while (left > 0) {
      final counts = pile.accessibleCounts;
      final colors = counts.keys.toList()
        ..sort((a, b) {
          final byCount = counts[b]!.compareTo(counts[a]!);
          return byCount == 0 ? a.compareTo(b) : byCount;
        });
      final color = colors.first;
      var quantity = 0;
      final goal = (target + random.nextInt(31)) * (fine ? 4 : 1);
      if (conveyor) {
        var elapsed = 0;
        while (quantity < goal && pile.canTake(color)) {
          final (first, last) = BeltGeometry.columns(0, tick + elapsed, width);
          for (var n = 0; n < BeltGeometry.batch && quantity < goal; n++) {
            if (pile.take(color, first: first, last: last) == null) break;
            quantity++;
          }
          elapsed++;
        }
        tick = (tick + elapsed + 3) % BeltGeometry.steps;
      } else {
        while (quantity < goal && pile.take(color) != null) {
          quantity++;
        }
      }
      if (quantity == 0) throw StateError('Arena inaccesible');
      if (solution.length % 4 == 0) {
        for (var j = 3; j > 0; j--) {
          final k = random.nextInt(j + 1);
          final temp = order[j];
          order[j] = order[k];
          order[k] = temp;
        }
      }
      final lane = order[solution.length % 4];
      lanes[lane].add(PaintBucket(solution.length, color, quantity));
      solution.add(lane);
      left -= quantity;
    }
    return PaintPuzzle._(
      level,
      width,
      height,
      base.colorCount,
      art,
      List<List<PaintBucket>>.unmodifiable(
        lanes.map((lane) => List<PaintBucket>.unmodifiable(lane)),
      ),
      List<int>.unmodifiable(solution),
      base.palette,
      base.title,
      conveyor
          ? 8
          : fine
          ? 7
          : 6,
    );
  }

  static Map<int, int> _accessibleCounts(
    List<int> cells,
    int width,
    int height,
  ) {
    final counts = <int, int>{};
    for (final head in _heads(cells, width, height)) {
      if (head < 0) continue;
      final color = cells[head];
      for (
        var index = head;
        index >= 0 && cells[index] == color;
        index -= width
      ) {
        counts[color] = (counts[color] ?? 0) + 1;
      }
    }
    return counts;
  }

  static PaintPuzzle generateSilhouette(int level) =>
      _generateArt(level, fullCard: false);
  static PaintPuzzle forVersion(int level, int version) => version == 1
      ? generateLegacy(level)
      : version == 2
      ? generateSilhouette(level)
      : version == 3
      ? _generateArt(level, fullCard: true)
      : version == 4
      ? _generateFour(level)
      : version == 5
      ? _generateBalanced(level)
      : version == 6
      ? _generateGranular(level, fine: false)
      : version == 7
      ? _generateGranular(level, fine: true)
      : version == 8
      ? _generateGranular(level, fine: true, conveyor: true)
      : version == 9
      ? _generateUniformV9(level)
      : generate(level);

  static const _backgrounds = [
    0xffefd6b9,
    0xff9dbfbb,
    0xffb9d3ce,
    0xffa8ced8,
    0xff689eaa,
    0xffa8cbc4,
    0xffbdd3c0,
    0xffe5bf9c,
    0xffa6c8d7,
    0xffedcfa5,
    0xff344a70,
    0xffa7bd9a,
  ];

  static PaintPuzzle _generateArt(int level, {required bool fullCard}) {
    if (level < 1) throw ArgumentError.value(level);
    final random = _PaintRandom(10971 + level * 7489);
    final artwork = SandArtwork.all[(level - 1) % SandArtwork.all.length];
    final cycle = (level - 1) ~/ SandArtwork.all.length;
    final width = SandArtwork.size, height = SandArtwork.size;
    final palette = fullCard
        ? List<int>.unmodifiable([
            ...artwork.palette,
            _backgrounds[(level - 1) % _backgrounds.length],
          ])
        : artwork.palette;
    final colors = palette.length;
    final art = <int>[];
    for (var r = 0; r < height; r++) {
      for (var c = 0; c < width; c++) {
        final col = cycle.isOdd ? width - 1 - c : c;
        final value = artwork.rows[r][col];
        art.add(value == '.' ? (fullCard ? colors - 1 : -1) : int.parse(value));
      }
    }
    final remaining = List<int>.of(art);
    final heads = _heads(remaining, width, height);
    var left = art.where((v) => v >= 0).length;
    final lanes = List.generate(3, (_) => <PaintBucket>[]);
    final solution = <int>[];
    while (left > 0) {
      final counts = <int, int>{};
      for (final index in heads) {
        if (index < 0) continue;
        final color = remaining[index];
        counts[color] = (counts[color] ?? 0) + 1;
      }
      var candidates = counts.keys.toList();
      if (fullCard) {
        final potential = <int, int>{};
        for (final head in heads) {
          if (head < 0) continue;
          final color = remaining[head];
          for (
            var index = head;
            index >= 0 && remaining[index] == color;
            index -= width
          ) {
            potential[color] = (potential[color] ?? 0) + 1;
          }
        }
        final best = potential.values.reduce((a, b) => a > b ? a : b);
        candidates = candidates
            .where((color) => potential[color]! >= min(65, best))
            .toList();
        for (final color in candidates) {
          counts[color] = potential[color]!;
        }
      }
      final weights = candidates.map((c) => (counts[c] ?? 1) + 2).toList();
      var roll = random.nextInt(weights.fold<int>(0, (a, b) => a + b));
      var chosen = 0;
      while (roll >= weights[chosen]) {
        roll -= weights[chosen];
        chosen++;
      }
      final color = candidates[chosen];
      final target = fullCard
          ? max(110, 240 - min(110, cycle * 10)) + random.nextInt(55)
          : (max(14, 30 - min(16, cycle * 2)) + random.nextInt(15)) * 2;
      var count = 0;
      while (count < target) {
        final next = _matchHead(heads, remaining, color, levelFirst: fullCard);
        if (next == null) break;
        remaining[next] = -1;
        heads[next % width] = _nextAbove(remaining, width, next);
        count++;
      }
      left -= count;
      final lane = random.nextInt(lanes.length);
      lanes[lane].add(PaintBucket(solution.length, color, count));
      solution.add(lane);
    }
    return PaintPuzzle._(
      level,
      width,
      height,
      colors,
      List<int>.unmodifiable(art),
      List<List<PaintBucket>>.unmodifiable(
        lanes.map((lane) => List<PaintBucket>.unmodifiable(lane)),
      ),
      List<int>.unmodifiable(solution),
      palette,
      artwork.name,
      fullCard ? 3 : 2,
    );
  }

  static PaintPuzzle generateLegacy(int level) {
    if (level < 1) throw ArgumentError.value(level);
    final random = _PaintRandom(10971 + level * 7489);
    final width = min(12, 6 + (level - 1) ~/ 3);
    final height = min(14, 7 + (level - 1) ~/ 3);
    final colors = min(6, 3 + (level - 1) ~/ 5);
    final rotation = random.nextInt(colors);
    final art = <int>[];
    for (var r = 0; r < height; r++) {
      for (var c = 0; c < width; c++) {
        final x = (c + .5) / width * 2 - 1;
        final y = (r + .5) / height * 2 - 1;
        final ax = x.abs(), ay = y.abs();
        final int pattern;
        switch ((level - 1) % 7) {
          case 0:
            pattern = ax + ay < .87
                ? 1
                : ay < .16 || ax < .16
                ? 2
                : 0;
            break;
          case 1:
            pattern = y < -.2
                ? (ax < .33 && y > -.8 ? 2 : 0)
                : y < .55 - ax * .75
                ? 1
                : 2;
            break;
          case 2:
            pattern = x * x + y * y < .26
                ? 2
                : x * x + y * y < .65
                ? 1
                : 0;
            break;
          case 3:
            pattern = ((c + r) ~/ 2) % colors;
            break;
          case 4:
            pattern = ax < .22 || ay < .22 ? 2 : (x * y > 0 ? 1 : 0);
            break;
          case 5:
            pattern = (ax + ay < 1.0 && y > -.63) ? (y < 0 ? 1 : 2) : 0;
            break;
          default:
            pattern = (r ~/ 2 + c ~/ 3) % colors;
            break;
        }
        final accent = colors > 3 && (r + 2 * c + level) % 11 == 0;
        art.add(
          (accent ? 3 + random.nextInt(colors - 3) : pattern + rotation) %
              colors,
        );
      }
    }
    final remaining = List<int>.of(art);
    final lanes = List.generate(3, (_) => <PaintBucket>[]);
    final solution = <int>[];
    while (remaining.any((v) => v >= 0)) {
      final exposed = frontier(remaining, width, height);
      final candidates = exposed.map((i) => remaining[i]).toSet().toList();
      final color = candidates[random.nextInt(candidates.length)];
      final target = 3 + random.nextInt(4);
      var count = 0;
      while (count < target) {
        final next = _firstMatching(
          frontier(remaining, width, height),
          remaining,
          color,
        );
        if (next == null) break;
        remaining[next] = -1;
        count++;
      }
      final lane = random.nextInt(lanes.length);
      lanes[lane].add(PaintBucket(solution.length, color, count));
      solution.add(lane);
    }
    return PaintPuzzle._(
      level,
      width,
      height,
      colors,
      List<int>.unmodifiable(art),
      List<List<PaintBucket>>.unmodifiable(
        lanes.map((lane) => List<PaintBucket>.unmodifiable(lane)),
      ),
      List<int>.unmodifiable(solution),
      legacyPalette,
      'Pintura clásica',
      1,
    );
  }

  static List<int> frontier(List<int> cells, int width, int height) {
    final result = <int>[];
    for (var c = 0; c < width; c++) {
      for (var r = height - 1; r >= 0; r--) {
        final i = r * width + c;
        if (cells[i] >= 0) {
          result.add(i);
          break;
        }
      }
    }
    return result;
  }
}

class PaintDrain {
  PaintDrain(this.bucket, Iterable<int> indices)
    : indices = List<int>.unmodifiable(indices),
      origins = List<int>.unmodifiable(indices),
      _sourcePile = null,
      _resultPile = null;
  PaintDrain._granular(
    this.bucket,
    List<SandGrain> grains,
    this._sourcePile,
    this._resultPile,
  ) : indices = List<int>.unmodifiable(grains.map((g) => g.id)),
      origins = List<int>.unmodifiable(grains.map((g) => g.origin));
  final PaintBucket bucket;
  final List<int> indices, origins;
  final SandPile? _sourcePile, _resultPile;
  bool get full => bucket.filled + indices.length == bucket.target;
}

class PaintBoard {
  PaintBoard(this.puzzle, {int extraSlots = 0})
    : extraSlots = extraSlots.clamp(0, maxExtraSlots).toInt(),
      cells = List.of(puzzle.art),
      lanes = puzzle.lanes.map((lane) => List<PaintBucket>.of(lane)).toList() {
    if (puzzle.granular) {
      _pile = SandPile(
        puzzle.art,
        puzzle.width,
        puzzle.height,
        diagonal: puzzle.naturalSand,
      );
    }
  }
  static const slots = 3;
  static const maxExtraSlots = 6;
  static const maxSlots = slots + maxExtraSlots;
  int extraSlots;
  int get slotCapacity => slots + extraSlots;
  bool get canUnlockSlot =>
      !won &&
      extraSlots < maxExtraSlots &&
      lanes.any((lane) => lane.isNotEmpty);
  bool unlockSlot() {
    if (!canUnlockSlot) return false;
    extraSlots++;
    return true;
  }

  final PaintPuzzle puzzle;
  final List<int> cells;
  SandPile? _pile;
  List<int> get grainPositions => _pile!.positions;
  List<int> get sandHeights => _pile!.heights;
  final List<List<PaintBucket>> lanes;
  final List<PaintBucket> active = [];
  final List<PaintBucket> parked = [];
  int liveTick = 0;
  final List<int> choices = [];
  int beltTick = 0;
  final Map<int, int> beltSlots = {};
  int get remaining => cells.where((c) => c >= 0).length;
  int get collected => puzzle.total - remaining;
  bool get won =>
      remaining == 0 &&
      active.isEmpty &&
      parked.isEmpty &&
      lanes.every((lane) => lane.isEmpty);
  bool get stuck =>
      !won &&
      (puzzle.liveBelt
          ? active.length >= slotCapacity && !canSweepLive
          : active.length >= slotCapacity ||
                lanes.every((lane) => lane.isEmpty));
  bool get canSweepLive => active.any((b) => _pile!.canTake(b.color));
  static const liveChunk = 4;
  int get liveSteps => puzzle.slowSand ? 1 : liveChunk;
  bool get hasUnadvancedSelection =>
      puzzle.liveBelt &&
      choices.isNotEmpty &&
      choices.last <= -2 &&
      (-choices.last - 2) ~/ 28 == liveTick;

  void prepareLiveBelt() {
    if (!puzzle.liveBelt || puzzle.slowSand) return;
    final pile = _pile!;
    if (active.isNotEmpty && !canSweepLive) {
      parked.addAll(active);
      active.clear();
      beltSlots.clear();
    }
    while (active.length < slotCapacity) {
      final index = parked.indexWhere((b) => pile.canTake(b.color));
      if (index < 0) break;
      final bucket = parked.removeAt(index);
      active.add(bucket);
      beltSlots[bucket.id] = List<int>.generate(
        slotCapacity,
        (i) => i,
      ).firstWhere((i) => !beltSlots.containsValue(i));
    }
  }

  List<int> get exposed =>
      PaintPuzzle.frontier(cells, puzzle.width, puzzle.height);

  int sweepBelt({
    void Function(
      int step,
      PaintBucket bucket,
      int slot,
      List<SandGrain> grains,
    )?
    onDrain,
    void Function(int step, List<int> before, List<int> after)? onFrame,
    int? maxSteps,
  }) {
    final pile = _pile!;
    final slots = Map<int, int>.of(beltSlots);
    var elapsed = 0;
    while (maxSteps == null
        ? active.any((b) => pile.canTake(b.color))
        : elapsed < maxSteps) {
      List<int>? before;
      for (final bucket in List<PaintBucket>.of(active)) {
        final slot = slots[bucket.id]!;
        final (first, last) = BeltGeometry.columns(
          slot,
          beltTick + elapsed,
          puzzle.width,
          slow: puzzle.slowSand,
        );
        if (!pile.canTake(bucket.color, first: first, last: last)) continue;
        final grains = <SandGrain>[];
        if (onFrame != null) before ??= pile.positions;
        while (grains.length <
                (puzzle.slowSand
                    ? BeltGeometry.slowBatch
                    : BeltGeometry.batch) &&
            bucket.filled + grains.length < bucket.target) {
          final grain = pile.take(bucket.color, first: first, last: last);
          if (grain == null) break;
          grains.add(grain);
        }
        if (grains.isEmpty) continue;
        final index = active.indexWhere((b) => b.id == bucket.id);
        final updated = bucket.addGrains(grains.length);
        if (updated.full) {
          active.removeAt(index);
          beltSlots.remove(bucket.id);
        } else {
          active[index] = updated;
        }
        onDrain?.call(elapsed, bucket, slot, grains);
      }
      if (before != null && onFrame != null) {
        final after = pile.positions;
        var changed = false;
        for (var i = 0; i < before.length; i++) {
          if (before[i] != after[i]) {
            changed = true;
            break;
          }
        }
        if (changed) onFrame(elapsed, before, after);
      }
      elapsed++;
    }
    pile.writeColors(cells);
    final ticks = maxSteps != null
        ? elapsed
        : elapsed == 0
        ? 0
        : elapsed + 3;
    if (puzzle.liveBelt) liveTick += ticks;
    beltTick =
        (beltTick + ticks) %
        (puzzle.slowSand ? BeltGeometry.slowSteps : BeltGeometry.steps);
    return ticks;
  }

  void _settleFast() {
    if (puzzle.liveBelt) {
      prepareLiveBelt();
      while (canSweepLive || hasUnadvancedSelection) {
        sweepBelt(maxSteps: liveSteps);
        prepareLiveBelt();
      }
      return;
    }
    if (puzzle.conveyor) {
      sweepBelt();
      return;
    }
    if (puzzle.granular) {
      final pile = _pile!.copy();
      while (active.isNotEmpty) {
        var found = false;
        for (var i = 0; i < active.length; i++) {
          final bucket = active[i];
          if (pile.take(bucket.color) == null) continue;
          final updated = bucket.addDrop();
          if (updated.full) {
            active.removeAt(i);
          } else {
            active[i] = updated;
          }
          found = true;
          break;
        }
        if (!found) break;
      }
      _pile = pile;
      pile.writeColors(cells);
      return;
    }
    final heads = _heads(cells, puzzle.width, puzzle.height);
    while (active.isNotEmpty) {
      var found = false;
      for (var i = 0; i < active.length; i++) {
        final bucket = active[i];
        final index = _matchHead(
          heads,
          cells,
          bucket.color,
          levelFirst: puzzle.fullCard,
        );
        if (index == null) continue;
        cells[index] = -1;
        heads[index % puzzle.width] = _nextAbove(cells, puzzle.width, index);
        final updated = bucket.addDrop();
        if (updated.full) {
          active.removeAt(i);
        } else {
          active[i] = updated;
        }
        found = true;
        break;
      }
      if (!found) return;
    }
  }

  bool _finishInOrder() {
    _settleFast();
    while (!won && !stuck) {
      var lane = -1;
      for (var i = 0; i < lanes.length; i++) {
        if (lanes[i].isNotEmpty &&
            (lane == -1 || lanes[i].first.id < lanes[lane].first.id)) {
          lane = i;
        }
      }
      if (lane < 0 || !select(lane)) return false;
      _settleFast();
    }
    return won;
  }

  bool get hasVerifiedRoute => copy()._finishInOrder();

  List<int> get readyLanes {
    if (stuck || won || active.length >= slotCapacity) return const [];
    if (puzzle.liveBelt) {
      final matching = [
        for (var i = 0; i < lanes.length; i++)
          if (lanes[i].isNotEmpty && _pile!.canTake(lanes[i].first.color)) i,
      ];
      return puzzle.slowSand || matching.isNotEmpty
          ? matching
          : [
              for (var i = 0; i < lanes.length; i++)
                if (lanes[i].isNotEmpty) i,
            ];
    }
    final safe = <int>[];
    for (var i = 0; i < lanes.length; i++) {
      if (lanes[i].isEmpty) continue;
      final trial = copy();
      if (trial.select(i) && trial._finishInOrder()) safe.add(i);
    }
    return safe;
  }

  List<int> safeCheckpoint() {
    if (puzzle.liveBelt) return List<int>.of(choices);
    final replay = PaintBoard(puzzle, extraSlots: extraSlots);
    final states = <PaintBoard>[replay.copy()];
    for (final lane in choices) {
      if (!replay.select(lane)) break;
      replay._settleFast();
      states.add(replay.copy());
    }
    for (var i = states.length - 1; i >= 0; i--) {
      if (states[i].hasVerifiedRoute) return List<int>.of(states[i].choices);
    }
    return const [];
  }

  bool select(int lane, {bool recordLive = false}) {
    if (lane < 0 ||
        lane >= lanes.length ||
        lanes[lane].isEmpty ||
        stuck ||
        won ||
        active.length >= slotCapacity) {
      return false;
    }
    choices.add(
      recordLive && puzzle.liveBelt
          ? -((liveTick * 7 + extraSlots) * 4 + lane + 2)
          : lane,
    );
    active.add(lanes[lane].removeAt(0));
    if (puzzle.conveyor) {
      beltSlots[active.last.id] = List<int>.generate(
        slotCapacity,
        (i) => i,
      ).firstWhere((i) => !beltSlots.containsValue(i));
    }
    return true;
  }

  PaintDrain? peekDrain({int maxCells = 6}) {
    if (maxCells < 1) throw ArgumentError.value(maxCells);
    if (puzzle.granular) {
      final source = _pile!;
      for (final bucket in active) {
        if (!source.canTake(bucket.color)) continue;
        final next = source.copy();
        final grains = <SandGrain>[];
        while (grains.length < maxCells &&
            bucket.filled + grains.length < bucket.target) {
          final grain = next.take(bucket.color);
          if (grain == null) break;
          grains.add(grain);
          if (active.first.id != bucket.id) break;
        }
        return PaintDrain._granular(bucket, grains, source, next);
      }
      return null;
    }
    final heads = _heads(cells, puzzle.width, puzzle.height);
    for (final bucket in active) {
      if (_matchHead(heads, cells, bucket.color, levelFirst: puzzle.fullCard) ==
          null) {
        continue;
      }
      final indices = <int>[];
      while (indices.length < maxCells &&
          bucket.filled + indices.length < bucket.target) {
        final index = _matchHead(
          heads,
          cells,
          bucket.color,
          levelFirst: puzzle.fullCard,
        );
        if (index == null) break;
        heads[index % puzzle.width] = _nextAbove(cells, puzzle.width, index);
        indices.add(index);
        if (active.first.id != bucket.id) break;
      }
      return PaintDrain(bucket, indices);
    }
    return null;
  }

  void applyDrain(PaintDrain drain) {
    final slot = active.indexWhere((b) => b.id == drain.bucket.id);
    if (slot < 0 ||
        active[slot].filled != drain.bucket.filled ||
        drain.indices.isEmpty) {
      throw StateError('Recogida desactualizada');
    }
    if (puzzle.granular) {
      if (!identical(_pile, drain._sourcePile) ||
          drain._resultPile == null ||
          drain.indices.length + active[slot].filled > active[slot].target) {
        throw StateError('Recogida granular desactualizada');
      }
      final bucket = active[slot];
      final updated = bucket.addGrains(drain.indices.length);
      _pile = drain._resultPile;
      _pile!.writeColors(cells);
      if (updated.full) {
        active.removeAt(slot);
        beltSlots.remove(bucket.id);
      } else {
        active[slot] = updated;
      }
      return;
    }
    final heads = _heads(cells, puzzle.width, puzzle.height);
    var updated = active[slot];
    for (final index in drain.indices) {
      if (index < 0 ||
          index >= cells.length ||
          updated.full ||
          heads[index % puzzle.width] != index ||
          cells[index] != updated.color) {
        throw StateError('Recogida inválida');
      }
      heads[index % puzzle.width] = _nextAbove(cells, puzzle.width, index);
      updated = updated.addDrop();
    }
    for (final index in drain.indices) {
      cells[index] = -1;
    }
    if (updated.full) {
      active.removeAt(slot);
    } else {
      active[slot] = updated;
    }
  }

  bool drainOne() {
    final drain = peekDrain(maxCells: 1);
    if (drain == null) return false;
    applyDrain(drain);
    return true;
  }

  void settle() {
    if (puzzle.granular) {
      _settleFast();
      return;
    }
    while (true) {
      final drain = peekDrain(maxCells: 64);
      if (drain == null) return;
      applyDrain(drain);
    }
  }

  PaintBoard copy() {
    final board = PaintBoard(puzzle, extraSlots: extraSlots);
    board.cells.setAll(0, cells);
    if (_pile != null) board._pile = _pile!.copy();
    for (var i = 0; i < lanes.length; i++) {
      board.lanes[i]
        ..clear()
        ..addAll(lanes[i]);
    }
    board.active.addAll(active);
    board.parked.addAll(parked);
    board.liveTick = liveTick;
    board.choices.addAll(choices);
    board.beltTick = beltTick;
    board.beltSlots.addAll(beltSlots);
    return board;
  }

  static PaintBoard restore(
    PaintPuzzle puzzle,
    Iterable<int> choices, {
    int extraSlots = 0,
    bool settleLive = true,
  }) {
    final moves = choices.toList();
    final timed = puzzle.liveBelt && moves.any((m) => m <= -2);
    final board = PaintBoard(puzzle, extraSlots: timed ? 0 : extraSlots);
    for (final move in moves) {
      if (timed && move <= -2) {
        final code = -move - 2;
        final tick = code ~/ 28;
        if (tick < board.liveTick ||
            (tick - board.liveTick) % board.liveSteps != 0) {
          break;
        }
        while (board.liveTick < tick) {
          board.prepareLiveBelt();
          board.sweepBelt(maxSteps: board.liveSteps);
          board.prepareLiveBelt();
        }
        board.extraSlots = (code ~/ 4) % 7;
        if (!board.select(code % 4, recordLive: true)) break;
      } else {
        if (!board.select(move)) break;
        board.settle();
      }
    }
    board.extraSlots = extraSlots.clamp(0, maxExtraSlots).toInt();
    if (timed && settleLive) board.settle();
    return board;
  }
}
