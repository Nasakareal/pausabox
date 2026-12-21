bool shouldShowMarblesInterstitial(
  int consecutiveWins, {
  bool rewardedUsed = false,
}) => consecutiveWins > 0 && consecutiveWins % 4 == 0 && !rewardedUsed;

class MarblesAdStreak {
  int _wins = 0;

  int get consecutiveWins => _wins;

  bool recordWin({bool rewardedUsed = false}) {
    _wins++;
    return shouldShowMarblesInterstitial(_wins, rewardedUsed: rewardedUsed);
  }

  void recordLoss() => _wins = 0;
}
