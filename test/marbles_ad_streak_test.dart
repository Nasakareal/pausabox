import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/marbles/marbles_ad_streak.dart';

void main() {
  test('Canicas intenta un anuncio en cada victoria', () {
    final streak = MarblesAdStreak();
    final adWins = <int>[];
    for (var win = 1; win <= 12; win++) {
      if (streak.recordWin()) adWins.add(win);
    }
    expect(adWins, <int>[1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]);
    expect(streak.consecutiveWins, 12);
  });

  test('Una derrota rompe la racha de Canicas', () {
    final streak = MarblesAdStreak();
    for (var i = 0; i < 4; i++) {
      expect(streak.recordWin(), isTrue);
    }
    streak.recordLoss();
    expect(streak.consecutiveWins, 0);
    for (var i = 0; i < 4; i++) {
      expect(streak.recordWin(), isTrue);
    }
    expect(streak.recordWin(), isTrue);
  });

  test('Canicas no intercala anuncio si ya uso uno recompensado', () {
    final streak = MarblesAdStreak();
    expect(streak.recordWin(rewardedUsed: true), isFalse);
    expect(streak.recordWin(), isTrue);
  });
}
