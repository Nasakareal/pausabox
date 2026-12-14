import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pausabox/games/cat_logic/cat_level.dart';
import 'package:pausabox/games/cat_logic/cat_progress.dart';
import 'package:pausabox/games/cat_logic/cat_procedural_bank.dart';

String geometry(CatLevel level) {
  final n = level.size;
  final variants = <String>[];
  for (var twist = 0; twist < 8; twist++) {
    final transformed = List<int>.filled(n * n, -1);
    for (var row = 0; row < n; row++) {
      for (var col = 0; col < n; col++) {
        var r = row;
        var c = twist >= 4 ? n - 1 - col : col;
        for (var turn = 0; turn < twist % 4; turn++) {
          final old = r;
          r = c;
          c = n - 1 - old;
        }
        transformed[r * n + c] = level.regions[row][col];
      }
    }
    final normalized = <int, int>{};
    variants.add(transformed
        .map(
            (region) => normalized.putIfAbsent(region, () => normalized.length))
        .map((region) => String.fromCharCode(65 + region))
        .join());
  }
  variants.sort();
  return variants.first;
}

void verify(CatLevel level) {
  final n = level.size;
  expect(level.regionsAreConnected, isTrue);
  expect(level.isComplete(level.solutionPositions), isTrue);
  final sizes = List<int>.filled(n, 0);
  for (final row in level.regions) {
    expect(row.length, n);
    for (final region in row) {
      expect(region, inInclusiveRange(0, n - 1));
      sizes[region]++;
    }
  }
  expect(sizes.every((size) => size >= 2 && size <= 3 * n), isTrue);
  expect(
      CatLevelGenerator.countSolutions(CatLevel(
          regions: level.regions, solution: level.solution, fixedRows: {})),
      1);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('324 semillas procedurales distintas y con solución única', () {
    expect(catProceduralTemplates.length, 9);
    for (final entry in catProceduralTemplates.entries) {
      final n = entry.key;
      final shapes = <String>{};
      expect(entry.value.length, 36);
      for (final seed in entry.value) {
        final level = CatLevel(
          regions: List.generate(
              n,
              (r) => List.generate(
                  n, (c) => seed.regions.codeUnitAt(r * n + c) - 65)),
          solution: seed.solution,
          fixedRows: {},
        );
        verify(level);
        expect(shapes.add(geometry(level)), isTrue);
      }
    }
  });

  for (final difficulty in CatDifficulty.values) {
    test('${difficulty.name}: 60 niveles consecutivos sin geometrías repetidas',
        () {
      final shapes = <String>{};
      final solutions = <String>{};
      for (var index = 100; index < 160; index++) {
        final level = CatLevelGenerator.generate(difficulty, index);
        verify(level);
        expect(shapes.add(geometry(level)), isTrue,
            reason: 'Nivel ${index + 1}');
        solutions.add(level.solution.join(','));
      }
      expect(solutions.length, greaterThanOrEqualTo(30));
    });

    test('${difficulty.name}: los primeros 40 niveles no repiten formas', () {
      final shapes = <int, Set<String>>{};
      for (var index = 0; index < 40; index++) {
        final level = CatLevelGenerator.generate(difficulty, index);
        verify(level);
        expect(
            shapes
                .putIfAbsent(level.size, () => <String>{})
                .add(geometry(level)),
            isTrue);
      }
    });

    test('${difficulty.name}: niveles lejanos reproducibles y válidos', () {
      for (final index in [0, 5, 12, 25, 1000, 10000, 100000, 1000000]) {
        final a = CatLevelGenerator.generate(difficulty, index);
        final b = CatLevelGenerator.generate(difficulty, index);
        verify(a);
        expect(a.regions, b.regions);
        expect(a.solution, b.solution);
        expect(a.fixedRows, b.fixedRows);
      }
    });
  }

  test('conserva el tablero anterior y el progreso al actualizar', () async {
    const difficulty = CatDifficulty.easy;
    final legacy = CatLevelGenerator.generateLegacy(difficulty, 15);
    final board = List<int>.filled(legacy.size * legacy.size, 0);
    board[legacy.solutionPositions.first] = 2;
    SharedPreferences.setMockInitialValues({
      'pb_v5_easy_unlocked': 15,
      'pb_v5_easy_board_15': board.join(),
      'pb_v5_easy_hearts_15': 2,
    });
    final restored = await CatProgress.levelFor(difficulty, 15);
    expect(restored.regions, legacy.regions);
    expect(restored.solution, legacy.solution);
    expect(await CatProgress.load(difficulty, 15, board.length), board);
    expect(await CatProgress.loadHearts(difficulty, 15), 2);
    await CatProgress.complete(difficulty, 15);
    expect(await CatProgress.unlocked(difficulty), 16);
    final next = await CatProgress.levelFor(difficulty, 16);
    expect(next.regions, CatLevelGenerator.generate(difficulty, 16).regions);
    expect(
        (await CatProgress.levelFor(difficulty, 15)).regions, legacy.regions);
  });

  test('una instalación nueva conserva los niveles del generador nuevo',
      () async {
    SharedPreferences.setMockInitialValues({});
    const difficulty = CatDifficulty.medium;
    final first = await CatProgress.levelFor(difficulty, 0);
    expect(first.regions, CatLevelGenerator.generate(difficulty, 0).regions);
    await CatProgress.save(
        difficulty, 0, List.filled(first.size * first.size, 0));
    await CatProgress.complete(difficulty, 0);
    final reopened = await CatProgress.levelFor(difficulty, 0);
    expect(reopened.regions, first.regions);
    expect((await CatProgress.levelFor(difficulty, 1)).regions,
        CatLevelGenerator.generate(difficulty, 1).regions);
  });
}
