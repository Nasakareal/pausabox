import 'dart:math';

enum BottleDifficulty {
  easy,
  medium,
  hard,
  extreme;

  String get title => switch (this) {
    easy => 'Relajado',
    medium => 'Intermedio',
    hard => 'Difícil',
    extreme => 'Extremo',
  };

  String get subtitle => switch (this) {
    easy => '5–9 botellas · 4, 5 y 6 capas',
    medium => '8–14 botellas · 4, 5 y 6 capas',
    hard => '14–22 botellas · 5 y 6 capas',
    extreme => '22–30 botellas · 6 capas y MEGA',
  };

  String get emoji => switch (this) {
    easy => '🌿',
    medium => '💧',
    hard => '🔥',
    extreme => '👑',
  };

  int get firstColors => switch (this) {
    easy => 3,
    medium => 5,
    hard => 7,
    extreme => 8,
  };

  int get lastColors => switch (this) {
    easy => 5,
    medium => 7,
    hard => 8,
    extreme => 9,
  };

  int get firstFilledBottles => switch (this) {
    easy => 3,
    medium => 6,
    hard => 12,
    extreme => 20,
  };

  int get lastFilledBottles => switch (this) {
    easy => 5,
    medium => 10,
    hard => 18,
    extreme => 26,
  };

  int layersAt(int level) => switch (this) {
    easy => level >= 30 ? 6 : (level >= 12 ? 5 : 4),
    medium => level >= 18 ? 6 : (level >= 6 ? 5 : 4),
    hard => level >= 6 ? 6 : 5,
    extreme => 6,
  };

  bool hasGiantAt(int level) => switch (this) {
    easy => level >= 5 && level % 5 == 0,
    medium => level >= 3 && level % 3 == 0,
    hard => level.isEven,
    extreme => level.isEven,
  };
}

class BottlePour {
  const BottlePour(this.color, this.amount);
  final int color;
  final int amount;
}

class BottleMove {
  const BottleMove(this.source, this.target);
  final int source;
  final int target;
}

class BottlePuzzle {
  BottlePuzzle(
    List<List<int>> board, {
    List<int>? capacities,
    this.giantColor,
    int? colorCount,
  }) : bottles = board.map((row) => List<int>.from(row)).toList(),
       capacities = List<int>.from(
         capacities ?? List<int>.filled(board.length, 4),
       ),
       _colorCount = colorCount ?? board.length - 2;

  static const int capacity = 4;
  static const int maxRewardBottles = 4;
  final List<List<int>> bottles;
  final List<int> capacities;
  final int? giantColor;
  final int _colorCount;

  List<BottleMove> solution = const [];

  int get colorCount => _colorCount;
  int get goalCount => filledBottleEquivalents - (hasGiant ? 1 : 0);
  int get sealedCount =>
      List.generate(bottles.length, (i) => i).where(isSealed).length;

  bool canPour(int source, int target) {
    if (source == target ||
        source < 0 ||
        target < 0 ||
        source >= bottles.length ||
        target >= bottles.length) {
      return false;
    }
    final from = bottles[source];
    final to = bottles[target];
    return from.isNotEmpty &&
        !isSealed(source) &&
        !isSealed(target) &&
        to.length < capacities[target] &&
        (target != giantIndex || from.last == giantColor) &&
        (to.isEmpty || to.last == from.last);
  }

  bool get hasUsefulMove {
    for (var i = 0; i < bottles.length; i++) {
      for (var j = 0; j < bottles.length; j++) {
        if (!canPour(i, j)) {
          continue;
        }
        if (j != giantIndex &&
            bottles[j].isEmpty &&
            i != giantIndex &&
            bottles[i].toSet().length == 1) {
          continue;
        }
        return true;
      }
    }
    return false;
  }

  int get normalCapacity => capacities.firstWhere(
    (value) => value >= 4 && value <= 6,
    orElse: () => 4,
  );
  int get giantCapacity => normalCapacity * 2;
  bool get hasGiant => giantIndex != null;
  int? get giantIndex {
    if (giantColor == null) {
      return null;
    }
    final index = capacities.indexOf(giantCapacity);
    return index < 0 ? null : index;
  }

  int get filledBottleEquivalents =>
      bottles.fold<int>(0, (total, bottle) => total + bottle.length) ~/
      normalCapacity;
  int get baseBottleCount => filledBottleEquivalents + 2 + (hasGiant ? 1 : 0);
  int get bonusBottleCount => max(0, bottles.length - baseBottleCount);
  bool get canAddRewardBottle =>
      valid && !solved && bonusBottleCount < maxRewardBottles;

  bool addRewardBottle() {
    if (!canAddRewardBottle) {
      return false;
    }
    bottles.add(<int>[]);
    capacities.add(normalCapacity);
    return true;
  }

  bool get solved {
    final large = giantIndex;
    if (large != null &&
        (bottles[large].length != giantCapacity ||
            bottles[large].any((color) => color != giantColor))) {
      return false;
    }
    for (var i = 0; i < bottles.length; i++) {
      final bottle = bottles[i];
      if (bottle.isEmpty) {
        continue;
      }
      if (bottle.length != capacities[i] ||
          bottle.any((color) => color != bottle.first)) {
        return false;
      }
      if (i != large && bottle.first == giantColor) {
        return false;
      }
    }
    return true;
  }

  bool isSealed(int index) {
    if (index < 0 || index >= bottles.length) {
      return false;
    }
    final bottle = bottles[index];
    if (bottle.isEmpty ||
        bottle.length != capacities[index] ||
        bottle.any((color) => color != bottle.first)) {
      return false;
    }
    if (index == giantIndex) {
      return bottle.first == giantColor;
    }
    return bottle.first != giantColor;
  }

  int get mixedBottleCount =>
      bottles.where((bottle) => bottle.toSet().length > 1).length;

  int get colorTransitions => bottles.fold<int>(0, (sum, bottle) {
    var changes = 0;
    for (var i = 1; i < bottle.length; i++) {
      if (bottle[i] != bottle[i - 1]) {
        changes++;
      }
    }
    return sum + changes;
  });

  BottlePuzzle copy() => BottlePuzzle(
    bottles,
    capacities: capacities,
    giantColor: giantColor,
    colorCount: colorCount,
  );

  BottlePour? pour(int source, int target) {
    if (source == target ||
        source < 0 ||
        target < 0 ||
        source >= bottles.length ||
        target >= bottles.length) {
      return null;
    }
    final from = bottles[source];
    final to = bottles[target];
    if (from.isEmpty ||
        isSealed(source) ||
        isSealed(target) ||
        to.length >= capacities[target]) {
      return null;
    }
    final color = from.last;
    if (target == giantIndex && color != giantColor) {
      return null;
    }
    if (to.isNotEmpty && to.last != color) {
      return null;
    }
    var moved = 0;
    while (from.isNotEmpty &&
        from.last == color &&
        to.length < capacities[target]) {
      to.add(from.removeLast());
      moved++;
    }
    return moved == 0 ? null : BottlePour(color, moved);
  }

  bool sameAs(BottlePuzzle other) {
    if (bottles.length != other.bottles.length ||
        colorCount != other.colorCount ||
        giantColor != other.giantColor) {
      return false;
    }
    for (var i = 0; i < bottles.length; i++) {
      if (capacities[i] != other.capacities[i] ||
          bottles[i].length != other.bottles[i].length) {
        return false;
      }
      for (var j = 0; j < bottles[i].length; j++) {
        if (bottles[i][j] != other.bottles[i][j]) {
          return false;
        }
      }
    }
    return true;
  }

  bool get valid {
    if (colorCount < 3 ||
        colorCount > 26 ||
        capacities.length != bottles.length) {
      return false;
    }
    final normal = normalCapacity;
    if (normal < 4 || normal > 6) {
      return false;
    }
    final giant = giantIndex;
    if (giantColor != null &&
        (giantColor! < 0 || giantColor! >= colorCount || giant == null)) {
      return false;
    }
    if (bottles.length < baseBottleCount ||
        bottles.length > baseBottleCount + maxRewardBottles) {
      return false;
    }
    if (capacities.where((n) => n == normal * 2).length !=
        (giant == null ? 0 : 1)) {
      return false;
    }
    final amounts = List<int>.filled(colorCount, 0);
    for (var i = 0; i < bottles.length; i++) {
      final bottle = bottles[i];
      if (capacities[i] != normal &&
          !(i == giant && capacities[i] == normal * 2)) {
        return false;
      }
      if (bottle.length > capacities[i]) {
        return false;
      }
      for (final color in bottle) {
        if (color < 0 || color >= colorCount) {
          return false;
        }
        if (i == giant && color != giantColor) {
          return false;
        }
        amounts[color]++;
      }
    }
    for (var color = 0; color < colorCount; color++) {
      if (amounts[color] < normal || amounts[color] % normal != 0) {
        return false;
      }
      if (color == giantColor && amounts[color] != normal * 2) {
        return false;
      }
    }
    return true;
  }

  static BottlePuzzle create(
    int level, {
    BottleDifficulty difficulty = BottleDifficulty.easy,
  }) {
    final number = max(1, level);
    final filled = min(
      difficulty.lastFilledBottles,
      difficulty.firstFilledBottles + ((number - 1) ~/ 3),
    );
    final colors = min(
      difficulty.lastColors,
      difficulty.firstColors + ((number - 1) ~/ 4),
    );
    final giant = difficulty.hasGiantAt(number);
    final layers = difficulty.layersAt(number);
    final random = Random(number * 7919 + difficulty.index * 67001 + 54321);
    final giantColor = giant ? random.nextInt(colors) : null;
    final copies = List<int>.filled(colors, 1);
    if (giantColor != null) {
      copies[giantColor] = 2;
    }
    final ordinary = [
      for (var i = 0; i < colors; i++)
        if (i != giantColor) i,
    ];
    final extraCopies = filled - colors;
    for (var i = 0; i < extraCopies; i++) {
      final fewest = ordinary.map((c) => copies[c]).reduce(min);
      final candidates = ordinary.where((c) => copies[c] == fewest).toList();
      copies[candidates[random.nextInt(candidates.length)]]++;
    }

    final base = <List<int>>[
      for (var color = 0; color < colors; color++)
        for (var copy = 0; copy < copies[color]; copy++)
          List<int>.filled(layers, color),
      <int>[],
      <int>[],
      if (giant) <int>[],
    ];
    final caps = <int>[
      ...List<int>.filled(filled + (giant ? 1 : 0) + 2, layers),
      if (giant) layers * 2,
    ];
    final initial = BottlePuzzle(
      base,
      capacities: caps,
      giantColor: giantColor,
      colorCount: colors,
    );
    final attempts = switch (difficulty) {
      BottleDifficulty.extreme => 3,
      BottleDifficulty.hard => 2,
      _ => 1,
    };
    BottlePuzzle? hardest;
    var bestScore = -1000000;
    for (var run = 0; run < attempts; run++) {
      final trial = initial.copy();
      final mixingRandom = Random(
        number * 7919 + difficulty.index * 67001 + 54321 + run * 115001,
      );
      final mixed = _scramble(trial, difficulty, number, mixingRandom);
      final score = _complexity(mixed);
      if (!mixed.solved && score > bestScore) {
        hardest = mixed;
        bestScore = score;
      }
    }
    final puzzle = hardest ?? initial;
    final paletteOrder = List<int>.generate(colors, (i) => i)..shuffle(random);
    final indices = List<int>.generate(puzzle.bottles.length, (i) => i)
      ..shuffle(random);
    final result = BottlePuzzle(
      [
        for (final index in indices)
          [for (final color in puzzle.bottles[index]) paletteOrder[color]],
      ],
      capacities: [for (final index in indices) puzzle.capacities[index]],
      giantColor: giantColor == null ? null : paletteOrder[giantColor],
      colorCount: colors,
    );
    result.solution = [
      for (final move in puzzle.solution)
        BottleMove(indices.indexOf(move.source), indices.indexOf(move.target)),
    ];
    final check = result.copy();
    for (final move in result.solution) {
      check.pour(move.source, move.target);
    }
    if (check.hasGiant) {
      final target = check.giantIndex!;
      for (var i = 0; i < check.bottles.length; i++) {
        if (i == target ||
            check.bottles[i].isEmpty ||
            check.bottles[i].last != check.giantColor) {
          continue;
        }
        if (check.pour(i, target) != null) {
          result.solution = [...result.solution, BottleMove(i, target)];
        }
      }
    }
    if (!check.solved) {
      result.solution = const [];
    }
    return result;
  }

  static BottlePuzzle _scramble(
    BottlePuzzle start,
    BottleDifficulty difficulty,
    int level,
    Random random,
  ) {
    var puzzle = start;
    BottlePuzzle? best;
    var bestScore = -1000000;
    final iterations = switch (difficulty) {
      BottleDifficulty.extreme => 105,
      BottleDifficulty.hard => 70,
      _ => (8 + level ~/ 2 + difficulty.index * 7).clamp(8, 45),
    };
    final samples = switch (difficulty) {
      BottleDifficulty.extreme => 145,
      BottleDifficulty.hard => 115,
      _ => 95,
    };
    for (var step = 0; step < iterations; step++) {
      final sources = <int>[
        for (var i = 0; i < puzzle.bottles.length; i++)
          if (i != puzzle.giantIndex && puzzle.bottles[i].isNotEmpty) i,
      ];
      final targets = <int>[
        for (var i = 0; i < puzzle.bottles.length; i++)
          if (i != puzzle.giantIndex &&
              puzzle.bottles[i].length < puzzle.capacities[i])
            i,
      ];
      if (sources.isEmpty || targets.isEmpty) {
        break;
      }
      final candidates = <BottlePuzzle>[];
      for (var attempt = 0; attempt < samples; attempt++) {
        final source = sources[random.nextInt(sources.length)];
        final target = targets[random.nextInt(targets.length)];
        if (source == target) {
          continue;
        }
        final from = puzzle.bottles[source];
        final top = from.last;
        var group = 0;
        for (var i = from.length - 1; i >= 0 && from[i] == top; i--) {
          group++;
        }
        final limit = min(
          group,
          puzzle.capacities[target] - puzzle.bottles[target].length,
        );
        if (limit == 0) {
          continue;
        }
        final count = 1 + random.nextInt(limit);
        final candidate = puzzle.copy();
        for (var j = 0; j < count; j++) {
          candidate.bottles[target].add(candidate.bottles[source].removeLast());
        }
        final reversed = candidate.copy();
        final back = reversed.pour(target, source);
        if (back != null && reversed.sameAs(puzzle) && !candidate.solved) {
          candidate.solution = [BottleMove(target, source), ...puzzle.solution];
          candidates.add(candidate);
        }
      }
      if (candidates.isEmpty) {
        break;
      }
      candidates.shuffle(random);
      candidates.sort((a, b) => _complexity(b).compareTo(_complexity(a)));
      puzzle = candidates[random.nextInt(min(5, candidates.length))];
      final score = _complexity(puzzle);
      if (score > bestScore) {
        best = puzzle;
        bestScore = score;
      }
    }
    return best ?? puzzle;
  }

  static int _complexity(BottlePuzzle puzzle) {
    var rich = 0;
    var nearlyUniform = 0;
    var sealed = 0;
    for (var i = 0; i < puzzle.bottles.length; i++) {
      final bottle = puzzle.bottles[i];
      if (bottle.isEmpty) {
        continue;
      }
      final groups = bottle.toSet().length;
      if (groups >= 3) {
        rich++;
      }
      if (groups == 2 && bottle.length >= 4) {
        final counts = <int, int>{};
        for (final color in bottle) {
          counts[color] = (counts[color] ?? 0) + 1;
        }
        if (counts.values.any((amount) => amount == 1)) {
          nearlyUniform++;
        }
      }
      if (puzzle.isSealed(i)) {
        sealed++;
      }
    }
    return puzzle.colorTransitions * 9 +
        puzzle.mixedBottleCount * 4 +
        rich * 14 -
        nearlyUniform * 8 -
        sealed * 6;
  }
}
