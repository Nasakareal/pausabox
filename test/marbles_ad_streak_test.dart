import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/marbles/marbles_ad_streak.dart';

void main() {
  test('Canicas solo intenta anuncios cada cuatro victorias', () {
    final streak = MarblesAdStreak();
    final adWins = <int>[];
    for (var win = 1; win <= 12; win++) {
      if (streak.recordWin()) adWins.add(win);
    }
    expect(adWins, <int>[4, 8, 12]);
    expect(streak.consecutiveWins, 12);
  });

  test('Una derrota reinicia el contador de Canicas', () {
    final streak = MarblesAdStreak();
    for (var i = 0; i < 3; i++) {
      expect(streak.recordWin(), isFalse);
    }
    streak.recordLoss();
    expect(streak.consecutiveWins, 0);
    for (var i = 0; i < 3; i++) {
      expect(streak.recordWin(), isFalse);
    }
    expect(streak.recordWin(), isTrue);
  });

  test('Un recompensado sustituye al intersticial en Canicas', () {
    final streak = MarblesAdStreak();
    for (var i = 0; i < 3; i++) {
      expect(streak.recordWin(), isFalse);
    }
    expect(streak.recordWin(rewardedUsed: true), isFalse);
    expect(streak.recordWin(), isFalse);
    expect(streak.recordWin(), isFalse);
    expect(streak.recordWin(), isFalse);
    expect(streak.recordWin(), isTrue);
  });
}
