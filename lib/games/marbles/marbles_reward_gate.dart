enum MarblesRewardType { continueGame, bomb, freeze }

class MarblesRewardGate {
  MarblesRewardGate(this.level);

  int level;
  int _usedMask = 0;

  static int bitFor(MarblesRewardType type) => 1 << type.index;

  int get usedMask => _usedMask;
  bool availableFor(MarblesRewardType type) => (_usedMask & bitFor(type)) == 0;

  bool claim(MarblesRewardType type) {
    if (!availableFor(type)) return false;
    _usedMask |= bitFor(type);
    return true;
  }

  void restore(int target, int usedMask) {
    level = target;
    _usedMask = usedMask & 0x07;
  }

  void changeLevel(int target) {
    if (level == target) return;
    level = target;
    _usedMask = 0;
  }
}
