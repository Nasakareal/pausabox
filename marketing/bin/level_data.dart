import 'dart:io';

import 'package:pausabox/games/cat_logic/cat_level.dart';
import 'package:pausabox/games/gatekeeper/gate_model.dart';
import 'package:pausabox/games/gatekeeper/hospital_model.dart';
import 'package:pausabox/games/water_sort/bottle_puzzle.dart';

void main() {
  final cats = CatLevelGenerator.generate(CatDifficulty.easy, 0);
  stdout.writeln('cats=${cats.solution}');
  final water = BottlePuzzle.create(1, difficulty: BottleDifficulty.easy);
  stdout.writeln('water=${water.bottles} capacities=${water.capacities}');
  stdout.writeln('moves=${_solve(water)}');
  for (var i = 0; i < GateGenerator.rulesFor(1).visitors; i++) {
    final visitor = GateGenerator.generate(1, i);
    stdout.writeln(
        'gate[$i]=${visitor.shouldAllow} ${visitor.visitor.spokenName} ${visitor.rejectionReasons}');
  }
  for (var i = 0; i < HospitalGenerator.rulesFor(1).visitors; i++) {
    final visitor = HospitalGenerator.generate(1, i);
    stdout.writeln(
        'hospital[$i]=${visitor.shouldAllow} ${visitor.visitor.name} ${visitor.rejectionReasons}');
  }
}

List<(int, int)> _solve(BottlePuzzle initial) {
  final queue = <(BottlePuzzle, List<(int, int)>)>[(initial, const [])];
  final seen = <String>{_key(initial)};
  for (var head = 0; head < queue.length; head++) {
    final (puzzle, path) = queue[head];
    if (puzzle.solved) return path;
    for (var from = 0; from < puzzle.bottles.length; from++) {
      for (var to = 0; to < puzzle.bottles.length; to++) {
        if (from == to) continue;
        final next = puzzle.copy();
        if (next.pour(from, to) == null) continue;
        final key = _key(next);
        if (seen.add(key)) queue.add((next, [...path, (from, to)]));
      }
    }
  }
  return const [];
}

String _key(BottlePuzzle puzzle) =>
    puzzle.bottles.map((bottle) => bottle.join(',')).join('|');
