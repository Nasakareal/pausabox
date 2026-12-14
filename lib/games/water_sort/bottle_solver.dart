import 'bottle_puzzle.dart';

BottlePuzzle generateBottleBoard((int, BottleDifficulty) request) =>
    BottlePuzzle.create(request.$1, difficulty: request.$2);

class BottleHint {
  const BottleHint(this.move, {this.exhausted = false});
  final BottleMove? move;
  final bool exhausted;
}

BottleHint findBottleHint(BottlePuzzle board) {
  if (board.solved) return const BottleHint(null);
  final visited = <String, int>{};
  var budget = 18000;
  final clock = Stopwatch()..start();
  bool exhausted = false;
  String key(BottlePuzzle state) {
    final normal = <String>[];
    String giant = '';
    for (var i = 0; i < state.bottles.length; i++) {
      final value = state.bottles[i].join(',');
      if (i == state.giantIndex) {
        giant = value;
      } else {
        normal.add(value);
      }
    }
    normal.sort();
    return '$giant|${normal.join(';')}';
  }

  bool search(BottlePuzzle state, int depth) {
    if (state.solved) return true;
    if (--budget <= 0 || clock.elapsedMilliseconds > 850) {
      exhausted = true;
      return false;
    }
    if (depth <= 0) return false;
    final k = key(state);
    if ((visited[k] ?? -1) >= depth) return false;
    visited[k] = depth;
    for (final entry in _choices(state)) {
      if (search(entry.$2, depth - 1)) return true;
      if (exhausted) break;
    }
    return false;
  }

  final depth = (board.colorTransitions * 2 + board.bottles.length * 2 + 12)
      .clamp(20, 150)
      .toInt();
  for (final entry in _choices(board)) {
    if (search(entry.$2, depth)) return BottleHint(entry.$1);
    if (exhausted) break;
  }
  return BottleHint(null, exhausted: true);
}

List<(BottleMove, BottlePuzzle, int)> _choices(BottlePuzzle board) {
  final choices = <(BottleMove, BottlePuzzle, int)>[];
  final seenSources = <String>{};
  for (var i = 0; i < board.bottles.length; i++) {
    final source = board.bottles[i];
    if (source.isEmpty || board.isSealed(i)) continue;
    if (!seenSources.add('${i == board.giantIndex}:${source.join(',')}')) {
      continue;
    }
    final seenTargets = <String>{};
    for (var j = 0; j < board.bottles.length; j++) {
      if (!board.canPour(i, j)) continue;
      final target = board.bottles[j];
      if (target.isEmpty &&
          j != board.giantIndex &&
          i != board.giantIndex &&
          source.toSet().length == 1) {
        continue;
      }
      if (!seenTargets.add('${j == board.giantIndex}:${target.join(',')}')) {
        continue;
      }
      final next = board.copy();
      final pour = next.pour(i, j)!;
      final score =
          (next.sealedCount - board.sealedCount) * 50 +
          (board.colorTransitions - next.colorTransitions) * 15 +
          (next.bottles[i].isEmpty ? 10 : 0) +
          (target.isNotEmpty ? 8 : 0) +
          (j == board.giantIndex ? 24 : 0) +
          pour.amount;
      choices.add((BottleMove(i, j), next, score));
    }
  }
  choices.sort((a, b) => b.$3.compareTo(a.$3));
  return choices;
}
