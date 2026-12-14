import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pausabox/games/marbles/marbles_tournament.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Un triunfo genera una tabla simulada con seis participantes', () async {
    final result = await MarblesTournament.recordWin(1, 12000);
    expect(result.cup, 'COPA BRONCE');
    expect(result.round, 1);
    expect(result.completedRounds, 1);
    expect(result.standings.length, 6);
    expect(result.standings.where((entry) => entry.isPlayer).length, 1);
    expect(result.standings.map((entry) => entry.position).toList(),
        [1, 2, 3, 4, 5, 6]);
    expect(result.earnedPoints, MarblesTournament.pointsForScore(12000));
  });

  test('Repetir un nivel no da puntos duplicados', () async {
    final original = await MarblesTournament.recordWin(1, 5000);
    final replay = await MarblesTournament.recordWin(1, 3000);
    expect(replay.totalPoints, original.totalPoints);
    expect(replay.earnedPoints, 0);
    final improved = await MarblesTournament.recordWin(1, 20000);
    expect(improved.totalPoints, greaterThanOrEqualTo(original.totalPoints));
    expect(improved.totalPoints, lessThanOrEqualTo(315));
  });

  test('Se asciende al completar las ocho rondas de cada copa', () async {
    MarbleTournamentResult? current;
    for (var level = 1; level <= 8; level++) {
      current = await MarblesTournament.recordWin(level, 7500);
    }
    expect(current!.promoted, isTrue);
    expect(current.nextCup, 'COPA PLATA');
    expect(current.completedRounds, 8);
    final newCup = await MarblesTournament.recordWin(9, 6000);
    expect(newCup.cup, 'COPA PLATA');
    expect(newCup.completedRounds, 1);
    expect(newCup.promoted, isFalse);
  });

  test('Conserva los niveles anteriores desbloqueados de versiones previas',
      () async {
    SharedPreferences.setMockInitialValues({
      'pb_canicas_v1_unlocked': 10,
    });
    final result = await MarblesTournament.recordWin(10, 9000);
    expect(result.cup, 'COPA PLATA');
    expect(result.completedRounds, 2);
    expect(result.earnedPoints, greaterThan(0));
  });
}
