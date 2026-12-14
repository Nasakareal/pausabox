import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/cat_logic/cat_level.dart';

void main() {
  test('El tamaño aumenta gradualmente según dificultad y nivel', () {
    expect(CatDifficulty.easy.sizeFor(0), 4);
    expect(CatDifficulty.easy.sizeFor(20), 6);
    expect(CatDifficulty.medium.sizeFor(0), 6);
    expect(CatDifficulty.medium.sizeFor(24), 9);
    expect(CatDifficulty.hard.sizeFor(0), 8);
    expect(CatDifficulty.hard.sizeFor(35), 12);
  });

  test('Niveles sin gatos iniciales y con gatos solo en retos especiales', () {
    for (final difficulty in CatDifficulty.values) {
      for (var index = 0; index < 36; index++) {
        final level = CatLevelGenerator.generate(difficulty, index);
        expect(level.fixedPositions.length,
            index > 0 && (index + 1) % 12 == 0 ? 1 : 0);
      }
    }
  });

  test('Regiones conectadas, tamaño equilibrado y solución única', () {
    for (final difficulty in CatDifficulty.values) {
      for (final index in [0, 1, 3, 7, 11, 15, 24, 35, 60]) {
        final level = CatLevelGenerator.generate(difficulty, index);
        expect(level.size, difficulty.sizeFor(index));
        expect(level.regionsAreConnected, isTrue,
            reason: '${difficulty.name} ${index + 1}');
        expect(level.isComplete(level.solutionPositions), isTrue);
        expect(CatLevelGenerator.countSolutions(level), 1,
            reason: '${difficulty.name} ${index + 1}');
        final sizes = List<int>.generate(
            level.size,
            (color) => level.regions
                .expand((row) => row)
                .where((v) => v == color)
                .length);
        expect(sizes.every((count) => count > 0), isTrue);
        expect(sizes.reduce((a, b) => a > b ? a : b),
            lessThanOrEqualTo(level.size * 3));
      }
    }
  });

  test('Cada nivel se reproduce igual y los mapas cambian', () {
    for (final difficulty in CatDifficulty.values) {
      final a = CatLevelGenerator.generate(difficulty, 16);
      final b = CatLevelGenerator.generate(difficulty, 16);
      expect(a.regions, b.regions);
      expect(a.solution, b.solution);
      expect(a.fixedRows, b.fixedRows);

      final endlessA = CatLevelGenerator.generate(difficulty, 143);
      final endlessB = CatLevelGenerator.generate(difficulty, 143);
      expect(endlessA.regions, endlessB.regions);
      expect(endlessA.solution, endlessB.solution);
      expect(endlessA.fixedRows, endlessB.fixedRows);
    }
    final maps = <String>{};
    for (var index = 0; index < 8; index++) {
      final level = CatLevelGenerator.generate(CatDifficulty.hard, index);
      maps.add(level.regions.expand((row) => row).join(','));
    }
    expect(maps.length, greaterThanOrEqualTo(5));
  });

  test('Después del nivel 100 los mapas no entran en un ciclo visible', () {
    String normalizedRegions(CatLevel level) {
      final labels = <int, int>{};
      var nextLabel = 0;
      return level.regions.expand((row) => row).map((region) {
        return labels.putIfAbsent(region, () => nextLabel++);
      }).join(',');
    }

    for (final difficulty in CatDifficulty.values) {
      final layouts = <String>{};
      for (var index = 100; index < 130; index++) {
        final level = CatLevelGenerator.generate(difficulty, index);
        layouts.add(normalizedRegions(level));
        final regionSizes = List<int>.generate(
            level.size,
            (region) => level.regions
                .expand((row) => row)
                .where((value) => value == region)
                .length);
        expect(regionSizes.every((size) => size >= 2), isTrue,
            reason: '${difficulty.name} ${index + 1}');
        expect(level.regionsAreConnected, isTrue,
            reason: '${difficulty.name} ${index + 1}');
        expect(CatLevelGenerator.countSolutions(level), 1,
            reason: '${difficulty.name} ${index + 1}');
      }
      expect(layouts.length, greaterThanOrEqualTo(29),
          reason: '${difficulty.name}: demasiadas geometrías repetidas');
    }
  });
}
