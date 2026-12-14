class BeltGeometry {
  static const int steps = 48;
  static const int stepMs = 240;
  static const int periodMs = steps * stepMs;
  static const int batch = 40;
  static const int slowBatch = 55;
  static const int slowSteps = 24;
  static const int slowPeriodMs = slowSteps * stepMs;
  static const double width = 360;
  static const double artLeft = 12;
  static const double artWidth = 336;
  static const double captureRadius = 10;
  static const double travel = 145;
  static const double spread = 42;

  static double center(int slot, double ms, {bool slow = false}) =>
      (28 + slot * 38 - ms * width / (slow ? slowPeriodMs : periodMs)) % width;

  static (int, int) columns(
    int slot,
    int tick,
    int columns, {
    bool slow = false,
  }) {
    final x = center(slot, tick * stepMs + stepMs * .5, slow: slow);
    final radius = slow ? 16.0 : captureRadius;
    final cell = artWidth / columns;
    final first = ((x - radius - artLeft) / cell - .5)
        .ceil()
        .clamp(0, columns)
        .toInt();
    final last = ((x + radius - artLeft) / cell - .5)
        .floor()
        .clamp(-1, columns - 1)
        .toInt();
    return (first, last);
  }
}
