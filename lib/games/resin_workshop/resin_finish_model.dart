import 'dart:math' as math;

class ResinFinishTask {
  const ResinFinishTask(
    this.stage,
    this.index,
    this.chamber,
    this.angle,
    this.radius,
  );
  final int stage, index, chamber;
  final double angle, radius;
}

class ResinFinishWork {
  ResinFinishWork(
    this.level,
    this.chambers, {
    this.stage = 1,
    Set<int> completed = const {},
    this.assisted = 0,
    this.mistakes = 0,
  }) : completed = Set<int>.unmodifiable(completed);
  final int level, chambers, stage, assisted, mistakes;
  final Set<int> completed;
  late final List<ResinFinishTask> tasks = _buildTasks();
  List<ResinFinishTask> _buildTasks() {
    final count = stage == 1
        ? (level < 3
              ? 2
              : level < 9
              ? 3
              : 4)
        : stage == 2
        ? (level < 5 ? 2 : 3)
        : (level < 4 ? 2 : 3);
    final random = math.Random(level * 919 + stage * 31);
    return [
      for (var c = 0; c < chambers; c++)
        for (var i = 0; i < count; i++)
          ResinFinishTask(
            stage,
            c * count + i,
            c,
            (i + .5) / count * .8 +
                .1 +
                (stage == 1 ? (random.nextDouble() - .5) * .09 : 0),
            stage == 2
                ? .94
                : stage == 3
                ? (i.isEven ? .36 : .77)
                : .34 + ((i * .31 + random.nextDouble() * .17) % .52),
          ),
    ];
  }

  bool get done => completed.length == tasks.length;
  int? get next =>
      done ? null : tasks.firstWhere((t) => !completed.contains(t.index)).index;
  bool canTreat(int index) =>
      index >= 0 &&
      index < tasks.length &&
      !completed.contains(index) &&
      (stage != 2 || index == next);
  ResinFinishWork treat(int index) => !canTreat(index)
      ? this
      : ResinFinishWork(
          level,
          chambers,
          stage: stage,
          completed: {...completed, index},
          assisted: assisted,
          mistakes: mistakes,
        );
  ResinFinishWork miss([int count = 1]) => ResinFinishWork(
    level,
    chambers,
    stage: stage,
    completed: completed,
    assisted: assisted,
    mistakes: mistakes + count,
  );
  ResinFinishWork assist() => done
      ? this
      : ResinFinishWork(
          level,
          chambers,
          stage: stage,
          completed: tasks.map((t) => t.index).toSet(),
          assisted: assisted + 1,
          mistakes: mistakes,
        );
  ResinFinishWork advance() => !done || stage == 3
      ? this
      : ResinFinishWork(
          level,
          chambers,
          stage: stage + 1,
          assisted: assisted,
          mistakes: mistakes,
        );
  int get stars => mistakes <= 2
      ? 3
      : mistakes <= 6
      ? 2
      : 1;
}
