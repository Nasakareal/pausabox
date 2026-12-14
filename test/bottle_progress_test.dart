import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pausabox/games/water_sort/bottle_progress.dart';
import 'package:pausabox/games/water_sort/bottle_puzzle.dart';

void main() {
  test('el progreso continúa separado por dificultad desde v7', () async {
    SharedPreferences.setMockInitialValues({'pb_water_v1_level': 8});
    expect(await BottleProgress.currentLevel(BottleDifficulty.easy), 8);
    expect(await BottleProgress.currentLevel(BottleDifficulty.extreme), 1);
    final puzzle = BottlePuzzle.create(1, difficulty: BottleDifficulty.extreme);
    await BottleProgress.save(1, puzzle, 5, BottleDifficulty.extreme);
    final restored = await BottleProgress.load(1, BottleDifficulty.extreme);
    expect(restored?.sameAs(puzzle), isTrue);
    expect(await BottleProgress.moves(1, BottleDifficulty.extreme), 5);
    await BottleProgress.complete(1, 5, BottleDifficulty.extreme);
    expect(await BottleProgress.currentLevel(BottleDifficulty.extreme), 2);
    expect(await BottleProgress.currentLevel(BottleDifficulty.easy), 8);
  });

  test('se guarda una botella adicional para seguir tras cerrar el juego',
      () async {
    SharedPreferences.setMockInitialValues({});
    const mode = BottleDifficulty.extreme;
    final board = BottlePuzzle.create(2, difficulty: mode);
    expect(board.addRewardBottle(), isTrue);
    await BottleProgress.save(2, board, 17, mode);
    final restored = await BottleProgress.load(2, mode);
    expect(restored, isNotNull);
    expect(restored!.bonusBottleCount, 1);
    expect(restored.normalCapacity, 6);
    expect(restored.giantCapacity, 12);
    expect(restored.sameAs(board), isTrue);
    expect(await BottleProgress.moves(2, mode), 17);
  });

  test('cuatro botellas ganadas se conservan al reanudar', () async {
    SharedPreferences.setMockInitialValues({});
    const mode = BottleDifficulty.extreme;
    final puzzle = BottlePuzzle.create(22, difficulty: mode);
    for (var n = 0; n < 4; n++) {
      expect(puzzle.addRewardBottle(), isTrue);
    }
    expect(puzzle.addRewardBottle(), isFalse);
    await BottleProgress.save(22, puzzle, 29, mode);
    final restored = await BottleProgress.load(22, mode);
    expect(restored, isNotNull);
    expect(restored!.bonusBottleCount, 4);
    expect(restored.valid, isTrue);
    expect(restored.sameAs(puzzle), isTrue);
  });

  test('recupera una partida v9 con 20 colores y su botella recompensada',
      () async {
    SharedPreferences.setMockInitialValues({});
    const mode = BottleDifficulty.extreme;
    final board = List<List<int>>.generate(20, (i) => List<int>.filled(6, i));
    board[0][5] = 1;
    board[1][5] = 0;
    board.addAll([<int>[], <int>[]]);
    final previousVersion = BottlePuzzle(board,
        capacities: List<int>.filled(22, 6), colorCount: 20);
    expect(previousVersion.valid, isTrue);
    expect(previousVersion.solved, isFalse);
    expect(previousVersion.addRewardBottle(), isTrue);
    await BottleProgress.save(1, previousVersion, 11, mode);
    final restored = await BottleProgress.load(1, mode);
    expect(restored?.sameAs(previousVersion), isTrue);
    expect(restored?.bonusBottleCount, 1);
    expect(await BottleProgress.moves(1, mode), 11);
  });

  test('una partida de v8 con cuatro capas sigue siendo recuperable', () async {
    SharedPreferences.setMockInitialValues({});
    const mode = BottleDifficulty.extreme;
    final oldBoard =
        List<List<int>>.generate(20, (i) => [i, i, (i + 1) % 20, (i + 1) % 20])
          ..addAll([<int>[], <int>[]]);
    final old = BottlePuzzle(oldBoard, colorCount: 20);
    expect(old.valid, isTrue);
    await BottleProgress.save(1, old, 4, mode);
    final restored = await BottleProgress.load(1, mode);
    expect(restored?.normalCapacity, 4);
    expect(restored?.sameAs(old), isTrue);
  });
}
