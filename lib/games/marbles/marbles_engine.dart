import 'dart:math' as math;
import 'dart:ui';
import 'marbles_maps.dart';

export 'marbles_maps.dart';

const double marbleSpacing = 18.0;
const double marbleVisualRadius = 8.4;
const int marbleInitialSingle = 18;
const int marbleInitialDouble = 14;
const double marbleCollisionRadius = 16.0;
const double marbleMuzzleDistance = 30.0;

double? marbleRayHitDistance(Offset origin, Offset direction, Offset center) {
  final relative = center - origin;
  final radiusSquared = marbleCollisionRadius * marbleCollisionRadius;
  if (relative.distanceSquared < radiusSquared) return 0.0;
  final projection = relative.dx * direction.dx + relative.dy * direction.dy;
  if (projection < 0) return null;
  final discriminant =
      radiusSquared - (relative.distanceSquared - projection * projection);
  if (discriminant < 0) return null;
  return math.max(0.0, projection - math.sqrt(discriminant));
}

const List<Color> marblePalette = [
  Color(0xFFFF667F),
  Color(0xFF3FDEBF),
  Color(0xFFFFC765),
  Color(0xFFA18CFF),
  Color(0xFF5ABAF7),
  Color(0xFF9BE37D),
];

enum MarbleStatus { playing, paused, won, lost }

enum MarbleCue {
  shoot,
  insert,
  pop,
  combo,
  bomb,
  frost,
  swap,
  retract,
  rejoin,
  victory,
  defeat,
  warning,
  difficult,
}

enum MarbleShotKind { normal, bomb, frost, prism }

enum MarblePower { none, bomb, frost, reverse }

class MarbleBall {
  MarbleBall(
    this.color,
    this.distance, {
    this.connectedToPrevious = true,
    this.retractAcrossGap = true,
    this.power = MarblePower.none,
    this.rollPhase = 0,
  });
  int color;
  MarblePower power;
  double rollPhase;
  double distance;
  double? _displayDistance;
  double get displayDistance => _displayDistance ?? distance;
  set displayDistance(double value) => _displayDistance = value;

  void animatePosition(double dt) {
    final previous = _displayDistance;
    if (previous == null || (distance - previous).abs() > 210) {
      _displayDistance = distance;
      return;
    }
    final blend = 1.0 - math.exp(-dt / 0.075);
    final updated = previous + (distance - previous) * blend;
    _displayDistance = (distance - updated).abs() < 0.025 ? distance : updated;
  }

  bool connectedToPrevious;
  bool retractAcrossGap;
}

class MarbleAmmo {
  MarbleAmmo(this.color, this.kind);
  final int color;
  final MarbleShotKind kind;
}

class MarbleProjectile {
  MarbleProjectile(this.position, this.velocity, this.ammo);
  Offset position;
  final Offset velocity;
  final MarbleAmmo ammo;
}

class MarbleParticle {
  MarbleParticle({
    required this.position,
    required this.velocity,
    required this.color,
    required this.life,
    required this.radius,
  }) : totalLife = life;
  Offset position;
  Offset velocity;
  final Color color;
  double life;
  final double totalLife;
  final double radius;
}

class MarbleLabel {
  MarbleLabel(this.text, this.position, this.color);
  final String text;
  Offset position;
  final Color color;
  double life = 1.25;
}

class MarbleMatches {
  static List<int> range(List<int> colors, int index) {
    if (index < 0 || index >= colors.length) return [-1, -1];
    var left = index;
    var right = index;
    while (left > 0 && colors[left - 1] == colors[index]) {
      left--;
    }
    while (right + 1 < colors.length && colors[right + 1] == colors[index]) {
      right++;
    }
    return [left, right];
  }

  static int prismColor(List<int> colors, int insertionIndex, int fallback) {
    if (colors.isEmpty) return fallback;
    final candidates = <int>{};
    if (insertionIndex > 0) candidates.add(colors[insertionIndex - 1]);
    if (insertionIndex < colors.length) {
      candidates.add(colors[insertionIndex]);
    }
    var bestColor = fallback;
    var bestRun = 0;
    for (final color in candidates) {
      var run = 1;
      for (var i = insertionIndex - 1; i >= 0 && colors[i] == color; i--) {
        run++;
      }
      for (
        var i = insertionIndex;
        i < colors.length && colors[i] == color;
        i++
      ) {
        run++;
      }
      if (run > bestRun) {
        bestRun = run;
        bestColor = color;
      }
    }
    return bestColor;
  }
}

class _PowerDrop {
  const _PowerDrop(this.power, this.distance);
  final MarblePower power;
  final double distance;
}

class _MarbleSegment {
  const _MarbleSegment(this.start, this.end);
  final int start;
  final int end;
}

class MarbleLane {
  MarbleLane({required this.track, required this.totalBalls});
  final MarbleTrack track;
  final int totalBalls;
  final List<MarbleBall> balls = [];
  int spawned = 0;
}

class _MarbleTarget {
  const _MarbleTarget(this.lane, this.index, this.center);
  final MarbleLane lane;
  final int index;
  final Offset center;
}

class _MarbleHit {
  const _MarbleHit(this.target, this.distance);
  final _MarbleTarget target;
  final double distance;
}

class CanicasEngine {
  CanicasEngine({required this.level, int? seed})
    : _random = math.Random(seed),
      track = MarbleTrack(level: level) {
    // Los mapas de una sola serpiente necesitan suficiente densidad para no
    // sentirse como una espera entre oleadas, especialmente tras el tutorial.
    totalBalls = math.min(156, 54 + level * 7);
    activeColors = math.min(6, 4 + (level >= 4 ? 1 : 0) + (level >= 9 ? 1 : 0));
    lanes = [
      MarbleLane(
        track: track,
        totalBalls: track.difficult ? (totalBalls / 2).ceil() : totalBalls,
      ),
      if (track.difficult)
        MarbleLane(
          track: MarbleTrack(level: level, lane: 1),
          totalBalls: totalBalls ~/ 2,
        ),
    ];
    primary = lanes.first;
    for (final lane in lanes) {
      for (
        var i = 0;
        i <
            math.min(
              track.difficult ? marbleInitialDouble : marbleInitialSingle,
              lane.totalBalls,
            );
        i++
      ) {
        // Una sola ayuda visible al inicio. Antes cada bola tambien podia
        // sortear un poder y la apertura se llenaba de efectos accidentales.
        lane.balls.add(
          _newChainBall(
            _chainColor(lane.balls),
            i * marbleSpacing,
            connected: i > 0,
            guaranteedPower: i == 10,
            allowRandomPower: false,
          ),
        );
        lane.spawned++;
      }
    }
    current = _newAmmo();
    next = _newAmmo();
    aim = track.position(primary.balls[primary.balls.length ~/ 2].distance);
    if (track.difficult) events.add(MarbleCue.difficult);
  }

  final int level;
  final math.Random _random;
  final MarbleTrack track;
  late final MarbleLane primary;
  late final List<MarbleLane> lanes;
  List<MarbleBall> get balls => primary.balls;
  int get spawned => primary.spawned;
  set spawned(int value) => primary.spawned = value;
  final List<MarbleProjectile> projectiles = [];
  final List<MarbleParticle> particles = [];
  final List<MarbleLabel> labels = [];
  final List<MarbleCue> events = [];
  late final int totalBalls;
  late final int activeColors;
  late MarbleAmmo current;
  late MarbleAmmo next;
  MarbleStatus status = MarbleStatus.playing;
  Offset aim = const Offset(200, 230);
  double elapsed = 0;
  double slowTime = 0;
  double frozenTime = 0;
  double reverseTime = 0;
  double shake = 0;
  double lastClearTime = -100;
  double nextShotTime = 0;
  double warningCooldown = 0;
  int score = 0;
  int combo = 0;
  int shotsFired = 0;
  int clearedBalls = 0;


  Map<String, dynamic> snapshot() => {
    'version': 1, 'level': level, 'status': status.name,
    'aim': [aim.dx, aim.dy],
    'current': [current.color, current.kind.index],
    'next': [next.color, next.kind.index],
    'elapsed': elapsed,
    'slowTime': slowTime,
    'frozenTime': frozenTime,
    'reverseTime': reverseTime,
    'shake': shake,
    'lastClearTime': lastClearTime,
    'nextShotTime': nextShotTime,
    'warningCooldown': warningCooldown,
    'score': score,
    'combo': combo,
    'shotsFired': shotsFired,
    'clearedBalls': clearedBalls,
    'lanes': [for (final lane in lanes) {
      'spawned': lane.spawned,
      'balls': [for (final b in lane.balls) [b.color, b.distance,
        b.connectedToPrevious, b.retractAcrossGap, b.power.index, b.rollPhase, b.displayDistance]],
    }],
    'projectiles': [for (final p in projectiles) [
      p.position.dx, p.position.dy, p.velocity.dx, p.velocity.dy,
      p.ammo.color, p.ammo.kind.index]],
  };

  factory CanicasEngine.fromSnapshot(Map<String, dynamic> data) {
    if (data['version'] != 1) throw const FormatException('Canicas snapshot version');
    final game = CanicasEngine(level: data['level'] as int);
    double number(dynamic v) => (v as num).toDouble();
    MarbleAmmo ammo(dynamic v) => MarbleAmmo(v[0] as int, MarbleShotKind.values[v[1] as int]);
    final savedLanes = data['lanes'] as List;
    if (savedLanes.length != game.lanes.length) throw const FormatException('Canicas lanes');
    for (var i = 0; i < game.lanes.length; i++) {
      final lane = game.lanes[i];
      final saved = savedLanes[i];
      lane.spawned = saved['spawned'] as int;
      lane.balls.clear();
      for (final b in saved['balls'] as List) {
        lane.balls.add(MarbleBall(b[0] as int, number(b[1]),
          connectedToPrevious: b[2] as bool, retractAcrossGap: b[3] as bool,
          power: MarblePower.values[b[4] as int], rollPhase: number(b[5]))
          ..displayDistance = number(b[6]));
      }
    }
    game.current = ammo(data['current']);
    game.next = ammo(data['next']);
    game.aim = Offset(number(data['aim'][0]), number(data['aim'][1]));
    game.elapsed = number(data['elapsed']);
    game.slowTime = number(data['slowTime']);
    game.frozenTime = number(data['frozenTime']);
    game.reverseTime = number(data['reverseTime']);
    game.shake = number(data['shake']);
    game.lastClearTime = number(data['lastClearTime']);
    game.nextShotTime = number(data['nextShotTime']);
    game.warningCooldown = number(data['warningCooldown']);
    game.score = data['score'] as int;
    game.combo = data['combo'] as int;
    game.shotsFired = data['shotsFired'] as int;
    game.clearedBalls = data['clearedBalls'] as int;
    for (final p in data['projectiles'] as List) {
      game.projectiles.add(MarbleProjectile(Offset(number(p[0]), number(p[1])),
        Offset(number(p[2]), number(p[3])), MarbleAmmo(p[4] as int, MarbleShotKind.values[p[5] as int])));
    }
    game.events.clear();
    game.status = MarbleStatus.paused;
    return game;
  }

  double get progress {
    var result = 0.0;
    for (final lane in lanes) {
      if (lane.balls.isEmpty) continue;
      result = math.max(
        result,
        (lane.balls.last.distance / lane.track.length)
            .clamp(0.0, 1.0)
            .toDouble(),
      );
    }
    return result;
  }

  int get waiting =>
      lanes.fold(0, (sum, lane) => sum + lane.totalBalls - lane.spawned);
  double get currentSpeed => speedForLane(primary);

  double speedForLane(MarbleLane lane) {
    final initialCount = track.difficult
        ? marbleInitialDouble
        : marbleInitialSingle;
    final difficulty = math.min(1.0, (level - 1) / 25.0);
    final budget = track.difficult
        ? 77.0 - 23.0 * difficulty
        : 84.0 - 32.0 * difficulty;
    final distance =
        lane.track.length - 16 - (initialCount - 1) * marbleSpacing;
    return distance / budget * (slowTime > 0 ? 0.42 : 1.0);
  }

  int _chainColor(List<MarbleBall> chain) {
    final count = chain.length;
    if (count < 2 || chain[count - 1].color != chain[count - 2].color) {
      if (count > 0 && _random.nextDouble() < .40) return chain.last.color;
      return _random.nextInt(activeColors);
    }
    final excluded = chain.last.color;
    final selection = _random.nextInt(activeColors - 1);
    return selection >= excluded ? selection + 1 : selection;
  }

  int _chainColorAtEntrance(List<MarbleBall> chain) {
    if (chain.length >= 2 &&
        chain[0].color == chain[1].color &&
        chain[1].connectedToPrevious) {
      final excluded = chain.first.color;
      final selection = _random.nextInt(activeColors - 1);
      return selection >= excluded ? selection + 1 : selection;
    }
    if (chain.isNotEmpty && _random.nextDouble() < .40)
      return chain.first.color;
    return _random.nextInt(activeColors);
  }

  List<_MarbleTarget> _visibleTargets() {
    return [
      for (final lane in lanes)
        for (var i = 0; i < lane.balls.length; i++)
          if (lane.balls[i].distance >= 0 &&
              lane.balls[i].distance < lane.track.length)
            _MarbleTarget(lane, i, lane.track.position(lane.balls[i].distance)),
    ];
  }

  _MarbleHit? _firstHit(
    Offset origin,
    Offset direction,
    double limit,
    List<_MarbleTarget> targets,
  ) {
    _MarbleHit? best;
    for (final target in targets) {
      final distance = marbleRayHitDistance(origin, direction, target.center);
      if (distance == null || distance > limit) continue;
      if (best == null || distance < best.distance) {
        best = _MarbleHit(target, distance);
      }
    }
    return best;
  }

  double? get aimHitDistance {
    final delta = aim - track.launcher;
    if (delta.distance < 1) return null;
    final direction = delta / delta.distance;
    final hit = _firstHit(
      track.launcher + direction * marbleMuzzleDistance,
      direction,
      double.infinity,
      _visibleTargets(),
    );
    return hit == null ? null : marbleMuzzleDistance + hit.distance;
  }

  int _availableColor() {
    final targets = _visibleTargets();
    if (targets.isEmpty) return _random.nextInt(activeColors);
    final reachable = <_MarbleTarget>{};
    for (final target in targets) {
      final delta = target.center - track.launcher;
      if (delta.distance <= marbleMuzzleDistance) continue;
      final angle = math.atan2(delta.dy, delta.dx);
      final halfWidth = math.asin(
        (marbleCollisionRadius / delta.distance).clamp(0.0, 1.0).toDouble(),
      );
      for (final offset in const [0.0, -.65, .65]) {
        final ray = angle + halfWidth * offset;
        final direction = Offset(math.cos(ray), math.sin(ray));
        final hit = _firstHit(
          track.launcher + direction * marbleMuzzleDistance,
          direction,
          double.infinity,
          targets,
        );
        if (hit != null) reachable.add(hit.target);
      }
    }
    final choices = reachable.isEmpty ? targets : reachable.toList();
    final selected = choices[_random.nextInt(choices.length)];
    return selected.lane.balls[selected.index].color;
  }

  MarblePower _newPower({
    bool guaranteed = false,
    bool allowRandom = true,
    bool allowReverse = true,
  }) {
    final roll = _random.nextDouble();
    if (guaranteed) {
      return _random.nextBool() ? MarblePower.bomb : MarblePower.frost;
    }
    if (!allowRandom) return MarblePower.none;
    if (roll < 0.035) return MarblePower.bomb;
    if (roll < 0.070) return MarblePower.frost;
    if (allowReverse && roll < 0.078) return MarblePower.reverse;
    return MarblePower.none;
  }

  MarbleBall _newChainBall(
    int color,
    double distance, {
    bool connected = true,
    bool guaranteedPower = false,
    bool allowRandomPower = true,
    bool allowReverse = true,
  }) => MarbleBall(
    color,
    distance,
    connectedToPrevious: connected,
    power: _newPower(
      guaranteed: guaranteedPower,
      allowRandom: allowRandomPower,
      allowReverse: allowReverse,
    ),
    rollPhase: _random.nextDouble() * math.pi * 2,
  );

  MarbleAmmo _newAmmo() => MarbleAmmo(_availableColor(), MarbleShotKind.normal);

  void setAim(Offset target) {
    if ((target - track.launcher).distance > 5) aim = target;
  }

  void swapAmmo() {
    if (status != MarbleStatus.playing) return;
    final previous = current;
    current = next;
    next = previous;
    events.add(MarbleCue.swap);
    _burst(track.launcher, marblePalette[current.color], 5, power: 0.8);
  }

  bool fire(Offset target) {
    if (status != MarbleStatus.playing || elapsed < nextShotTime) return false;
    setAim(target);
    final delta = aim - track.launcher;
    if (delta.distance < 8) return false;
    final direction = delta / delta.distance;
    projectiles.add(
      MarbleProjectile(
        track.launcher + direction * marbleMuzzleDistance,
        direction * 520,
        current,
      ),
    );
    shotsFired++;
    nextShotTime = elapsed + 0.18;
    current = next;
    next = _newAmmo();
    events.add(MarbleCue.shoot);
    _burst(
      track.launcher + direction * 34,
      const Color(0xFFFFD5A1),
      5,
      power: 1.0,
    );
    return true;
  }

  bool armRewardBomb() {
    if (status != MarbleStatus.playing) return false;
    current = MarbleAmmo(current.color, MarbleShotKind.bomb);
    _burst(track.launcher, const Color(0xFFFFC47E), 18, power: 1.1);
    labels.add(
      MarbleLabel(
        '¡BOMBA LISTA!',
        track.launcher + const Offset(0, -42),
        const Color(0xFFFFD78A),
      ),
    );
    events.add(MarbleCue.swap);
    return true;
  }

  bool freezeAllFor(double seconds) {
    if (status != MarbleStatus.playing || seconds <= 0) return false;
    frozenTime = math.max(frozenTime, seconds);
    for (final lane in lanes) {
      if (lane.balls.isEmpty) continue;
      final lead = lane.balls.last;
      _burst(
        lane.track.position(lead.distance.clamp(0.0, lane.track.length)),
        const Color(0xFFB3EEFF),
        18,
        power: 1.2,
      );
    }
    labels.add(
      MarbleLabel(
        '¡TODO CONGELADO!',
        track.launcher + const Offset(0, -70),
        const Color(0xFF9BEAFF),
      ),
    );
    events.add(MarbleCue.frost);
    return true;
  }

  bool continueAfterReward() {
    if (status != MarbleStatus.lost) return false;
    for (final lane in lanes) {
      if (lane.balls.isEmpty) continue;
      final leadingDistance = lane.balls.last.distance;
      final safeDistance = math.min(
        lane.track.length * .66,
        lane.track.length - 145.0,
      );
      if (leadingDistance > safeDistance) {
        final shift = leadingDistance - safeDistance;
        for (final ball in lane.balls) {
          ball.distance -= shift;
          ball.displayDistance = ball.distance;
        }
      }
    }
    projectiles.clear();
    frozenTime = math.max(frozenTime, 3.5);
    reverseTime = 0;
    shake = 0;
    nextShotTime = elapsed;
    status = MarbleStatus.playing;
    events.add(MarbleCue.retract);
    labels.add(
      MarbleLabel(
        '¡SIGUES EN JUEGO!',
        track.launcher + const Offset(0, -62),
        const Color(0xFFFFD987),
      ),
    );
    return true;
  }

  void togglePause() {
    if (status == MarbleStatus.playing) {
      status = MarbleStatus.paused;
    } else if (status == MarbleStatus.paused) {
      status = MarbleStatus.playing;
    }
  }

  void update(double dt) {
    if (status != MarbleStatus.playing) return;
    final rejoined = <MarbleBall>{};
    var remaining = dt.clamp(0.0, 0.12).toDouble();
    while (remaining > 0.000001 && status == MarbleStatus.playing) {
      final step = math.min(remaining, 0.016);
      _step(step, rejoined);
      remaining -= step;
    }
  }

  void _step(double dt, Set<MarbleBall> rejoined) {
    elapsed += dt;
    slowTime = math.max(0.0, slowTime - dt);
    final frozen = frozenTime > 0;
    frozenTime = math.max(0.0, frozenTime - dt);
    final reversing = reverseTime > 0;
    shake = math.max(0.0, shake - dt * 4.8);
    warningCooldown = math.max(0.0, warningCooldown - dt);
    if (elapsed - lastClearTime > 5) combo = 0;

    if (!frozen) {
      for (final lane in lanes) {
        _advanceSegments(lane, dt, rejoined, reversing: reversing);
        if (!reversing) _spawnAtEntrance(lane);
      }
    }
    _updateProjectiles(dt);
    for (final lane in lanes) {
      _resolveMatches(lane);
    }
    _updateEffects(dt);
    for (final lane in lanes) {
      for (final ball in lane.balls) {
        ball.animatePosition(dt);
      }
    }
    if (!frozen) reverseTime = math.max(0.0, reverseTime - dt);

    for (final lane in lanes) {
      if (lane.balls.isNotEmpty &&
          lane.balls.last.distance >= lane.track.length - 16) {
        status = MarbleStatus.lost;
        events.add(MarbleCue.defeat);
        shake = 1.8;
        _burst(
          lane.track.position(lane.track.length),
          const Color(0xFFFF5D7C),
          35,
          power: 3,
        );
        break;
      }
    }
    if (status == MarbleStatus.playing &&
        progress > 0.82 &&
        warningCooldown <= 0) {
      warningCooldown = 3.5;
      events.add(MarbleCue.warning);
    }
    if (status == MarbleStatus.playing &&
        lanes.every(
          (lane) => lane.spawned >= lane.totalBalls && lane.balls.isEmpty,
        ) &&
        projectiles.isEmpty) {
      status = MarbleStatus.won;
      score += 1200 + level * 250 + (track.difficult ? 700 : 0);
      events.add(MarbleCue.victory);
      _burst(
        track.position(track.length * 0.55),
        const Color(0xFFFFD57A),
        65,
        power: 4,
      );
    }
  }

  void _spawnAtEntrance(MarbleLane lane) {
    if (lane.spawned >= lane.totalBalls) return;
    final chain = lane.balls;
    if (chain.isEmpty) {
      chain.add(
        _newChainBall(
          _random.nextInt(activeColors),
          0,
          connected: false,
          allowReverse: lane.spawned >= marbleInitialSingle + 12,
        ),
      );
      lane.spawned++;
      return;
    }
    if (chain.first.distance >= marbleSpacing) {
      final nearEntrance = chain.first.distance <= marbleSpacing + 1.5;
      chain.first.connectedToPrevious = nearEntrance;
      chain.first.retractAcrossGap = false;
      chain.insert(
        0,
        _newChainBall(
          _chainColorAtEntrance(chain),
          0,
          connected: false,
          allowReverse: lane.spawned >= marbleInitialSingle + 12,
        ),
      );
      lane.spawned++;
    }
  }

  List<_MarbleSegment> _segments(List<MarbleBall> chain) {
    if (chain.isEmpty) return [];
    final segments = <_MarbleSegment>[];
    var begin = 0;
    for (var i = 1; i < chain.length; i++) {
      if (!chain[i].connectedToPrevious) {
        segments.add(_MarbleSegment(begin, i - 1));
        begin = i;
      }
    }
    segments.add(_MarbleSegment(begin, chain.length - 1));
    return segments;
  }

  void _advanceSegments(
    MarbleLane lane,
    double dt,
    Set<MarbleBall> rejoined, {
    bool reversing = false,
  }) {
    final chain = lane.balls;
    if (chain.isEmpty) return;
    final segments = _segments(chain);
    final speed = speedForLane(lane);
    final speeds = List<double>.filled(segments.length, speed);
    var reverseShift = 0.0;
    if (reversing) {
      final visibleFloor = math.min(11, chain.length - 1) * marbleSpacing;
      reverseShift = -math.min(
        math.min(
          math.max(0.0, chain.last.distance - visibleFloor),
          // Como maximo se ocultan dos bolas en la entrada; antes podia
          // desaparecer casi toda la serpiente y obligar a esperar su vuelta.
          math.max(0.0, chain.first.distance + marbleSpacing * 2),
        ),
        math.max(58.0, speed * 1.85) * dt,
      );
    } else {
      for (var i = 0; i + 1 < segments.length; i++) {
        final behind = chain[segments[i].end];
        final ahead = chain[segments[i + 1].start];
        if (!ahead.retractAcrossGap) continue;
        speeds[i + 1] = behind.color == ahead.color
            ? -math.max(82.0, speed * 3.4)
            : 0.0;
      }
    }
    for (var i = 0; i < segments.length; i++) {
      final segment = segments[i];
      final justJoined = chain
          .getRange(segment.start, segment.end + 1)
          .any(rejoined.contains);
      final shift = reversing
          ? reverseShift
          : justJoined
          ? 0.0
          : speeds[i] * dt;
      for (var j = segments[i].start; j <= segments[i].end; j++) {
        chain[j].distance += shift;
      }
    }
    for (var i = 1; i < chain.length; i++) {
      if (chain[i].connectedToPrevious) continue;
      final gap = chain[i].distance - chain[i - 1].distance;
      if (gap > marbleSpacing + 0.05) continue;
      final overlap = marbleSpacing - gap;
      if (overlap != 0) {
        var first = i - 1;
        while (first > 0 && chain[first].connectedToPrevious) {
          first--;
        }
        for (var j = first; j < i; j++) {
          chain[j].distance -= overlap;
        }
      }
      chain[i].connectedToPrevious = true;
      chain[i].retractAcrossGap = false;
      rejoined.add(chain[i]);
      events.add(MarbleCue.rejoin);
      _burst(
        lane.track.position(chain[i].distance),
        lane.track.highlight,
        10,
        power: 0.85,
      );
    }
  }

  void _updateProjectiles(double dt) {
    if (projectiles.isEmpty) return;
    for (var j = projectiles.length - 1; j >= 0; j--) {
      final projectile = projectiles[j];
      final initial = projectile.position;
      final movement = projectile.velocity * dt;
      final distance = movement.distance;
      final direction = distance > 0.000001 ? movement / distance : Offset.zero;
      final hit = _firstHit(initial, direction, distance, _visibleTargets());
      if (hit != null) {
        projectile.position = initial + direction * hit.distance;
        _impact(projectile, hit.target.lane, hit.target.index);
        projectiles.removeAt(j);
      } else {
        final ending = initial + movement;
        projectile.position = ending;
        if (ending.dx < -60 ||
            ending.dx > 460 ||
            ending.dy < -60 ||
            ending.dy > 690) {
          _burst(ending, marblePalette[projectile.ammo.color], 3, power: 0.5);
          projectiles.removeAt(j);
        }
      }
    }
  }

  void _impact(MarbleProjectile shot, MarbleLane lane, int hit) {
    final chain = lane.balls;
    final path = lane.track;
    final victim = chain[hit];
    final point = path.position(victim.distance);
    if (shot.ammo.kind == MarbleShotKind.bomb) {
      final center = victim.distance;
      final toRemove = <int>[];
      for (var i = 0; i < chain.length; i++) {
        if ((chain[i].distance - center).abs() <= marbleSpacing * 2.5) {
          toRemove.add(i);
        }
      }
      final count = toRemove.length;
      final removed = [for (final index in toRemove) chain[index]];
      for (final index in toRemove.reversed) {
        final ball = chain[index];
        _burst(
          path.position(ball.distance),
          marblePalette[ball.color],
          10,
          power: 1.75,
        );
        chain.removeAt(index);
      }
      _breakAtPhysicalGap(lane);
      score += count * 95;
      clearedBalls += count;
      _activatePowers(lane, removed);
      shake = 1.25;
      events.add(MarbleCue.bomb);
      labels.add(
        MarbleLabel('¡BOOM! +${count * 95}', point, const Color(0xFFFFD478)),
      );
      return;
    }
    if (shot.ammo.kind == MarbleShotKind.frost) {
      slowTime = 7;
      score += 50;
      events.add(MarbleCue.frost);
      _burst(point, const Color(0xFF7FEAFF), 25, power: 2);
      labels.add(MarbleLabel('TIEMPO HELADO', point, const Color(0xFF9DEFFF)));
      return;
    }

    final tangent = path.direction(victim.distance);
    final projected = shot.position - point;
    final forward = projected.dx * tangent.dx + projected.dy * tangent.dy >= 0;
    final index = hit + (forward ? 1 : 0);
    final colors = chain.map((ball) => ball.color).toList();
    final color = shot.ammo.kind == MarbleShotKind.prism
        ? MarbleMatches.prismColor(colors, index, shot.ammo.color)
        : shot.ammo.color;
    final insertionOrigin = victim.displayDistance;
    _insert(lane, index, color, hitIndex: hit);
    if (index < lane.balls.length) {
      lane.balls[index].displayDistance = insertionOrigin;
    }
    _burst(
      point,
      marblePalette[color],
      shot.ammo.kind == MarbleShotKind.prism ? 18 : 8,
      power: 1.1,
    );
    events.add(MarbleCue.insert);
    if (shot.ammo.kind == MarbleShotKind.prism) {
      labels.add(MarbleLabel('PRISMA', point, const Color(0xFFFFFFFF)));
    }
    _resolveMatches(lane);
  }

  void _pushConnected(List<MarbleBall> chain, int from, double amount) {
    for (var i = from; i < chain.length; i++) {
      if (i > from && !chain[i].connectedToPrevious) break;
      chain[i].distance += amount;
    }
  }

  MarbleBall _newInsertedBall(
    int color,
    double distance, {
    bool connected = true,
  }) => MarbleBall(
    color,
    distance,
    connectedToPrevious: connected,
    power: MarblePower.none,
    rollPhase: _random.nextDouble() * math.pi * 2,
  );

  void _insert(MarbleLane lane, int index, int color, {required int hitIndex}) {
    final chain = lane.balls;
    if (chain.isEmpty) {
      chain.add(_newInsertedBall(color, 0, connected: false));
      return;
    }
    if (index == 0) {
      final at = chain.first.distance - marbleSpacing;
      chain.first.connectedToPrevious = true;
      chain.insert(0, _newInsertedBall(color, at, connected: false));
      return;
    }
    if (index == chain.length) {
      chain.add(_newInsertedBall(color, chain.last.distance + marbleSpacing));
      return;
    }
    final ahead = chain[index];
    final behind = chain[index - 1];
    if (!ahead.connectedToPrevious) {
      if (index == hitIndex) {
        final desired = ahead.distance - marbleSpacing;
        final minPosition = behind.distance + marbleSpacing;
        if (desired < minPosition) {
          _pushConnected(chain, index, minPosition - desired);
        }
        final position = chain[index].distance - marbleSpacing;
        final connected = position - behind.distance <= marbleSpacing + 0.05;
        final pull = ahead.retractAcrossGap;
        ahead.connectedToPrevious = true;
        ahead.retractAcrossGap = false;
        chain.insert(
          index,
          _newInsertedBall(color, position, connected: connected)
            ..retractAcrossGap = !connected && pull,
        );
      } else {
        final position = behind.distance + marbleSpacing;
        if (ahead.distance - position < marbleSpacing) {
          _pushConnected(
            chain,
            index,
            marbleSpacing - (ahead.distance - position),
          );
          ahead.connectedToPrevious = true;
          ahead.retractAcrossGap = false;
        }
        chain.insert(index, _newInsertedBall(color, position));
      }
      return;
    }
    _pushConnected(chain, index, marbleSpacing);
    chain.insert(
      index,
      _newInsertedBall(color, behind.distance + marbleSpacing),
    );
  }

  void _breakAtPhysicalGap(MarbleLane lane) {
    final chain = lane.balls;
    if (chain.isEmpty) return;
    chain.first.connectedToPrevious = false;
    for (var i = 1; i < chain.length; i++) {
      if (chain[i].distance - chain[i - 1].distance > marbleSpacing * 1.45) {
        chain[i].connectedToPrevious = false;
        chain[i].retractAcrossGap = true;
      }
    }
  }

  void _resolveMatches(MarbleLane lane) {
    final chain = lane.balls;
    final path = lane.track;
    var start = 0;
    while (start < chain.length) {
      var end = start;
      while (end + 1 < chain.length &&
          chain[end + 1].connectedToPrevious &&
          chain[end + 1].color == chain[start].color) {
        end++;
      }
      final count = end - start + 1;
      if (count < 3) {
        start = end + 1;
        continue;
      }
      final center = path.position(chain[(start + end) ~/ 2].distance);
      combo = elapsed - lastClearTime < 4.3 ? combo + 1 : 1;
      lastClearTime = elapsed;
      final multiplier = math.min(5, combo);
      final points = (count * 85 + (count - 3) * 40) * multiplier;
      score += points;
      clearedBalls += count;
      for (var i = start; i <= end; i++) {
        _burst(
          path.position(chain[i].distance),
          marblePalette[chain[i].color],
          9,
          power: 1.5,
        );
      }
      final removed = chain.sublist(start, end + 1);
      chain.removeRange(start, end + 1);
      if (start < chain.length) {
        chain[start].connectedToPrevious = false;
        chain[start].retractAcrossGap = true;
      }
      if (chain.isNotEmpty) chain.first.connectedToPrevious = false;
      if (start > 0 &&
          start < chain.length &&
          chain[start - 1].color == chain[start].color) {
        events.add(MarbleCue.retract);
        _burst(
          path.position(chain[start].distance),
          path.highlight,
          13,
          power: 1.2,
        );
      }
      _activatePowers(lane, removed);
      shake = math.max(shake, 0.43);
      events.add(combo > 1 ? MarbleCue.combo : MarbleCue.pop);
      labels.add(
        MarbleLabel(
          combo > 1 ? '¡REACCIÓN x$combo! +$points' : '+$points',
          center,
          combo > 1 ? const Color(0xFFFFD77E) : const Color(0xFFFFFFFF),
        ),
      );
      start = math.max(0, start - 3);
    }
  }

  void _activatePowers(MarbleLane lane, Iterable<MarbleBall> cleared) {
    final pending = <_PowerDrop>[
      for (final ball in cleared)
        if (ball.power != MarblePower.none)
          _PowerDrop(ball.power, ball.distance),
    ];
    var resolved = 0;
    while (pending.isNotEmpty && resolved < 120) {
      final drop = pending.removeAt(0);
      resolved++;
      final point = lane.track.position(drop.distance);
      switch (drop.power) {
        case MarblePower.none:
          break;
        case MarblePower.reverse:
          reverseTime = math.min(
            3.4,
            math.max(reverseTime, 2.2) + (resolved > 1 ? 0.35 : 0.0),
          );
          events.add(MarbleCue.retract);
          labels.add(
            MarbleLabel('¡RETROCESO!', point, const Color(0xFFFFDD83)),
          );
          _burst(point, const Color(0xFFFFC25C), 24, power: 1.5);
          break;
        case MarblePower.frost:
          slowTime = math.max(slowTime, 7.0);
          events.add(MarbleCue.frost);
          labels.add(MarbleLabel('¡HIELO!', point, const Color(0xFF92EFFF)));
          _burst(point, const Color(0xFF92EFFF), 24, power: 1.7);
          break;
        case MarblePower.bomb:
          final chain = lane.balls;
          final hits = <int>[];
          for (var i = 0; i < chain.length; i++) {
            if ((chain[i].distance - drop.distance).abs() <=
                marbleSpacing * 2.75) {
              hits.add(i);
            }
          }
          for (final index in hits.reversed) {
            final ball = chain.removeAt(index);
            _burst(
              lane.track.position(ball.distance),
              marblePalette[ball.color],
              9,
              power: 1.55,
            );
            if (ball.power != MarblePower.none) {
              pending.add(_PowerDrop(ball.power, ball.distance));
            }
          }
          _breakAtPhysicalGap(lane);
          clearedBalls += hits.length;
          score += hits.length * 95;
          shake = math.max(shake, 1.1);
          events.add(MarbleCue.bomb);
          labels.add(
            MarbleLabel(
              '¡BOMBA! +${hits.length * 95}',
              point,
              const Color(0xFFFFB87D),
            ),
          );
          _burst(point, const Color(0xFFFFC568), 22, power: 2.1);
          break;
      }
    }
  }

  void _burst(Offset position, Color color, int amount, {double power = 1}) {
    for (var i = 0; i < amount; i++) {
      final angle = _random.nextDouble() * math.pi * 2;
      final speed = (35 + _random.nextDouble() * 85) * power;
      particles.add(
        MarbleParticle(
          position: position,
          velocity: Offset(math.cos(angle) * speed, math.sin(angle) * speed),
          color: color,
          life: 0.38 + _random.nextDouble() * 0.43,
          radius: 1.4 + _random.nextDouble() * 3.2,
        ),
      );
    }
    if (particles.length > 290) {
      particles.removeRange(0, particles.length - 290);
    }
  }

  void _updateEffects(double dt) {
    for (final particle in particles) {
      particle.life -= dt;
      particle.position += particle.velocity * dt;
      particle.velocity = particle.velocity * math.max(0.0, 1 - dt * 2.6);
    }
    particles.removeWhere((particle) => particle.life <= 0);
    for (final label in labels) {
      label.life -= dt;
      label.position += Offset(0, -33 * dt);
    }
    labels.removeWhere((label) => label.life <= 0);
  }

  List<MarbleCue> drainEvents() {
    final output = List<MarbleCue>.of(events);
    events.clear();
    return output;
  }
}
