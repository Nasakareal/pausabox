import 'cat_level.dart';

class CatLives {
  const CatLives._();

  static const int maximum = 3;

  static bool isMistake(CatLevel level, int cell, int mark) {
    if (mark == 1) return false;
    if (mark == 2) return !level.solutionPositions.contains(cell);
    return false;
  }

  static int afterMistake(int current) =>
      (current - 1).clamp(0, maximum).toInt();
}
