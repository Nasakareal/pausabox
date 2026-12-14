import 'dart:math';
import 'cat_level_bank.dart';
import 'cat_procedural_bank.dart';

enum CatDifficulty {
  easy('Fácil', 'Para relajarte', 'De 4 × 4 hasta 6 × 6', '🌱'),
  medium('Medio', 'Lógica con calma', 'De 6 × 6 hasta 9 × 9', '🧩'),
  hard('Difícil', 'Para expertos', 'De 8 × 8 hasta 12 × 12', '🔥');

  const CatDifficulty(this.label, this.subtitle, this.rangeLabel, this.emoji);
  final String label;
  final String subtitle;
  final String rangeLabel;
  final String emoji;

  int sizeFor(int index) {
    if (index < 0) throw ArgumentError.value(index);
    switch (this) {
      case CatDifficulty.easy:
        return min(6, 4 + index ~/ 5);
      case CatDifficulty.medium:
        return min(9, 6 + index ~/ 7);
      case CatDifficulty.hard:
        return min(12, 8 + index ~/ 8);
    }
  }
}

class CatLevel {
  const CatLevel({
    required this.regions,
    required this.solution,
    required this.fixedRows,
  });

  final List<List<int>> regions;
  final List<int> solution;
  final Set<int> fixedRows;

  int get size => regions.length;
  int regionAt(int index) => regions[index ~/ size][index % size];
  Set<int> get solutionPositions => {
    for (var row = 0; row < size; row++) row * size + solution[row],
  };
  Set<int> get fixedPositions => {
    for (final row in fixedRows) row * size + solution[row],
  };

  Set<int> conflictingCats(Iterable<int> positions) {
    final cats = positions.toList();
    final clashes = <int>{};
    for (var i = 0; i < cats.length; i++) {
      for (var j = i + 1; j < cats.length; j++) {
        final a = cats[i], b = cats[j];
        final ar = a ~/ size, br = b ~/ size;
        final ac = a % size, bc = b % size;
        if (ar == br ||
            ac == bc ||
            regionAt(a) == regionAt(b) ||
            ((ar - br).abs() <= 1 && (ac - bc).abs() <= 1)) {
          clashes.add(a);
          clashes.add(b);
        }
      }
    }
    return clashes;
  }

  bool isComplete(Iterable<int> positions) {
    final cats = positions.toSet();
    return cats.length == size &&
        conflictingCats(cats).isEmpty &&
        cats.map((cell) => cell ~/ size).toSet().length == size &&
        cats.map((cell) => cell % size).toSet().length == size &&
        cats.map(regionAt).toSet().length == size;
  }

  bool get regionsAreConnected {
    final flat = [for (final row in regions) ...row];
    for (var region = 0; region < size; region++) {
      if (!CatLevelGenerator._connected(size, flat, region)) return false;
    }
    return true;
  }
}

class _PausaRandom {
  _PausaRandom(int seed)
    : _state = seed % 2147483647 == 0 ? 1 : seed % 2147483647;
  int _state;

  int nextInt(int max) {
    _state = (_state * 48271) % 2147483647;
    return _state % max;
  }

  void shuffle(List<int> values) {
    for (var i = values.length - 1; i > 0; i--) {
      final j = nextInt(i + 1);
      final value = values[i];
      values[i] = values[j];
      values[j] = value;
    }
  }
}

class CatLevelGenerator {
  const CatLevelGenerator._();

  static CatLevel generate(CatDifficulty difficulty, int levelIndex) {
    if (levelIndex < 0) throw ArgumentError.value(levelIndex);
    final n = difficulty.sizeFor(levelIndex);
    final bank = catProceduralTemplates[n] ?? catLevelTemplates[n]!;
    final block = levelIndex ~/ bank.length;
    final order = List<int>.generate(bank.length, (i) => i);
    final permutation = _PausaRandom(_seed(difficulty, block, n, 71));
    permutation.shuffle(order);
    final template = bank[order[levelIndex % bank.length]];
    final random = _PausaRandom(_seed(difficulty, levelIndex, n, 913));
    final cells = List<int>.filled(n * n, -1);
    final solution = List<int>.filled(n, -1);
    final twist = random.nextInt(8);

    int transform(int row, int col) {
      if (twist >= 4) col = n - 1 - col;
      for (var k = 0; k < twist % 4; k++) {
        final oldRow = row;
        row = col;
        col = n - 1 - oldRow;
      }
      return row * n + col;
    }

    for (var row = 0; row < n; row++) {
      for (var col = 0; col < n; col++) {
        cells[transform(row, col)] =
            template.regions.codeUnitAt(row * n + col) - 65;
      }
      final anchor = transform(row, template.solution[row]);
      solution[anchor ~/ n] = anchor % n;
    }

    final neighbors = List<List<int>>.generate(n * n, (cell) {
      final row = cell ~/ n, col = cell % n;
      return [
        if (row > 0) cell - n,
        if (row + 1 < n) cell + n,
        if (col > 0) cell - 1,
        if (col + 1 < n) cell + 1,
      ];
    });
    if (n >= 6 && levelIndex % 3 == 1) {
      final fresh = _growFromScratch(
        n,
        neighbors,
        _PausaRandom(_seed(difficulty, levelIndex, n, 1789)),
      );
      if (fresh != null) {
        cells.setAll(0, fresh.$1);
        solution.setAll(0, fresh.$2);
      }
    }
    final sizes = List<int>.filled(n, 0);
    for (final region in cells) {
      sizes[region]++;
    }
    final anchors = <int>{
      for (var row = 0; row < n; row++) row * n + solution[row],
    };
    final visited = <String>{cells.join(',')};
    final target = n + random.nextInt(n + 1);
    var changed = 0;
    var budget = n <= 8 ? 80000 : 120000;
    for (
      var attempt = 0;
      attempt < n * 24 && changed < target && budget > 0;
      attempt++
    ) {
      final boundary = <(int, int)>[];
      for (var cell = 0; cell < cells.length; cell++) {
        final old = cells[cell];
        if (anchors.contains(cell) || sizes[old] <= 2) continue;
        final adjacent = <int>{};
        for (final next in neighbors[cell]) {
          final region = cells[next];
          if (region != old && sizes[region] < n * 3) {
            adjacent.add(region);
          }
        }
        for (final region in adjacent) {
          boundary.add((cell, region));
        }
      }
      if (boundary.isEmpty) break;
      final (cell, region) = boundary[random.nextInt(boundary.length)];
      final old = cells[cell];
      cells[cell] = region;
      if (!_connected(n, cells, old)) {
        cells[cell] = old;
        continue;
      }
      final signature = cells.join(',');
      if (visited.contains(signature)) {
        cells[cell] = old;
        continue;
      }
      final solver = _CatSearch(n, cells, nodeLimit: min(5000, budget));
      final alternative = solver.hasCompletionThrough(cell);
      budget -= solver.nodes;
      if (alternative) {
        cells[cell] = old;
        continue;
      }
      visited.add(signature);
      sizes[old]--;
      sizes[region]++;
      changed++;
    }

    final labels = List<int>.generate(n, (i) => i);
    random.shuffle(labels);
    final fixedRows = (levelIndex + 1) % 12 == 0
        ? <int>{random.nextInt(n)}
        : <int>{};
    return CatLevel(
      regions: List.generate(
        n,
        (row) => List.generate(n, (col) => labels[cells[row * n + col]]),
      ),
      solution: solution,
      fixedRows: fixedRows,
    );
  }

  static (List<int>, List<int>)? _growFromScratch(
    int n,
    List<List<int>> neighbors,
    _PausaRandom random,
  ) {
    var budget = n <= 8 ? 24000 : 36000;
    for (var attempt = 0; attempt < 3 && budget > 0; attempt++) {
      final solution = List<int>.filled(n, -1);
      int anchorNodes = 0;
      bool place(int row, int used) {
        if (row == n) return true;
        if (++anchorNodes > 3000) return false;
        final order = List<int>.generate(n, (i) => i);
        random.shuffle(order);
        for (final col in order) {
          if ((used & (1 << col)) != 0 ||
              (row > 0 && (solution[row - 1] - col).abs() <= 1)) {
            continue;
          }
          solution[row] = col;
          if (place(row + 1, used | (1 << col))) return true;
        }
        return false;
      }

      if (!place(0, 0)) continue;
      final cells = List<int>.filled(n * n, -1);
      final sizes = List<int>.filled(n, 1);
      final weights = List<int>.generate(n, (_) => 6 + random.nextInt(13));
      for (var row = 0; row < n; row++) {
        cells[row * n + solution[row]] = row;
      }
      var filled = n;
      while (filled < n * n && budget > 0) {
        final frontier = <(int, int, int)>[];
        for (var cell = 0; cell < cells.length; cell++) {
          if (cells[cell] >= 0) continue;
          final adjacent = <int>{};
          for (final next in neighbors[cell]) {
            final region = cells[next];
            if (region >= 0 && sizes[region] < n * 3) {
              adjacent.add(region);
            }
          }
          for (final region in adjacent) {
            final score =
                sizes[region] * 1024 ~/ weights[region] + random.nextInt(1536);
            frontier.add((score, cell, region));
          }
        }
        frontier.sort((a, b) {
          final score = a.$1.compareTo(b.$1);
          if (score != 0) return score;
          final cell = a.$2.compareTo(b.$2);
          return cell != 0 ? cell : a.$3.compareTo(b.$3);
        });
        var accepted = false;
        for (final (_, cell, region) in frontier) {
          if (budget <= 0) break;
          cells[cell] = region;
          final solver = _CatSearch(n, cells, nodeLimit: min(3000, budget));
          final alternative = solver.hasCompletionThrough(cell);
          budget -= solver.nodes + 1;
          if (!alternative) {
            sizes[region]++;
            filled++;
            accepted = true;
            break;
          }
          cells[cell] = -1;
        }
        if (!accepted) break;
      }
      if (filled == n * n && sizes.every((size) => size >= 2)) {
        return (cells, solution);
      }
    }
    return null;
  }

  static int _seed(CatDifficulty difficulty, int index, int n, int salt) {
    const modulus = 2147483647;
    final reduced = index % modulus;
    var value =
        (reduced +
            1 +
            (difficulty.index + 1) * 104729 +
            n * 10007 +
            salt * 7919) %
        modulus;
    value = (value * 48271 + 123457) % modulus;
    value = (value * 69621 + reduced * 32749 + 17) % modulus;
    return value;
  }

  static CatLevel generateLegacy(CatDifficulty difficulty, int levelIndex) {
    if (levelIndex < 0) throw ArgumentError.value(levelIndex);
    final n = difficulty.sizeFor(levelIndex);
    // Keep the first 100 levels byte-for-byte stable: players may have a game
    // in progress whose marks were saved against one of these boards.  Beyond
    // that point use a non-linear seed, so consecutive level numbers do not
    // walk through the small template bank in an obvious cycle.
    final random = _PausaRandom(
      levelIndex < 100
          ? (levelIndex + 1) * 1000003 +
                (difficulty.index + 1) * 123457 +
                n * 10007
          : _endlessSeed(difficulty, levelIndex, n),
    );
    final templates = catLevelTemplates[n]!;
    final template = templates[random.nextInt(templates.length)];
    final twist = random.nextInt(8);
    final flipped = twist >= 4;
    final turns = twist % 4;
    final cells = List<int>.filled(n * n, -1);
    final solution = List<int>.filled(n, -1);

    (int, int) transform(int row, int col) {
      if (flipped) col = n - 1 - col;
      for (var k = 0; k < turns; k++) {
        final oldRow = row;
        row = col;
        col = n - 1 - oldRow;
      }
      return (row, col);
    }

    for (var row = 0; row < n; row++) {
      for (var col = 0; col < n; col++) {
        final (tr, tc) = transform(row, col);
        cells[tr * n + tc] = template.regions.codeUnitAt(row * n + col) - 65;
      }
      final (tr, tc) = transform(row, template.solution[row]);
      solution[tr] = tc;
    }

    final labels = List<int>.generate(n, (value) => value);
    random.shuffle(labels);
    for (var cell = 0; cell < cells.length; cell++) {
      cells[cell] = labels[cells[cell]];
    }

    _reshape(n, cells, solution, random);
    if (levelIndex >= 100) {
      _reshapeEndless(n, cells, solution, random);
    }

    final fixedRows = levelIndex > 0 && (levelIndex + 1) % 12 == 0
        ? <int>{random.nextInt(n)}
        : <int>{};
    return CatLevel(
      regions: List.generate(
        n,
        (row) => List.generate(n, (col) => cells[row * n + col]),
      ),
      solution: solution,
      fixedRows: fixedRows,
    );
  }

  static int _endlessSeed(CatDifficulty difficulty, int levelIndex, int size) {
    const modulus = 2147483647;
    final level = (levelIndex + 1) % modulus;
    final squared = (level * level) % modulus;
    return (squared * 104729 +
            level * 1000003 +
            (difficulty.index + 1) * 123457 +
            size * 10007) %
        modulus;
  }

  static void _reshape(
    int n,
    List<int> cells,
    List<int> solution,
    _PausaRandom random,
  ) {
    final sizes = List<int>.filled(n, 0);
    for (final color in cells) {
      sizes[color]++;
    }
    final protectedCells = <int>{
      for (var row = 0; row < n; row++) row * n + solution[row],
    };
    final tries = n <= 6 ? 75 : 44;
    for (var i = 0; i < tries; i++) {
      final cell = random.nextInt(n * n);
      if (protectedCells.contains(cell)) continue;
      final row = cell ~/ n, col = cell % n;
      final neighborCells = <int>[
        if (row > 0) cell - n,
        if (row + 1 < n) cell + n,
        if (col > 0) cell - 1,
        if (col + 1 < n) cell + 1,
      ];
      final adjacent = neighborCells[random.nextInt(neighborCells.length)];
      final oldColor = cells[cell];
      final newColor = cells[adjacent];
      if (oldColor == newColor || sizes[oldColor] <= sizes[newColor] + 1) {
        continue;
      }
      cells[cell] = newColor;
      if (_connected(n, cells, oldColor) &&
          _count(n, cells, const <int>{}, solution, 2) == 1) {
        sizes[oldColor]--;
        sizes[newColor]++;
      } else {
        cells[cell] = oldColor;
      }
    }
  }

  /// Performs a deterministic random walk over valid region layouts.
  ///
  /// The original reshaper only moved a cell from a larger region to a
  /// smaller one. Once the regions became balanced it had nowhere to go, so
  /// late levels were visibly just rotations of a handful of templates. This
  /// variant deliberately moves boundaries in either direction, accepting a
  /// step only when every region remains connected and the puzzle still has
  /// exactly one solution.
  static void _reshapeEndless(
    int n,
    List<int> cells,
    List<int> solution,
    _PausaRandom random,
  ) {
    final sizes = List<int>.filled(n, 0);
    for (final region in cells) {
      sizes[region]++;
    }
    final protectedCells = <int>{
      for (var row = 0; row < n; row++) row * n + solution[row],
    };
    final seen = <String>{cells.join(',')};
    // A handful of successful boundary moves already has a combinatorial
    // number of outcomes. Keep the budget bounded because every candidate is
    // solved to prove uniqueness before it is accepted.
    final targetMoves = 6 + random.nextInt(n);
    final maxAttempts = targetMoves * 6;
    var accepted = 0;

    for (
      var attempt = 0;
      attempt < maxAttempts && accepted < targetMoves;
      attempt++
    ) {
      final cell = random.nextInt(n * n);
      if (protectedCells.contains(cell)) continue;
      final row = cell ~/ n, col = cell % n;
      final neighbors = <int>[
        if (row > 0) cell - n,
        if (row + 1 < n) cell + n,
        if (col > 0) cell - 1,
        if (col + 1 < n) cell + 1,
      ];
      random.shuffle(neighbors);
      final oldRegion = cells[cell];
      final adjacent = neighbors.firstWhere(
        (next) => cells[next] != oldRegion,
        orElse: () => -1,
      );
      if (adjacent < 0) continue;
      final newRegion = cells[adjacent];

      // No one-cell regions, and no giant region that visually swallows the
      // board. The latter also keeps solution counting quick on large grids.
      if (sizes[oldRegion] <= 2 || sizes[newRegion] >= n * 3) continue;

      cells[cell] = newRegion;
      final connected = _connected(n, cells, oldRegion);
      final signature = connected ? cells.join(',') : '';
      final valid =
          connected &&
          !seen.contains(signature) &&
          _count(n, cells, const <int>{}, solution, 2) == 1;
      if (valid) {
        sizes[oldRegion]--;
        sizes[newRegion]++;
        seen.add(signature);
        accepted++;
      } else {
        cells[cell] = oldRegion;
      }
    }
  }

  static bool _connected(int n, List<int> cells, int region) {
    final first = cells.indexOf(region);
    if (first < 0) return false;
    final visited = <int>{first};
    final open = <int>[first];
    for (var i = 0; i < open.length; i++) {
      final cell = open[i];
      final row = cell ~/ n, col = cell % n;
      for (final next in <int>[
        if (row > 0) cell - n,
        if (row + 1 < n) cell + n,
        if (col > 0) cell - 1,
        if (col + 1 < n) cell + 1,
      ]) {
        if (cells[next] == region && visited.add(next)) open.add(next);
      }
    }
    return visited.length == cells.where((value) => value == region).length;
  }

  static int _count(
    int n,
    List<int> regions,
    Set<int> fixedRows,
    List<int> solution,
    int limit,
  ) {
    final memo = <int, int>{};
    final base = 1 << n;
    int solve(int row, int usedCols, int usedRegions, int previous) {
      if (row == n) return 1;
      final key =
          (((row * base + usedCols) * base + usedRegions) * (n + 1)) + previous;
      final cached = memo[key];
      if (cached != null) return cached;
      var result = 0;
      for (var col = 0; col < n; col++) {
        if (fixedRows.contains(row) && col != solution[row]) continue;
        if ((usedCols & (1 << col)) != 0) continue;
        if (row > 0 && (previous - col).abs() <= 1) continue;
        final region = regions[row * n + col];
        if ((usedRegions & (1 << region)) != 0) continue;
        result += solve(
          row + 1,
          usedCols | (1 << col),
          usedRegions | (1 << region),
          col,
        );
        if (result >= limit) {
          result = limit;
          break;
        }
      }
      memo[key] = result;
      return result;
    }

    return solve(0, 0, 0, n);
  }

  static int countSolutions(CatLevel level, {int limit = 2}) {
    if (limit < 1) throw ArgumentError.value(limit);
    final search = _CatSearch(level.size, [
      for (final row in level.regions) ...row,
    ]);
    return search.count(level.fixedRows, level.solution, limit);
  }
}

class _CatSearch {
  _CatSearch(this.n, this.regions, {this.nodeLimit})
    : full = (1 << n) - 1,
      placed = List<int>.filled(n, -1);

  final int n;
  final List<int> regions;
  final int? nodeLimit;
  final int full;
  final List<int> placed;
  int nodes = 0;

  static int _bits(int value) {
    var count = 0;
    while (value != 0) {
      value &= value - 1;
      count++;
    }
    return count;
  }

  bool hasCompletionThrough(int cell) {
    final row = cell ~/ n, col = cell % n;
    placed[row] = col;
    return _solve(full ^ (1 << row), 1 << col, 1 << regions[cell], 1) != 0;
  }

  int count(Set<int> fixedRows, List<int> solution, int limit) {
    var remaining = full, columns = 0, usedRegions = 0;
    for (final row in fixedRows) {
      final col = solution[row];
      final region = regions[row * n + col];
      if ((columns & (1 << col)) != 0 ||
          (usedRegions & (1 << region)) != 0 ||
          (row > 0 &&
              placed[row - 1] >= 0 &&
              (placed[row - 1] - col).abs() <= 1) ||
          (row + 1 < n &&
              placed[row + 1] >= 0 &&
              (placed[row + 1] - col).abs() <= 1)) {
        return 0;
      }
      placed[row] = col;
      remaining ^= 1 << row;
      columns |= 1 << col;
      usedRegions |= 1 << region;
    }
    return _solve(remaining, columns, usedRegions, limit);
  }

  int _solve(int remaining, int columns, int usedRegions, int limit) {
    if (remaining == 0) return 1;
    nodes++;
    if (nodeLimit != null && nodes > nodeLimit!) return limit;
    var bestRow = -1, bestOptions = 0, bestCount = n + 1;
    var possibleColumns = 0, possibleRegions = 0;
    for (var rows = remaining; rows != 0; rows &= rows - 1) {
      final row = (rows & -rows).bitLength - 1;
      final above = row > 0 ? placed[row - 1] : -1;
      final below = row + 1 < n ? placed[row + 1] : -1;
      var options = 0;
      for (var cols = full & ~columns; cols != 0; cols &= cols - 1) {
        final bit = cols & -cols;
        final col = bit.bitLength - 1;
        final region = regions[row * n + col];
        if (region < 0 ||
            (usedRegions & (1 << region)) != 0 ||
            (above >= 0 && (above - col).abs() <= 1) ||
            (below >= 0 && (below - col).abs() <= 1)) {
          continue;
        }
        options |= bit;
        possibleRegions |= 1 << region;
      }
      if (options == 0) return 0;
      possibleColumns |= options;
      final count = _bits(options);
      if (count < bestCount) {
        bestCount = count;
        bestRow = row;
        bestOptions = options;
      }
    }
    final needed = _bits(remaining);
    if (_bits(possibleColumns) < needed || _bits(possibleRegions) < needed) {
      return 0;
    }
    var result = 0;
    for (var options = bestOptions; options != 0; options &= options - 1) {
      final bit = options & -options;
      final col = bit.bitLength - 1;
      placed[bestRow] = col;
      result += _solve(
        remaining ^ (1 << bestRow),
        columns | bit,
        usedRegions | (1 << regions[bestRow * n + col]),
        limit - result,
      );
      if (result >= limit) break;
    }
    placed[bestRow] = -1;
    return result;
  }
}
