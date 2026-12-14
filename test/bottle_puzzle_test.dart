import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/water_sort/bottle_puzzle.dart';

void main() {
  test('todos los modos generan niveles válidos y reproducibles', () {
    for (final mode in BottleDifficulty.values) {
      for (var level = 1; level <= 70; level++) {
        final puzzle = BottlePuzzle.create(level, difficulty: mode);
        final again = BottlePuzzle.create(level, difficulty: mode);
        expect(puzzle.valid, isTrue, reason: '${mode.name} $level');
        expect(puzzle.solved, isFalse, reason: '${mode.name} $level');
        expect(puzzle.sameAs(again), isTrue, reason: '${mode.name} $level');
        expect(puzzle.normalCapacity, mode.layersAt(level));
        expect(puzzle.bottles.length, lessThanOrEqualTo(30));
        expect(puzzle.colorCount,
            inInclusiveRange(mode.firstColors, mode.lastColors));
        if (puzzle.hasGiant) {
          expect(
              puzzle.capacities[puzzle.giantIndex!], puzzle.normalCapacity * 2);
          expect(puzzle.bottles[puzzle.giantIndex!], isEmpty);
        }
      }
    }
  });

  test('los niveles grandes repiten colores sin inventar tonos nuevos', () {
    for (final mode in [BottleDifficulty.hard, BottleDifficulty.extreme]) {
      for (final level in [1, 20, 45, 70]) {
        final puzzle = BottlePuzzle.create(level, difficulty: mode);
        expect(puzzle.valid, isTrue);
        expect(puzzle.colorCount, lessThanOrEqualTo(9));
        expect(puzzle.filledBottleEquivalents, greaterThan(puzzle.colorCount));
        expect(puzzle.bottles.length, lessThanOrEqualTo(30));
        final quantities = List<int>.filled(puzzle.colorCount, 0);
        for (final row in puzzle.bottles) {
          for (final color in row) {
            quantities[color]++;
          }
        }
        final minCopies =
            (puzzle.filledBottleEquivalents / puzzle.colorCount).ceil();
        expect(
            quantities
                .any((count) => count >= puzzle.normalCapacity * minCopies),
            isTrue);
      }
    }
  });

  test('dos botellas completas del mismo color también cuentan como resueltas',
      () {
    final puzzle = BottlePuzzle([
      [0, 0, 0, 0],
      [0, 0, 0, 0],
      [1, 1, 1, 1],
      [2, 2, 2, 2],
      [],
      [],
    ], capacities: [
      4,
      4,
      4,
      4,
      4,
      4
    ], colorCount: 3);
    expect(puzzle.valid, isTrue);
    expect(puzzle.bonusBottleCount, 0);
    expect(puzzle.solved, isTrue);
  });

  test('la progresión activa capacidades de 4, 5 y 6 capas', () {
    expect(BottleDifficulty.easy.layersAt(1), 4);
    expect(BottleDifficulty.easy.layersAt(12), 5);
    expect(BottleDifficulty.easy.layersAt(30), 6);
    expect(BottleDifficulty.medium.layersAt(6), 5);
    expect(BottleDifficulty.medium.layersAt(18), 6);
    expect(BottleDifficulty.hard.layersAt(1), 5);
    expect(BottleDifficulty.hard.layersAt(6), 6);
    expect(BottleDifficulty.extreme.layersAt(1), 6);
  });

  test('los niveles MEGA escalan a 8, 10 y 12 capas', () {
    final easy = BottlePuzzle.create(5, difficulty: BottleDifficulty.easy);
    final medium = BottlePuzzle.create(15, difficulty: BottleDifficulty.medium);
    final extreme =
        BottlePuzzle.create(2, difficulty: BottleDifficulty.extreme);
    expect(easy.giantCapacity, 8);
    expect(medium.giantCapacity, 10);
    expect(extreme.giantCapacity, 12);
    expect(easy.valid && medium.valid && extreme.valid, isTrue);
    for (final puzzle in [easy, medium, extreme]) {
      final giant = puzzle.giantIndex!;
      final wrong = puzzle.bottles
          .indexWhere((row) => row.isNotEmpty && row.last != puzzle.giantColor);
      expect(wrong, isNot(-1));
      expect(puzzle.pour(wrong, giant), isNull);
    }
  });

  test('una MEGA necesita completarse aunque los demás estén ordenados', () {
    final puzzle = BottlePuzzle([
      [0, 0, 0, 0],
      [0, 0, 0, 0],
      [1, 1, 1, 1],
      [2, 2, 2, 2],
      [],
      [],
      [],
    ], capacities: [
      4,
      4,
      4,
      4,
      4,
      4,
      8
    ], giantColor: 0, colorCount: 3);
    expect(puzzle.valid, isTrue);
    expect(puzzle.solved, isFalse);
    expect(puzzle.pour(0, 6)?.amount, 4);
    expect(puzzle.solved, isFalse);
    expect(puzzle.pour(1, 6)?.amount, 4);
    expect(puzzle.solved, isTrue);
  });

  test('una botella completa de seis capas permanece sellada', () {
    final puzzle = BottlePuzzle([
      [0, 0, 0, 0, 0, 0],
      [1, 1, 1, 1, 1, 1],
      [2, 2, 2, 2, 2, 2],
      [],
      [],
    ], capacities: [
      6,
      6,
      6,
      6,
      6
    ], colorCount: 3);
    expect(puzzle.valid, isTrue);
    expect(puzzle.isSealed(0), isTrue);
    expect(puzzle.pour(0, 3), isNull);
    expect(puzzle.bottles[3], isEmpty);
    expect(puzzle.pour(1, 3), isNull);
    expect(puzzle.valid, isTrue);
  });

  test('hasta cuatro videos desbloquean cuatro botellas y no una quinta', () {
    final puzzle = BottlePuzzle.create(12, difficulty: BottleDifficulty.easy);
    final originalCount = puzzle.bottles.length;
    expect(puzzle.canAddRewardBottle, isTrue);
    expect(puzzle.addRewardBottle(), isTrue);
    expect(puzzle.valid, isTrue);
    expect(puzzle.bottles.length, originalCount + 1);
    expect(puzzle.capacities.last, 5);
    expect(puzzle.addRewardBottle(), isTrue);
    expect(puzzle.bonusBottleCount, 2);
    expect(puzzle.valid, isTrue);
    expect(puzzle.bottles.length, originalCount + 2);
    expect(puzzle.addRewardBottle(), isTrue);
    expect(puzzle.addRewardBottle(), isTrue);
    expect(puzzle.bonusBottleCount, 4);
    expect(puzzle.bottles.length, originalCount + 4);
    expect(puzzle.addRewardBottle(), isFalse);
    expect(puzzle.bottles.length, originalCount + 4);
    expect(puzzle.copy().sameAs(puzzle), isTrue);
  });

  test('botella terminada queda sellada y no puede volver a verter', () {
    final puzzle = BottlePuzzle([
      [0, 0, 0, 0],
      [1, 1, 1, 2],
      [2, 2, 2, 1],
      [],
      [],
    ], capacities: [
      4,
      4,
      4,
      4,
      4
    ], colorCount: 3);
    expect(puzzle.isSealed(0), isTrue);
    expect(puzzle.isSealed(1), isFalse);
    expect(puzzle.pour(0, 3), isNull);
    expect(puzzle.pour(1, 3)?.amount, 1);
    expect(puzzle.isSealed(3), isFalse);
  });

  test('una botella del color MEGA no se sella antes de llenarla', () {
    final puzzle = BottlePuzzle([
      [0, 0, 0, 0],
      [0, 0, 0, 0],
      [1, 1, 1, 1],
      [2, 2, 2, 2],
      [],
      [],
      [],
    ], capacities: [
      4,
      4,
      4,
      4,
      4,
      4,
      8
    ], giantColor: 0, colorCount: 3);
    expect(puzzle.isSealed(0), isFalse);
    expect(puzzle.pour(0, 6)?.amount, 4);
    expect(puzzle.pour(1, 6)?.amount, 4);
    expect(puzzle.isSealed(6), isTrue);
    expect(puzzle.pour(6, 0), isNull);
    expect(puzzle.solved, isTrue);
  });

  test('extremo reparte los colores en botellas mezcladas', () {
    for (final level in [1, 2, 10, 20, 40, 70]) {
      final puzzle =
          BottlePuzzle.create(level, difficulty: BottleDifficulty.extreme);
      expect(puzzle.mixedBottleCount, greaterThan(10), reason: '$level');
      expect(puzzle.colorTransitions, greaterThan(15), reason: '$level');
    }
  });

  test('vertidos válidos solo al mismo color o botella vacía', () {
    final puzzle = BottlePuzzle([
      [0, 0, 1, 1],
      [1, 1, 0, 0],
      [],
      [],
    ]);
    expect(puzzle.pour(0, 1), isNull);
    expect(puzzle.pour(0, 2)?.amount, 2);
    expect(puzzle.bottles[0], [0, 0]);
    expect(puzzle.bottles[2], [1, 1]);
    expect(puzzle.pour(1, 0)?.amount, 2);
    expect(puzzle.bottles[0], [0, 0, 0, 0]);
    expect(puzzle.pour(2, 0), isNull);
    expect(puzzle.pour(-1, 2), isNull);
    expect(puzzle.pour(0, 99), isNull);
  });
}
