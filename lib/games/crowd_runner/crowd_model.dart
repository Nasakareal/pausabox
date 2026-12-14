import 'dart:math' as math;

enum CrowdOp { add, subtract, multiply, divide }

class CrowdGate {
  const CrowdGate(this.op, this.value);
  final CrowdOp op;
  final int value;
  String get label =>
      '${switch (op) {
        CrowdOp.add => '+',
        CrowdOp.subtract => '−',
        CrowdOp.multiply => '×',
        CrowdOp.divide => '÷',
      }}$value';
  bool get positive => op == CrowdOp.add || op == CrowdOp.multiply;
  int apply(int count) => (switch (op) {
    CrowdOp.add => count + value,
    CrowdOp.subtract => count - value,
    CrowdOp.multiply => count * value,
    CrowdOp.divide => count ~/ value,
  }).clamp(0, 999).toInt();
}

class CrowdWave {
  CrowdWave.gates(
    this.distance,
    CrowdGate left,
    CrowdGate right, {
    this.supplyLane,
  }) : gates = [left, right],
       enemies = const [0, 0],
       boss = false;
  CrowdWave.battle(this.distance, int left, int right, {this.boss = false})
    : gates = const [],
      enemies = [left, right],
      supplyLane = null;
  final double distance;
  final List<CrowdGate> gates;
  final List<int> enemies;
  final bool boss;
  final int? supplyLane;
  bool get isGate => gates.isNotEmpty;
  int apply(int count, int lane) =>
      isGate ? gates[lane].apply(count) : math.max(0, count - enemies[lane]);
}

class CrowdStage {
  const CrowdStage(this.level, this.start, this.waves);
  final int level, start;
  final List<CrowdWave> waves;
  double get finish => waves.last.distance + 9;
  static CrowdStage generate(int level) {
    final r = math.Random(level * 7159 + 821);
    final waves = <CrowdWave>[];
    final start = level == 1 ? 8 : 8 + r.nextInt(7);
    var best = start;
    var z = 16.0;
    final groups = 5 + math.min(4, level ~/ 8);
    final layout = (math.max(1, level) - 1) % 4;
    CrowdGate bonus() => r.nextBool()
        ? CrowdGate(CrowdOp.add, 7 + r.nextInt(16))
        : CrowdGate(CrowdOp.multiply, 2 + r.nextInt(2));
    CrowdGate penalty() => r.nextBool()
        ? CrowdGate(CrowdOp.subtract, 3 + r.nextInt(12))
        : CrowdGate(CrowdOp.divide, 2 + r.nextInt(2));
    for (var i = 0; i < groups; i++) {
      CrowdGate a = bonus();
      CrowdGate b = i % 3 == 1 ? bonus() : penalty();
      if (i % 3 == 1) {
        a = CrowdGate(CrowdOp.add, 12 + r.nextInt(25));
        b = CrowdGate(CrowdOp.multiply, 2);
      }
      if (level == 1 && i == 0) {
        a = const CrowdGate(CrowdOp.add, 12);
        b = const CrowdGate(CrowdOp.subtract, 5);
      }
      if (i == 2) {
        b = CrowdGate(CrowdOp.divide, 2 + r.nextInt(2));
      }
      if (r.nextBool()) {
        final t = a;
        a = b;
        b = t;
      }
      final cache = level >= 3 && a.positive && b.positive
          ? (a.apply(best) <= b.apply(best) ? 0 : 1)
          : null;
      waves.add(CrowdWave.gates(z, a, b, supplyLane: cache));
      best = math.max(a.apply(best), b.apply(best));
      z += layout == 0 ? 12.0 : 10.0 + (i * 3 + layout * 2) % 7;
      final hasBattle = switch (layout) {
        1 => i % 2 == 0 && i > 0,
        2 => i % 3 != 0,
        3 => i % 3 == 1 || i == groups - 1,
        _ => i % 2 == 1,
      };
      if (hasBattle) {
        final fraction =
            .27 + math.min(.35, level / 160) + r.nextDouble() * .15;
        final low = math.max(1, (best * fraction).floor());
        final high = math.max(low + 1, (best * (fraction + .24)).floor());
        final left = r.nextBool() ? low : high;
        waves.add(CrowdWave.battle(z, left, left == low ? high : low));
        best -= low;
        z += layout == 0 ? 14.0 : 12.0 + (i + layout * 3) % 6;
      }
    }
    final boss = math.max(
      1,
      math.min(best - 1, (best * (.62 + math.min(.24, level / 200))).floor()),
    );
    waves.add(CrowdWave.battle(z + 2, boss, boss, boss: true));
    return CrowdStage(level, start, List.unmodifiable(waves));
  }

  int get bestSurvivors {
    var count = start;
    for (final wave in waves) {
      count = math.max(wave.apply(count, 0), wave.apply(count, 1));
      if (count == 0) return 0;
    }
    return count;
  }
}

enum LegionOrder {
  guard('Guardia', 'Bloquea el ataque enemigo'),
  dash('Ataque', 'Rompe la guardia enemiga'),
  arc('Dispersión', 'Esquiva las flechas');

  const LegionOrder(this.title, this.help);
  final String title, help;
}

enum LegionThreat {
  charge('ATAQUE', LegionOrder.guard),
  shield('GUARDIA', LegionOrder.dash),
  volley('FLECHAS', LegionOrder.arc);

  const LegionThreat(this.title, this.counter);
  final String title;
  final LegionOrder counter;
}

enum LegionBanner {
  dawn('Aurora', LegionOrder.guard, 0xffe3b46c),
  wolf('Lobo de hierro', LegionOrder.dash, 0xff8cbbcf),
  eclipse('Eclipse', LegionOrder.arc, 0xffc6a6f4);

  const LegionBanner(this.title, this.specialty, this.color);
  final String title;
  final LegionOrder specialty;
  final int color;
}

LegionThreat legionThreat(int level, int wave, int lane) =>
    LegionThreat.values[(level + wave * 7 + lane * 2) % 3];

int legionStars({
  required int correct,
  required int survivors,
  required int target,
  required int goal,
}) => 1 + (correct >= goal ? 1 : 0) + (survivors >= target ? 1 : 0);

class CrowdBattle {
  CrowdBattle(
    this.allies,
    this.enemies, {
    this.threat,
    this.banner = LegionBanner.dawn,
    this.elite = false,
  }) : initialEnemies = enemies,
       initialAllies = allies {
    if (threat != null) _nextStrike = 1.55;
  }
  final LegionThreat? threat;
  final LegionBanner banner;
  final bool elite;
  LegionOrder? order;
  bool perfect = false;
  int correct = 0, perfectCount = 0, wrong = 0;
  String result = '';
  double get interval => elite
      ? (strikes >= 3 ? 1.06 : 1.22)
      : switch (threat) {
          LegionThreat.charge => 1.24,
          LegionThreat.shield => 1.48,
          LegionThreat.volley => 1.34,
          null => .23,
        };
  double get remaining => math.max(0.0, _nextStrike - elapsed).toDouble();
  double get timing =>
      (remaining / (strikes == 0 ? 1.55 : interval)).clamp(0.0, 1.0).toDouble();
  LegionThreat get intent =>
      LegionThreat.values[((threat?.index ?? 0) +
              (elite && strikes >= 3 ? strikes * 2 : strikes)) %
          3];
  bool get canCommand => threat != null && !finished && order == null;
  bool command(LegionOrder choice) {
    if (!canCommand) return false;
    order = choice;
    perfect = inPrecisionWindow;
    return true;
  }

  int allies, enemies;
  final int initialEnemies, initialAllies;
  double elapsed = 0, _nextStrike = .66;
  int strikes = 0, defeated = 0, casualties = 0;
  bool _rallied = false;
  bool get finished => allies == 0 || enemies == 0;
  int get strikeSize => math.max(
    1,
    (initialEnemies /
            (threat == null
                ? 12
                : elite
                ? 7
                : 5))
        .ceil(),
  );
  bool get inPrecisionWindow => remaining >= .12 && remaining <= .46;

  ({int loss, int damage}) forecast(
    LegionOrder? choice, {
    bool precise = false,
  }) {
    if (finished) return (loss: 0, damage: 0);
    final hit = math.min(strikeSize, math.min(allies, enemies));
    if (threat == null || choice == null) return (loss: hit, damage: hit);
    if (choice != intent.counter) {
      return (
        loss: math.min(allies, (hit * 1.25).ceil()),
        damage: math.max(1, (hit * .8).floor()),
      );
    }
    final specialty = choice == banner.specialty;
    final factor = precise ? (specialty ? .10 : .18) : (specialty ? .35 : .52);
    return (
      loss: (hit * factor).floor(),
      damage: math.min(
        enemies,
        hit + math.max(1, (hit * (precise ? .75 : .35)).ceil()),
      ),
    );
  }

  bool tick(double dt) {
    if (finished) return false;
    elapsed += dt;
    if (elapsed < _nextStrike) return false;
    final prediction = forecast(order, precise: perfect);
    final loss = prediction.loss;
    final damage = prediction.damage;
    if (threat != null) {
      final choice = order;
      if (choice == null) {
        result = 'Choque sin orden';
      } else if (choice == intent.counter) {
        correct++;
        if (perfect) perfectCount++;
        result = perfect
            ? '¡ORDEN PERFECTA!'
            : switch (intent) {
                LegionThreat.charge => '¡Ataque bloqueado!',
                LegionThreat.shield => '¡Guardia rota!',
                LegionThreat.volley => '¡Flechas esquivadas!',
              };
      } else {
        wrong++;
        result = 'Orden fallida';
      }
    }
    allies -= loss;
    enemies -= damage;
    casualties += loss;
    defeated += damage;
    strikes++;
    _nextStrike += interval;
    order = null;
    perfect = false;
    return true;
  }

  bool get hasRallied => _rallied;
  bool get canRally => !finished && elapsed >= .45 && !_rallied;
  int get rallyDamage => math.min(
    enemies,
    math.min(24, math.max(1, (initialEnemies * .20).ceil())),
  );
  int rally() {
    if (!canRally) return 0;
    _rallied = true;
    final hit = rallyDamage;
    enemies -= hit;
    defeated += hit;
    return hit;
  }
}

class CrowdCheckpoint {
  const CrowdCheckpoint({
    required this.index,
    required this.distance,
    required this.count,
    required this.lane,
    required this.defeated,
    required this.casualties,
    required this.rallyUsed,
    this.correct = 0,
    this.perfect = 0,
    this.wrong = 0,
    this.supplies = 0,
  });
  final int index,
      count,
      defeated,
      casualties,
      correct,
      perfect,
      wrong,
      supplies;
  final double distance, lane;
  final bool rallyUsed;
  int get rescuedCount =>
      math.min(999, count + math.max(12, (count * .35).ceil()));
}
