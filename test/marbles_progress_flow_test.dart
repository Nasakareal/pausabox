import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pausabox/games/marbles/marbles_progress.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('la progresión avanza sin retroceder a niveles superados', () async {
    SharedPreferences.setMockInitialValues({
      'pb_canicas_v1_unlocked': 9,
      'pb_canicas_v1_best_score': 400,
    });
    expect(await MarblesProgress.unlockedLevel(), 9);
    await MarblesProgress.finish(9, 850);
    expect(await MarblesProgress.unlockedLevel(), 10);
    await MarblesProgress.finish(8, 990);
    expect(await MarblesProgress.unlockedLevel(), 10);
    await MarblesProgress.recordScore(1020);
    expect(await MarblesProgress.unlockedLevel(), 10);
    expect(await MarblesProgress.bestScore(), 1020);
  });
}
