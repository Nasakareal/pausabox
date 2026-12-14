import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/cat_logic/cat_level.dart';
import 'package:pausabox/games/cat_logic/cat_lives.dart';

void main() {
  test('Solo los gatos mal colocados consumen corazones', () {
    final level = CatLevelGenerator.generate(CatDifficulty.easy, 0);
    final correctCat = level.solutionPositions.first;
    final other = List<int>.generate(level.size * level.size, (i) => i)
        .firstWhere((i) => !level.solutionPositions.contains(i));
    expect(CatLives.isMistake(level, correctCat, 1), false);
    expect(CatLives.isMistake(level, correctCat, 2), false);
    expect(CatLives.isMistake(level, other, 2), true);
    expect(CatLives.isMistake(level, other, 1), false);
    expect(CatLives.isMistake(level, other, 0), false);
  });

  test('Tres errores consumen tres corazones y nunca baja de cero', () {
    var lives = CatLives.maximum;
    lives = CatLives.afterMistake(lives);
    expect(lives, 2);
    lives = CatLives.afterMistake(lives);
    expect(lives, 1);
    lives = CatLives.afterMistake(lives);
    expect(lives, 0);
    expect(CatLives.afterMistake(lives), 0);
  });
}
