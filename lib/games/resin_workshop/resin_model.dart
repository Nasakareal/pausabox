import 'dart:math' as math;

class ResinMove {
  const ResinMove(this.chamber, this.pigment);
  final int chamber;
  final int pigment;
  List<int> toJson() => [chamber, pigment];
}

enum ResinMold { circle, heart, hexagon, shell }

class ResinDesign {
  ResinDesign._(this.level, this.mold, this.pigments, this.target);
  final int level;
  final ResinMold mold;
  final int pigments;
  final List<List<List<int>>> target;

  int get chambers => target.length;
  int get layers => target.first.length;
  int get doses => target.first.first.length;
  int get capacity => layers * doses;
  int get total => chambers * capacity;
  List<int> get supply {
    final counts = List<int>.filled(pigments, 0);
    for (final chamber in target) {
      for (final layer in chamber) {
        for (final pigment in layer) {
          counts[pigment]++;
        }
      }
    }
    return counts;
  }

  static ResinDesign forLevel(int level) {
    if (level < 1) throw ArgumentError.value(level);
    final mold = ResinMold.values[(level - 1) % ResinMold.values.length];
    final pigments = level < 7 ? 3 : 4;
    final chambers = level < 4
        ? 3
        : level < 10
        ? 4
        : 5;
    final layers = level < 3
        ? 2
        : level < 13
        ? 3
        : 4;
    final doses = level < 5 ? 1 : 2;
    final random = math.Random(level * 7919 + 1837);
    final target = List.generate(
      chambers,
      (c) => List.generate(layers, (l) {
        final first = level <= 4
            ? (c + l + level - 1) % pigments
            : random.nextInt(pigments);
        return List.generate(
          doses,
          (d) => d == 0 ? first : random.nextInt(pigments),
        );
      }),
    );
    for (var p = 0; p < pigments; p++) {
      final used = target.expand((c) => c).expand((l) => l).contains(p);
      if (!used) {
        for (final chamber in target) {
          var replaced = false;
          for (final layer in chamber) {
            for (var i = 0; i < layer.length; i++) {
              final old = layer[i];
              if (target
                      .expand((c) => c)
                      .expand((l) => l)
                      .where((v) => v == old)
                      .length >
                  1) {
                layer[i] = p;
                replaced = true;
                break;
              }
            }
            if (replaced) break;
          }
          if (replaced) break;
        }
      }
    }
    return ResinDesign._(
      level,
      mold,
      pigments,
      List<List<List<int>>>.unmodifiable(
        target.map(
          (c) => List<List<int>>.unmodifiable(
            c.map((l) => List<int>.unmodifiable(l)),
          ),
        ),
      ),
    );
  }
}

class ResinBoard {
  ResinBoard(this.design, [Iterable<ResinMove> moves = const []])
    : moves = List<ResinMove>.unmodifiable(moves);
  final ResinDesign design;
  final List<ResinMove> moves;

  List<int> contents(int chamber) => [
    for (final move in moves)
      if (move.chamber == chamber) move.pigment,
  ];
  List<int> get remaining {
    final result = design.supply;
    for (final move in moves) {
      result[move.pigment]--;
    }
    return result;
  }

  bool canPour(int chamber, int pigment) =>
      chamber >= 0 &&
      chamber < design.chambers &&
      pigment >= 0 &&
      pigment < design.pigments &&
      remaining[pigment] > 0 &&
      contents(chamber).length < design.capacity;
  ResinBoard pour(int chamber, int pigment) => canPour(chamber, pigment)
      ? ResinBoard(design, [...moves, ResinMove(chamber, pigment)])
      : this;
  ResinBoard undo() =>
      moves.isEmpty ? this : ResinBoard(design, moves.take(moves.length - 1));
  ResinBoard repair(int chamber) =>
      ResinBoard(design, moves.where((move) => move.chamber != chamber));
  List<int> layer(int chamber, int index) =>
      contents(chamber).skip(index * design.doses).take(design.doses).toList();
  bool layerCorrect(int chamber, int index) {
    final actual = layer(chamber, index)..sort();
    final expected = [...design.target[chamber][index]]..sort();
    return actual.length == expected.length &&
        List.generate(
          expected.length,
          (i) => actual[i] == expected[i],
        ).every((v) => v);
  }

  bool layerCompatible(int chamber, int index) {
    final expected = [...design.target[chamber][index]];
    for (final pigment in layer(chamber, index)) {
      if (!expected.remove(pigment)) return false;
    }
    return true;
  }

  int? get firstIncorrectChamber {
    for (var c = 0; c < design.chambers; c++) {
      for (var l = 0; l < design.layers; l++) {
        if (!layerCompatible(c, l)) return c;
      }
    }
    return null;
  }

  ResinMove? get nextHint {
    if (firstIncorrectChamber != null) return null;
    for (var c = 0; c < design.chambers; c++) {
      final l = contents(c).length ~/ design.doses;
      if (l >= design.layers) continue;
      final missing = [...design.target[c][l]];
      for (final pigment in layer(c, l)) {
        missing.remove(pigment);
      }
      for (final pigment in missing) {
        if (canPour(c, pigment)) return ResinMove(c, pigment);
      }
    }
    return null;
  }

  ResinBoard autoDose(int limit) {
    var result = this;
    for (var i = 0; i < limit; i++) {
      final hint = result.nextHint;
      if (hint == null) break;
      result = result.pour(hint.chamber, hint.pigment);
    }
    return result;
  }

  bool chamberCorrect(int chamber) => List.generate(
    design.layers,
    (l) => layerCorrect(chamber, l),
  ).every((v) => v);
  int get correctLayers => List.generate(
    design.chambers,
    (c) => List.generate(
      design.layers,
      (l) => layerCorrect(c, l) ? 1 : 0,
    ).fold<int>(0, (a, b) => a + b),
  ).fold<int>(0, (a, b) => a + b);
  bool get full => moves.length == design.total;
  bool get solved => full && correctLayers == design.chambers * design.layers;

  static ResinBoard restore(ResinDesign design, Object? raw) {
    var board = ResinBoard(design);
    if (raw is! List) return board;
    for (final item in raw) {
      if (item is! List ||
          item.length != 2 ||
          item[0] is! int ||
          item[1] is! int) {
        return ResinBoard(design);
      }
      final c = item[0] as int;
      final p = item[1] as int;
      if (!board.canPour(c, p)) return ResinBoard(design);
      board = board.pour(c, p);
    }
    return board;
  }
}
