import 'dart:math' as math;
import 'paint_model.dart';
import 'belt_geometry.dart';

class SandRelease {
  const SandRelease(
    this.index,
    this.bucket,
    this.slot,
    this.start,
    this.travel, {
    this.origin,
    this.releaseSpread = spread,
  });
  final int index, slot;
  final int? origin;
  final double releaseSpread;
  final PaintBucket bucket;
  final double start, travel;
  static const spread = 78.0;
  double get end => start + releaseSpread + travel;
  double departure(int grain, int count) =>
      start + releaseSpread * (grain + .5) / count;
  double arrival(int grain, int count) => departure(grain, count) + travel;
  double arrived(double now, int count) =>
      ((now - start - travel) / releaseSpread * count + .5).floor().clamp(
        0,
        count,
      ) /
      count;
}

class SandAvalanche {
  SandAvalanche(this.start, this.end, List<int> before, List<int> after)
    : before = List<int>.unmodifiable(before),
      after = List<int>.unmodifiable(after);
  final double start, end;
  final List<int> before, after;
}

class SandFlow {
  SandFlow._(
    this.result,
    this.releases,
    this.byColumn,
    this.finishedAt,
    this.duration,
    this.entrySlot, {
    this.avalanches = const [],
  });
  final PaintBoard result;
  final List<SandRelease> releases;
  final List<List<SandRelease>> byColumn;
  final Map<int, double> finishedAt;
  final double duration;
  final int entrySlot;
  final List<SandAvalanche> avalanches;

  factory SandFlow.plan(
    PaintBoard selected,
    Map<int, int> slots,
    int entrySlot,
  ) {
    if (selected.puzzle.conveyor) return _planConveyor(selected, entrySlot);
    if (selected.puzzle.granular) {
      return _planGranular(selected, slots, entrySlot);
    }
    final result = selected.copy();
    final releases = <SandRelease>[];
    final columns = List.generate(
      selected.puzzle.width,
      (_) => <SandRelease>[],
    );
    final finished = <int, double>{};
    final lastArrival = <int, double>{};
    var clock = 92.0;
    var last = 150.0;
    while (true) {
      final drain = result.peekDrain(maxCells: 64);
      if (drain == null) break;
      for (final index in drain.indices) {
        final col = index % selected.puzzle.width;
        final row = index ~/ selected.puzzle.width;
        final prior = columns[col];
        final start = math.max(
          clock,
          prior.isEmpty
              ? 0.0
              : prior.last.start +
                    (selected.puzzle.fullCard ? SandRelease.spread : 13.0),
        );
        final travel = selected.puzzle.fullCard
            ? 190.0
            : 170.0 +
                  95.0 * (1 - row / math.max(1, selected.puzzle.height - 1));
        final event = SandRelease(
          index,
          drain.bucket,
          slots[drain.bucket.id]!,
          start,
          travel,
        );
        releases.add(event);
        prior.add(event);
        lastArrival[event.bucket.id] = math.max(
          lastArrival[event.bucket.id] ?? 0.0,
          event.end,
        );
        last = math.max(last, event.end);
        clock = selected.puzzle.fullCard
            ? clock + 1.5
            : start + (selected.puzzle.legacy ? 9 : 2.8);
      }
      result.applyDrain(drain);
      if (drain.full) {
        final end = lastArrival[drain.bucket.id]!;
        finished[drain.bucket.id] = end;
        last = math.max(last, end + 165);
      }
    }
    return SandFlow._(
      result,
      List.unmodifiable(releases),
      columns
          .map((c) => List<SandRelease>.unmodifiable(c))
          .toList(growable: false),
      Map.unmodifiable(finished),
      last,
      entrySlot,
    );
  }

  static SandFlow _planConveyor(PaintBoard selected, int entrySlot) {
    final result = selected.copy();
    final releases = <SandRelease>[];
    final columns = List.generate(
      selected.puzzle.width,
      (_) => <SandRelease>[],
    );
    final frames = <SandAvalanche>[];
    final finished = <int, double>{};
    final live = selected.puzzle.liveBelt;
    final ticks = result.sweepBelt(
      maxSteps: live ? result.liveSteps : null,
      onDrain: (step, bucket, slot, grains) {
        final start = step * BeltGeometry.stepMs.toDouble();
        for (var i = 0; i < grains.length; i++) {
          final grain = grains[i];
          final spacing = selected.puzzle.naturalSand
              ? 44.0
              : selected.puzzle.slowSand
              ? 85.0
              : live
              ? 24.0
              : BeltGeometry.spread;
          final travel = selected.puzzle.naturalSand
              ? 120.0
              : selected.puzzle.slowSand
              ? 150.0
              : live
              ? 105.0
              : BeltGeometry.travel;
          final releaseSpread = selected.puzzle.naturalSand
              ? 60.0
              : selected.puzzle.slowSand
              ? 65.0
              : live
              ? 28.0
              : BeltGeometry.spread;
          final event = SandRelease(
            grain.id,
            bucket,
            slot,
            start + 10 + i * spacing / grains.length,
            travel,
            origin: grain.origin,
            releaseSpread: releaseSpread,
          );
          releases.add(event);
          columns[grain.origin % selected.puzzle.width].add(event);
        }
        if (bucket.filled + grains.length == bucket.target) {
          finished[bucket.id] = releases.last.end;
        }
      },
      onFrame: (step, before, after) {
        final start = step * BeltGeometry.stepMs.toDouble();
        frames.add(
          SandAvalanche(start, start + BeltGeometry.stepMs, before, after),
        );
      },
    );
    if (live) result.prepareLiveBelt();
    return SandFlow._(
      result,
      List.unmodifiable(releases),
      columns
          .map((c) => List<SandRelease>.unmodifiable(c))
          .toList(growable: false),
      Map.unmodifiable(finished),
      ticks == 0 ? 150.0 : ticks * BeltGeometry.stepMs.toDouble(),
      entrySlot,
      avalanches: List.unmodifiable(frames),
    );
  }

  static SandFlow _planGranular(
    PaintBoard selected,
    Map<int, int> slots,
    int entrySlot,
  ) {
    final result = selected.copy();
    final releases = <SandRelease>[];
    final columns = List.generate(
      selected.puzzle.width,
      (_) => <SandRelease>[],
    );
    final frames = <SandAvalanche>[];
    final finished = <int, double>{};
    final lastArrival = <int, double>{};
    final density = selected.puzzle.fineSand ? 4 : 1;
    final batchSize = 48 * density;
    var clock = 62.0;
    var last = 150.0;
    while (true) {
      final before = result.grainPositions;
      var count = 0;
      while (count < batchSize) {
        final drain = result.peekDrain(maxCells: batchSize - count);
        if (drain == null) break;
        for (var i = 0; i < drain.indices.length; i++) {
          final origin = drain.origins[i];
          final event = SandRelease(
            drain.indices[i],
            drain.bucket,
            slots[drain.bucket.id]!,
            clock + 32 + count * .85 / density,
            170,
            origin: origin,
            releaseSpread: 40,
          );
          releases.add(event);
          columns[origin % selected.puzzle.width].add(event);
          lastArrival[event.bucket.id] = math.max(
            lastArrival[event.bucket.id] ?? 0.0,
            event.end,
          );
          last = math.max(last, event.end);
          count++;
        }
        result.applyDrain(drain);
        if (drain.full) {
          final end = lastArrival[drain.bucket.id]!;
          finished[drain.bucket.id] = end;
          last = math.max(last, end + 165);
        }
      }
      if (count == 0) break;
      final end = clock + 118;
      frames.add(SandAvalanche(clock, end, before, result.grainPositions));
      clock = end;
      last = math.max(last, end);
    }
    return SandFlow._(
      result,
      List.unmodifiable(releases),
      columns
          .map((c) => List<SandRelease>.unmodifiable(c))
          .toList(growable: false),
      Map.unmodifiable(finished),
      last,
      entrySlot,
      avalanches: List.unmodifiable(frames),
    );
  }

  double arrivedFor(int id, double now, int grains) {
    var total = 0.0;
    for (final event in releases) {
      if (event.bucket.id == id) total += event.arrived(now, grains);
    }
    return total;
  }

  double collectedAt(double now, int grains) {
    var total = 0.0;
    for (final event in releases) {
      total += event.arrived(now, grains);
    }
    return total;
  }
}
