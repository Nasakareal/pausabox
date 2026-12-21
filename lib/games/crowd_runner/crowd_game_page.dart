import 'dart:async';
import '../../services/daily_play.dart';
import 'dart:math' as math;
import '../../services/ad_free_access.dart';
import '../../services/rewarded_ads.dart';
import '../../services/product_analytics.dart';
import 'crowd_sound.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'crowd_model.dart';
import 'crowd_theater.dart';
import 'legion_units.dart';
import 'legion_duel.dart';
import 'crowd_progress.dart';

const _navy = Color(0xff101d27);
const _gold = Color(0xffedbf73);
const _blue = Color(0xff63d8d1);
const _red = Color(0xffe67c62);

enum _Phase { ready, running, paused, won, lost }

class CrowdGamePage extends StatefulWidget {
  const CrowdGamePage({
    super.key,
    this.watchRewarded,
    this.showInterstitial,
    this.hasAdFreePremium,
  });
  final Future<bool> Function()? watchRewarded;
  final Future<bool> Function()? showInterstitial;
  final Future<bool> Function()? hasAdFreePremium;
  @override
  State<CrowdGamePage> createState() => _CrowdGamePageState();
}

class _CrowdGamePageState extends State<CrowdGamePage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker _ticker;
  Duration? _last;
  CrowdStage? _stage;
  _Phase _phase = _Phase.ready;
  int _count = 0, _index = 0, _enemy = 0;
  double _distance = 0,
      _x = 0,
      _target = 0,
      _clock = 0,
      _combat = 0,
      _flash = 0;
  CrowdBattle? _battle;
  double _duelIntro = 0, _duelHold = 0, _duelExit = 0, _duelOrderAt = 0;
  LegionThreat? _resolvedIntent;
  LegionOrder? _resolvedOrder;
  bool _rallyStrike = false;
  bool get _duelReady =>
      _duelIntro >= LegionDuel.introDuration &&
      _duelHold <= 0 &&
      _duelExit <= 0 &&
      !(_battle?.finished ?? true);
  double get _duelBlend => _duelExit > 0
      ? (_duelExit / LegionDuel.exitDuration).clamp(0.0, 1.0).toDouble()
      : (_duelIntro / LegionDuel.introDuration).clamp(0.0, 1.0).toDouble();
  void _resetDuel() {
    _duelIntro = 0;
    _duelHold = 0;
    _duelExit = 0;
    _duelOrderAt = 0;
    _resolvedIntent = null;
    _resolvedOrder = null;
    _rallyStrike = false;
  }

  int? _laneChoice;
  int _lastLoss = 0, _lastDamage = 0;
  bool get _guided =>
      _stage?.level == 1 && _defeated == 0 && (_battle?.strikes ?? 0) < 3;
  final List<({String title, String detail, bool positive})> _journal = [];
  CrowdCheckpoint? _checkpoint;
  final _sound = CrowdSound();
  bool _rallyUsed = false, _boosted = false, _revived = false, _adBusy = false;
  int _defeated = 0, _casualties = 0, _correct = 0, _perfect = 0, _wrong = 0;
  int _stars = 1, _frontier = 1, _supplies = 0;
  bool _replay = false;
  bool get _precisionMission => (_stage?.level ?? 1) % 3 == 0;
  int get _objectiveCount => _precisionMission ? _perfect : _correct;
  String get _objectiveName => _precisionMission ? 'perfectas' : 'acertadas';
  bool _bonusClaimed = false;
  Map<int, int> _medals = {};
  LegionBanner _banner = LegionBanner.dawn;
  int get _totalStars => _medals.values.fold<int>(0, (a, b) => a + b);
  int get _goal => _precisionMission
      ? 2 + math.min(3, (_stage?.level ?? 1) ~/ 12).toInt()
      : 3 + math.min(5, (_stage?.level ?? 1) ~/ 5).toInt();
  int get _survivorTarget =>
      math.max(1, ((_stage?.bestSurvivors ?? 1) * .95).ceil()).toInt();
  bool _bannerUnlocked(LegionBanner banner) =>
      banner == LegionBanner.dawn ||
      _frontier >= (banner == LegionBanner.wolf ? 4 : 8) ||
      _totalStars >= (banner == LegionBanner.wolf ? 6 : 15);
  String get _rank => _totalStars >= 60
      ? 'Mariscal'
      : _totalStars >= 24
      ? 'Centurión'
      : _totalStars >= 6
      ? 'Veterano'
      : 'Recluta';
  double _impact = 0, _rallyFlash = 0;
  String? _adMessage;
  bool get _adsSupported =>
      widget.watchRewarded != null || RewardedAds.instance.isSupported;
  bool get _canRally =>
      _duelReady &&
      (!_rallyUsed || _supplies >= 2) &&
      (_battle?.canRally ?? false);
  String _notice = '';
  bool _saving = false;
  bool _advancing = false;
  String? _error;
  int _loadToken = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker(_tick)..start();
    _load();
    _sound.warmUp();
    if (_adsSupported && widget.watchRewarded == null) {
      unawaited(RewardedAds.instance.preload());
    }
  }

  Future<void> _load() async {
    final token = ++_loadToken;
    try {
      await LegionUnitArt.load();
      final level = await CrowdProgress.level();
      final medals = await CrowdProgress.medals();
      final premiumAdFree = await _hasAdFreePremium();
      if (!mounted || token != _loadToken) return;
      _medals = medals;
      _frontier = level;
      _reset(level);
      if (!premiumAdFree && widget.showInterstitial == null) {
        unawaited(RewardedAds.instance.preloadLegionInterstitial());
      }
    } catch (_) {
      if (mounted && token == _loadToken) {
        setState(() => _error = 'No se pudo cargar el progreso.');
      }
    }
  }

  void _reset(int level) {
    setState(() {
      _stage = CrowdStage.generate(level);
      _replay = level < _frontier;
      _phase = _Phase.ready;
      _count = _stage!.start;
      _index = 0;
      _enemy = 0;
      _distance = 0;
      _x = -.49;
      _target = -.49;
      _clock = 0;
      _combat = 0;
      _flash = 0;
      _battle = null;
      _resetDuel();
      _laneChoice = 0;
      _journal.clear();
      _lastLoss = 0;
      _lastDamage = 0;
      _checkpoint = null;
      _rallyUsed = false;
      _boosted = false;
      _revived = false;
      _adBusy = false;
      _defeated = 0;
      _casualties = 0;
      _impact = 0;
      _rallyFlash = 0;
      _adMessage = null;
      _correct = 0;
      _perfect = 0;
      _wrong = 0;
      _supplies = 0;
      _stars = 1;
      _bonusClaimed = false;
      _notice = '';
      _error = null;
      _saving = false;
      _advancing = false;
    });
  }

  Future<bool> _hasAdFreePremium() =>
      widget.hasAdFreePremium?.call() ?? AdFreeAccess.isActive();

  Future<void> _advanceAfterVictory() async {
    final stage = _stage;
    if (_advancing ||
        _saving ||
        _adBusy ||
        stage == null ||
        _phase != _Phase.won ||
        _error != null) {
      return;
    }

    setState(() => _advancing = true);
    try {
      final premiumAdFree = await _hasAdFreePremium();
      if (shouldShowLegionInterstitial(
        completedLevel: stage.level,
        replay: _replay,
        premiumAdFree: premiumAdFree,
      )) {
        final shown =
            await (widget.showInterstitial?.call() ??
                RewardedAds.instance.showLegionInterstitialIfReady());
        unawaited(
          ProductAnalytics.instance.track(
            shown ? 'interstitial_shown' : 'interstitial_unavailable',
            game: 'legion_rush',
          ),
        );
      }
    } catch (error) {
      debugPrint('ADMOB LEGION FLOW ERROR: $error');
    }

    if (mounted) {
      _reset(_frontier);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed &&
        _phase == _Phase.running &&
        mounted) {
      setState(() => _phase = _Phase.paused);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    unawaited(_sound.dispose());
    super.dispose();
  }

  void _tick(Duration elapsed) {
    final last = _last;
    _last = elapsed;
    if (last == null || _phase != _Phase.running || _stage == null) return;
    final dt = ((elapsed - last).inMicroseconds / 1000000)
        .clamp(0.0, .05)
        .toDouble();
    if (dt == 0) return;
    final stage = _stage!;
    var won = false;
    setState(() {
      _clock += dt;
      _flash = math.max(0.0, _flash - dt);
      _impact = math.max(0.0, _impact - dt);
      _rallyFlash = math.max(0.0, _rallyFlash - dt);
      final battle = _battle;
      if (battle != null) {
        if (_duelIntro < LegionDuel.introDuration) {
          _duelIntro = math.min(LegionDuel.introDuration, _duelIntro + dt);
          return;
        }
        if (_duelHold > 0) {
          _duelHold = math.max(0.0, _duelHold - dt);
          if (_duelHold == 0 && battle.finished) {
            _duelExit = LegionDuel.exitDuration;
          }
          return;
        }
        if (_duelExit > 0) {
          _duelExit = math.max(0.0, _duelExit - dt);
          if (_duelExit == 0) _finishBattle(battle);
          return;
        }
        final oldIntent = battle.intent;
        final oldOrder = battle.order;
        final oldAllies = battle.allies;
        final oldEnemies = battle.enemies;
        final hit = battle.tick(dt * (stage.level == 1 ? .68 : .82));
        _combat = battle.elapsed;
        if (hit) {
          _resolvedIntent = oldIntent;
          _resolvedOrder = oldOrder;
          _rallyStrike = false;
          _duelHold = LegionDuel.hitDuration;
          _count = battle.allies;
          _enemy = battle.enemies;
          _impact = .20;
          _lastLoss = oldAllies - battle.allies;
          _lastDamage = oldEnemies - battle.enemies;
          _notice = battle.result;
          _flash = 1.25;
          if (battle.result == '¡ORDEN PERFECTA!') {
            _rallyFlash = .65;
            unawaited(_sound.perfect());
          } else {
            unawaited(_sound.hit(battle.strikes));
          }
          if (battle.strikes % 3 == 1) unawaited(HapticFeedback.lightImpact());
        }
        return;
      }
      _x += (_target - _x) * (1 - math.exp(-16 * dt));
      final speed = 5.8 + math.min(2.8, stage.level / 35);
      _distance += dt * speed;
      if (_index < stage.waves.length &&
          _distance >= stage.waves[_index].distance) {
        final wave = stage.waves[_index];
        final lane = wave.boss ? 0 : (_x < 0 ? 0 : 1);
        _laneChoice = lane;
        _target = lane == 0 ? -.49 : .49;
        _checkpoint = CrowdCheckpoint(
          index: _index,
          distance: math.max(0.0, wave.distance - 6),
          count: _count,
          lane: _x,
          defeated: _defeated,
          casualties: _casualties,
          rallyUsed: _rallyUsed,
          correct: _correct,
          perfect: _perfect,
          wrong: _wrong,
          supplies: _supplies,
        );
        if (wave.isGate) {
          final old = _count;
          _count = wave.apply(_count, lane);
          final diff = _count - old;
          if (wave.supplyLane == lane) {
            _supplies = math.min(6, _supplies + 1).toInt();
            unawaited(_sound.seal());
          } else if (diff > 0) {
            unawaited(_sound.recruit());
          }
          _notice =
              '${diff >= 0 ? '+' : ''}$diff unidades · Ahora $_count${wave.supplyLane == lane ? ' · +1 sello' : ''}';
          _journal.add((
            title:
                'Ruta ${lane == 0 ? 'izquierda' : 'derecha'} · ${wave.gates[lane].label}',
            detail:
                '$old → $_count unidades${wave.supplyLane == lane ? ' · 1 sello' : ''}',
            positive: diff >= 0,
          ));
          _flash = 1.1;
          _index++;
          if (_count == 0) _phase = _Phase.lost;
          HapticFeedback.selectionClick();
        } else {
          _distance = wave.distance;
          _enemy = wave.enemies[lane];
          _resetDuel();
          _battle = CrowdBattle(
            _count,
            _enemy,
            threat: legionThreat(stage.level, _index, wave.boss ? 0 : lane),
            banner: _banner,
            elite: wave.boss && stage.level % 5 == 0,
          );
          _combat = 0;
          _lastLoss = 0;
          _lastDamage = 0;
          _notice = wave.boss
              ? (stage.level % 5 == 0
                    ? '¡Guardián de élite!'
                    : '¡Batalla final!')
              : '¡A combatir!';
          _flash = 1.1;
          _x = wave.boss ? 0 : (lane == 0 ? -.49 : .49);
          _target = _x;
          HapticFeedback.mediumImpact();
        }
      }
      if (_index >= stage.waves.length &&
          _distance >= stage.finish &&
          _phase == _Phase.running) {
        _stars = legionStars(
          correct: _objectiveCount,
          survivors: _count,
          target: _survivorTarget,
          goal: _goal,
        );
        _phase = _Phase.won;
        _saving = true;
        won = true;
        unawaited(_sound.victory());
      }
    });
    if (won) _saveVictory();
  }

  void _finishBattle(CrowdBattle battle) {
    unawaited(DailyPlay.record());
    _defeated += battle.defeated;
    _casualties += battle.casualties;
    _correct += battle.correct;
    _perfect += battle.perfectCount;
    _wrong += battle.wrong;
    _journal.add((
      title: battle.allies > 0 ? 'Batalla ganada' : 'Batalla perdida',
      detail:
          '${battle.initialAllies} → ${battle.allies} unidades · ${battle.defeated} rivales vencidos · ${battle.correct} aciertos',
      positive: battle.allies > 0,
    ));
    _battle = null;
    _resetDuel();
    if (_count <= 0) {
      _phase = _Phase.lost;
      _notice = 'Tu ejército cayó';
      _flash = 1.4;
    } else {
      _notice = '¡Victoria! · ${battle.defeated} rivales vencidos';
      _flash = 1.4;
      _index++;
      _target = _laneChoice == 1 ? .49 : -.49;
      _combat = 0;
      _enemy = 0;
      unawaited(HapticFeedback.mediumImpact());
    }
  }

  void _rally() {
    if (_phase != _Phase.running || !_canRally) return;
    setState(() {
      final battle = _battle!;
      final hit = battle.rally();
      if (hit == 0) return;
      if (_rallyUsed) _supplies -= 2;
      _rallyUsed = true;
      _enemy = battle.enemies;
      _resolvedIntent = battle.intent;
      _resolvedOrder = LegionOrder.dash;
      _rallyStrike = true;
      _lastLoss = 0;
      _lastDamage = hit;
      _duelHold = LegionDuel.hitDuration;
      _rallyFlash = .65;
      _impact = .20;
      _notice = '¡Contraataque! · $hit rivales vencidos';
      _flash = 1.3;
      unawaited(_sound.rally());
      unawaited(HapticFeedback.heavyImpact());
    });
  }

  Future<void> _reward({required bool revive}) async {
    if (_adBusy ||
        !_adsSupported ||
        (revive
            ? (_phase != _Phase.lost || _revived || _checkpoint == null)
            : (_phase != _Phase.ready || _boosted))) {
      return;
    }
    setState(() {
      _adBusy = true;
      _adMessage = null;
    });
    try {
      final earned =
          await (widget.watchRewarded?.call() ??
              RewardedAds.instance.showRewarded());
      if (!mounted) return;
      setState(() {
        if (!earned) {
          _adMessage = 'No se obtuvo la recompensa. Puedes seguir sin anuncio.';
          return;
        }
        if (revive) {
          final cp = _checkpoint!;
          _revived = true;
          _count = cp.rescuedCount;
          _index = cp.index;
          _distance = cp.distance;
          _x = cp.lane;
          _laneChoice = cp.lane < 0 ? 0 : 1;
          _target = _laneChoice == 0 ? -.49 : .49;
          _lastLoss = 0;
          _lastDamage = 0;
          _defeated = cp.defeated;
          _casualties = cp.casualties;
          _rallyUsed = cp.rallyUsed;
          _correct = cp.correct;
          _perfect = cp.perfect;
          _wrong = cp.wrong;
          _supplies = cp.supplies;
          _enemy = 0;
          _battle = null;
          _resetDuel();
          _combat = 0;
          _impact = 0;
          _rallyFlash = 0;
          _phase = _Phase.paused;
          _journal.add((
            title: 'Rescate',
            detail: 'Regreso al último obstáculo con $_count unidades',
            positive: true,
          ));
          _notice = '¡Refuerzos recibidos!';
          _flash = 1.6;
        } else {
          _boosted = true;
          _count = math.min(999, _count + 12);
          _adMessage = '¡12 unidades extra listos!';
        }
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _adMessage = 'Anuncio no disponible. Puedes jugar sin verlo.',
        );
      }
    } finally {
      if (mounted) setState(() => _adBusy = false);
    }
  }

  Future<void> _saveVictory() async {
    try {
      await CrowdProgress.finish(_stage!.level, stars: _stars);
      unawaited(
        ProductAnalytics.instance.track('game_complete', game: 'legion_rush'),
      );
      final medals = await CrowdProgress.medals();
      final frontier = await CrowdProgress.level();
      if (mounted) {
        setState(() {
          _frontier = frontier;
          _medals = medals;
          _saving = false;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'No se pudo guardar. Vuelve a intentar.';
        });
      }
    }
  }

  Future<void> _doubleReward() async {
    if (_replay ||
        _phase != _Phase.won ||
        _saving ||
        _error != null ||
        _adBusy ||
        _bonusClaimed ||
        !_adsSupported) {
      return;
    }
    final level = _stage!.level;
    setState(() {
      _adBusy = true;
      _adMessage = null;
    });
    try {
      final earned =
          await (widget.watchRewarded?.call() ??
              RewardedAds.instance.showRewarded());
      if (!mounted) return;
      if (!earned) {
        setState(() => _adMessage = 'No se obtuvo la recompensa.');
        return;
      }
      final claimed = await CrowdProgress.claimBonus(level);
      if (mounted) {
        setState(() {
          _bonusClaimed = true;
          _adMessage = claimed
              ? '¡25 monedas adicionales guardadas!'
              : 'El bono ya no está disponible.';
        });
      }
    } catch (_) {
      if (mounted) setState(() => _adMessage = 'No se pudo guardar el bono.');
    } finally {
      if (mounted) setState(() => _adBusy = false);
    }
  }

  void _command(LegionOrder order) {
    if (_phase != _Phase.running || !_duelReady) return;
    if (!_battle!.command(order)) return;
    unawaited(DailyPlay.record());
    setState(() => _duelOrderAt = _clock);
    unawaited(HapticFeedback.selectionClick());
  }

  void _chooseLane(int lane) {
    final stage = _stage;
    if (_phase != _Phase.running ||
        _battle != null ||
        stage == null ||
        _index >= stage.waves.length ||
        stage.waves[_index].boss) {
      return;
    }
    if (_laneChoice == lane) return;
    unawaited(DailyPlay.record());
    setState(() {
      _laneChoice = lane;
      _target = lane == 0 ? -.49 : .49;
    });
    unawaited(HapticFeedback.selectionClick());
  }

  void _steer(double x, double width) {
    if (width > 0) {
      _chooseLane(x < width / 2 ? 0 : 1);
    }
  }

  void _pause() {
    if (_phase == _Phase.running) setState(() => _phase = _Phase.paused);
  }

  @override
  Widget build(BuildContext context) {
    final stage = _stage;
    if (stage != null && stage.level % 4 == 0) {
      return _LaneAssault(key: ValueKey(stage.level), level: stage.level, banner: _banner,
        onWin: () async {
          await CrowdProgress.finish(stage.level, stars: 3);
          final frontier = await CrowdProgress.level();
          final medals = await CrowdProgress.medals();
          if (!mounted) return;
          _frontier = frontier;
          _medals = medals;
          _reset(stage.level + 1);
        });
    }
    return PopScope(
      canPop: !_adBusy && !_saving,
      child: Scaffold(
        backgroundColor: _navy,
        appBar: AppBar(
          backgroundColor: _navy,
          foregroundColor: Colors.white,
          title: const Text(
            'Legión Rush',
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
          actions: [
            IconButton(
              tooltip: 'Cómo jugar',
              onPressed: stage == null || _saving || _adBusy
                  ? null
                  : _showGuide,
              icon: const Icon(Icons.help_outline_rounded),
            ),
            IconButton(
              tooltip: 'Reiniciar',
              onPressed:
                  stage == null || _saving || _adBusy || _phase == _Phase.won
                  ? null
                  : () => _reset(stage.level),
              icon: const Icon(Icons.restart_alt_rounded),
            ),
            IconButton(
              tooltip: 'Pausa',
              onPressed: _phase == _Phase.running ? _pause : null,
              icon: const Icon(Icons.pause_rounded),
            ),
          ],
        ),
        body: SafeArea(
          child: stage == null
              ? Center(
                  child: _error == null
                      ? const CircularProgressIndicator(color: _blue)
                      : FilledButton(onPressed: _load, child: Text(_error!)),
                )
              : LayoutBuilder(
                  builder: (context, box) {
                    final next = _index < stage.waves.length
                        ? stage.waves[_index]
                        : null;
                    final running = _phase == _Phase.running;
                    final controls =
                        running && (_battle != null || next != null);
                    final wide =
                        box.maxWidth >= 560 && box.maxWidth > box.maxHeight;
                    final reserved = controls && !wide
                        ? math.min(
                            _battle != null ? 194.0 : 124.0,
                            box.maxHeight * .48,
                          )
                        : 0.0;
                    final sideWidth = controls && wide ? 310.0 : 0.0;
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        Positioned.fill(
                          bottom: reserved,
                          right: sideWidth,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTapDown: (d) => _steer(
                              d.localPosition.dx,
                              box.maxWidth - sideWidth,
                            ),
                            onHorizontalDragStart: (d) => _steer(
                              d.localPosition.dx,
                              box.maxWidth - sideWidth,
                            ),
                            onHorizontalDragUpdate: (d) => _steer(
                              d.localPosition.dx,
                              box.maxWidth - sideWidth,
                            ),
                            child: CustomPaint(
                              painter: _RoadPainter(
                                stage: stage,
                                distance: _distance,
                                index: _index,
                                count: _count,
                                x: _x,
                                time: _clock,
                                enemy: _enemy,
                                combat: _combat,
                                impact: _impact,
                                rally: _rallyFlash,
                                banner: _banner,
                                intent: _battle?.intent,
                                order: _battle?.order,
                                duelBlend: _battle == null ? 0 : _duelBlend,
                                duel: _battle == null
                                    ? null
                                    : LegionDuel(
                                        mode: LegionMode.forLevel(stage.level),
                                        theater: CrowdTheater.forLevel(
                                          stage.level,
                                        ),
                                        allies: _count,
                                        enemies: _enemy,
                                        time: _clock,
                                        intent: _duelHold > 0
                                            ? _resolvedIntent!
                                            : _battle!.intent,
                                        order: _duelHold > 0
                                            ? _resolvedOrder
                                            : _battle!.order,
                                        timing: _battle!.timing,
                                        orderProgress: _duelHold > 0
                                            ? 1.0
                                            : ((_clock - _duelOrderAt) / .24)
                                                  .clamp(0.0, 1.0)
                                                  .toDouble(),
                                        hitAge: _duelHold > 0
                                            ? 1 -
                                                  _duelHold /
                                                      LegionDuel.hitDuration
                                            : null,
                                        loss: _lastLoss,
                                        damage: _lastDamage,
                                        rally: _duelHold > 0 && _rallyStrike,
                                        result: _notice,
                                      ),
                                retreat: _duelExit > 0,
                                selectedLane: _laneChoice,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 16,
                          right: 16 + sideWidth,
                          top: 10,
                          child: IgnorePointer(
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    _chip('MISIÓN', '${stage.level}', _gold),
                                    const Spacer(),
                                    _chip('EJÉRCITO', '$_count', _blue),
                                    if (_enemy > 0) ...[
                                      const SizedBox(width: 8),
                                      _chip('RIVALES', '$_enemy', _red),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${LegionMode.forLevel(stage.level).title} · ${math.min(_index + 1, stage.waves.length)}/${stage.waves.length}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: (_distance / stage.finish)
                                        .clamp(0.0, 1.0)
                                        .toDouble(),
                                    minHeight: 7,
                                    backgroundColor: const Color(0x66304768),
                                    color: _blue,
                                  ),
                                ),
                                if (_phase == _Phase.running &&
                                    _battle == null) ...[
                                  const SizedBox(height: 5),
                                  _routeStrip(stage),
                                ],
                                if (_phase == _Phase.running &&
                                    stage.level >= 3 &&
                                    _battle == null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      'SELLOS $_supplies · 2 por contraataque adicional',
                                      style: const TextStyle(
                                        color: _gold,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                if (_flash > 0 && _battle == null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Text(
                                      _notice,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        shadows: [
                                          Shadow(
                                            color: Colors.black,
                                            blurRadius: 4,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        if (running && _battle != null && _duelReady)
                          Positioned(
                            left: 10,
                            right: 10 + sideWidth,
                            top: 72,
                            child: IgnorePointer(
                              child: Center(child: _enemySignal(_battle!)),
                            ),
                          ),
                        if (controls)
                          Positioned(
                            bottom: 0,
                            left: wide ? box.maxWidth - sideWidth : 0,
                            right: 0,
                            top: wide ? 0 : null,
                            height: wide ? null : reserved,
                            child: ColoredBox(
                              color: const Color(0xff141b20),
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.all(8),
                                child: _battle != null
                                    ? _battlePanel(_battle!)
                                    : _routePanel(next!),
                              ),
                            ),
                          ),
                        if (_phase != _Phase.running)
                          Positioned.fill(
                            child: ColoredBox(
                              color: const Color(0x99121d31),
                              child: Center(
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.all(24),
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 360,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.all(18),
                                      decoration: BoxDecoration(
                                        color: _navy,
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(
                                          color: _gold.withValues(alpha: .55),
                                        ),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Colors.black54,
                                            blurRadius: 30,
                                          ),
                                        ],
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            switch (_phase) {
                                              _Phase.ready =>
                                                Icons.groups_rounded,
                                              _Phase.paused =>
                                                Icons.pause_circle_outline,
                                              _Phase.won =>
                                                Icons.emoji_events_rounded,
                                              _ => Icons.shield_outlined,
                                            },
                                            color: _phase == _Phase.lost
                                                ? _red
                                                : _blue,
                                            size: 58,
                                          ),
                                          const SizedBox(height: 12),
                                          Text(
                                            switch (_phase) {
                                              _Phase.ready => 'La campaña',
                                              _Phase.paused => 'En pausa',
                                              _Phase.won => '¡Nivel superado!',
                                              _ => 'Legión derrotada',
                                            },
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 26,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                          if (_phase == _Phase.ready ||
                                              _phase == _Phase.won)
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                top: 8,
                                              ),
                                              child: Text(
                                                _phase == _Phase.ready
                                                    ? CrowdTheater.forLevel(
                                                        stage.level,
                                                      ).title
                                                    : (_replay
                                                          ? 'Archivo de campaña'
                                                          : 'Siguiente: ${CrowdTheater.forLevel(stage.level + 1).title}'),
                                                textAlign: TextAlign.center,
                                                style: TextStyle(
                                                  color: Color(
                                                    CrowdTheater.forLevel(
                                                      _phase == _Phase.won
                                                          ? stage.level + 1
                                                          : stage.level,
                                                    ).accent,
                                                  ),
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                          const SizedBox(height: 12),
                                          Text(
                                            switch (_phase) {
                                              _Phase.ready =>
                                                'Reúne unidades, vence al jefe y cruza la meta. Solo necesitas un superviviente para ganar.',
                                              _Phase.paused =>
                                                'Tu ejército te espera.',
                                              _Phase.won =>
                                                '$_count supervivientes · $_defeated rivales vencidos\n$_casualties bajas · $_correct órdenes acertadas · $_perfect perfectas\n${_replay ? 'Récord actualizado · sin monedas extra' : '+${_bonusClaimed ? 50 : 25} monedas al volver al lobby'}',
                                              _ =>
                                                'Tu legión se quedó sin unidades. Puedes reiniciar sin anuncios. Elige rutas con más refuerzos y usa las contraórdenes.',
                                            },
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              color: Color(0xffc5d6ef),
                                              height: 1.45,
                                            ),
                                          ),
                                          if (_phase == _Phase.ready) ...[
                                            const SizedBox(height: 12),
                                            _briefing(),
                                          ],
                                          if (_phase == _Phase.won) ...[
                                            const SizedBox(height: 10),
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                for (var i = 0; i < 3; i++)
                                                  Icon(
                                                    i < _stars
                                                        ? Icons.star_rounded
                                                        : Icons
                                                              .star_outline_rounded,
                                                    color: _gold,
                                                    size: 36,
                                                  ),
                                              ],
                                            ),
                                            Text(
                                              'Objetivos: $_objectiveCount/$_goal $_objectiveName · $_count/$_survivorTarget supervivientes',
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                color: Colors.white70,
                                                fontSize: 12,
                                              ),
                                            ),
                                            if (!_replay &&
                                                _adsSupported &&
                                                !_bonusClaimed &&
                                                !_saving &&
                                                _error == null)
                                              OutlinedButton.icon(
                                                onPressed: _adBusy
                                                    ? null
                                                    : _doubleReward,
                                                icon: const Icon(
                                                  Icons.ondemand_video_rounded,
                                                ),
                                                label: Text(
                                                  _adBusy
                                                      ? 'Cargando…'
                                                      : 'Ver anuncio · +25 monedas',
                                                ),
                                                style: OutlinedButton.styleFrom(
                                                  foregroundColor: _gold,
                                                ),
                                              ),
                                          ],
                                          const SizedBox(height: 14),
                                          if (_error != null)
                                            Text(
                                              _error!,
                                              style: const TextStyle(
                                                color: _red,
                                              ),
                                            ),
                                          SizedBox(
                                            width: double.infinity,
                                            child: FilledButton(
                                              style: FilledButton.styleFrom(
                                                backgroundColor: _blue,
                                                foregroundColor: _navy,
                                              ),
                                              onPressed:
                                                  _saving ||
                                                      _adBusy ||
                                                      _advancing
                                                  ? null
                                                  : () {
                                                      if (_phase ==
                                                          _Phase.won) {
                                                        if (_error != null) {
                                                          setState(
                                                            () =>
                                                                _saving = true,
                                                          );
                                                          _saveVictory();
                                                        } else {
                                                          unawaited(
                                                            _advanceAfterVictory(),
                                                          );
                                                        }
                                                      } else if (_phase ==
                                                          _Phase.lost) {
                                                        _reset(stage.level);
                                                      } else {
                                                        setState(
                                                          () => _phase =
                                                              _Phase.running,
                                                        );
                                                      }
                                                    },
                                              child: Text(
                                                _saving
                                                    ? 'Guardando…'
                                                    : _advancing
                                                    ? 'Continuando…'
                                                    : switch (_phase) {
                                                        _Phase.ready => 'Jugar',
                                                        _Phase.paused =>
                                                          'Continuar',
                                                        _Phase.won =>
                                                          _error == null
                                                              ? (_replay
                                                                    ? 'Volver a campaña'
                                                                    : 'Siguiente nivel')
                                                              : 'Reintentar guardado',
                                                        _ => 'Reintentar',
                                                      },
                                              ),
                                            ),
                                          ),
                                          if (_phase == _Phase.ready) ...[
                                            const SizedBox(height: 10),
                                            _campaignCard(stage),
                                          ],
                                          if (_adsSupported &&
                                              ((_phase == _Phase.ready &&
                                                      !_boosted) ||
                                                  (_phase == _Phase.lost &&
                                                      !_revived &&
                                                      _checkpoint !=
                                                          null))) ...[
                                            const SizedBox(height: 8),
                                            OutlinedButton.icon(
                                              onPressed: _adBusy
                                                  ? null
                                                  : () => _reward(
                                                      revive:
                                                          _phase == _Phase.lost,
                                                    ),
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor: const Color(
                                                  0xffffcb64,
                                                ),
                                                side: const BorderSide(
                                                  color: Color(0xffffcb64),
                                                ),
                                              ),
                                              icon: const Icon(
                                                Icons.ondemand_video_rounded,
                                              ),
                                              label: Text(
                                                _adBusy
                                                    ? 'Cargando anuncio…'
                                                    : _phase == _Phase.ready
                                                    ? 'Ver anuncio · +12 unidades'
                                                    : 'Ver anuncio · rescatar legión',
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              _phase == _Phase.ready
                                                  ? 'Opcional · empieza con más unidades'
                                                  : 'Opcional · vuelve antes del último obstáculo con refuerzos',
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                color: Colors.white70,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                          if (_journal.isNotEmpty &&
                                              _phase != _Phase.ready)
                                            TextButton.icon(
                                              onPressed: _adBusy || _saving
                                                  ? null
                                                  : _showJournal,
                                              icon: const Icon(
                                                Icons.receipt_long_outlined,
                                                size: 18,
                                              ),
                                              label: const Text(
                                                'Informe de misión',
                                              ),
                                              style: TextButton.styleFrom(
                                                foregroundColor: _gold,
                                              ),
                                            ),
                                          if (_adMessage != null)
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                top: 8,
                                              ),
                                              child: Text(
                                                _adMessage!,
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                  color: Colors.white70,
                                                ),
                                              ),
                                            ),
                                          TextButton(
                                            onPressed: _saving || _adBusy
                                                ? null
                                                : () => Navigator.of(
                                                    context,
                                                  ).pop(),
                                            child: const Text(
                                              'Volver a los juegos',
                                              style: TextStyle(
                                                color: Colors.white70,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
        ),
      ),
    );
  }

  Widget _routeStrip(CrowdStage stage) => Row(
    children: [
      for (var i = 0; i < stage.waves.length; i++)
        Expanded(
          child: Icon(
            i < _index
                ? Icons.check_circle
                : stage.waves[i].boss
                ? Icons.flag_rounded
                : stage.waves[i].isGate
                ? Icons.groups_rounded
                : Icons.shield_outlined,
            size: 15,
            color: i < _index
                ? _blue
                : i == _index
                ? _gold
                : Colors.white54,
          ),
        ),
      Icon(
        Icons.sports_score,
        size: 15,
        color: _index >= stage.waves.length ? _gold : Colors.white54,
      ),
    ],
  );

  Widget _briefing() => Column(
    children: [
      const Text(
        'Desliza para cambiar de carril. En combate, observa al enemigo y responde antes del impacto.',
        textAlign: TextAlign.center,
        style: TextStyle(color: Colors.white70, fontSize: 12),
      ),
      TextButton.icon(
        onPressed: _showGuide,
        icon: const Icon(Icons.help_outline, size: 17),
        label: const Text('Manual de campo'),
        style: TextButton.styleFrom(foregroundColor: _gold),
      ),
    ],
  );

  Future<void> _showGuide() async {
    if (_phase == _Phase.running) {
      _pause();
    }
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xff19252b),
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'MANUAL DE CAMPO',
                style: TextStyle(
                  color: _gold,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.4,
                  fontSize: 20,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                '1. Recluta: con 8 unidades, +12 deja 20; −5 deja 3. Elige el número más alto.',
                style: TextStyle(color: Colors.white, fontSize: 15),
              ),
              const SizedBox(height: 10),
              const Text(
                '2. Combate: el aviso del centro anuncia lo que hará el enemigo, no lo que debes pulsar. Responde antes del impacto. La marca dorada indica el momento de precisión.',
                style: TextStyle(color: Colors.white, fontSize: 15),
              ),
              for (final threat in LegionThreat.values)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(_orderIcon(threat.counter), color: _blue),
                  title: Text(
                    'Enemigo: ${LegionMode.forLevel(_stage?.level ?? 1).threatTitle(threat)} → Tú: ${threat.counter.title}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  subtitle: Text(
                    threat.counter.help,
                    style: const TextStyle(color: Colors.white70),
                  ),
                ),
              const Text(
                '3. Vence al jefe y cruza la meta. Las estrellas son opcionales. El primer contraataque es gratis; los siguientes cuestan 2 sellos.',
                style: TextStyle(color: Colors.white, fontSize: 15),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                style: FilledButton.styleFrom(
                  backgroundColor: _blue,
                  foregroundColor: _navy,
                ),
                child: const Text('Entendido'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showJournal() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xff19252b),
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: FractionallySizedBox(
          heightFactor: .70,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(18, 20, 18, 6),
                child: Text(
                  'INFORME DE MISIÓN',
                  style: TextStyle(
                    color: _gold,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Text(
                  '$_count unidades · $_defeated rivales vencidos · $_casualties bajas en combate',
                  style: const TextStyle(color: Colors.white70),
                ),
              ),
              const Divider(color: Colors.white24),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: _journal.length,
                  separatorBuilder: (_, __) =>
                      const Divider(color: Colors.white12),
                  itemBuilder: (context, i) {
                    final item = _journal[i];
                    return ListTile(
                      leading: Icon(
                        item.positive
                            ? Icons.check_circle_outline
                            : Icons.warning_amber_rounded,
                        color: item.positive ? _blue : _red,
                      ),
                      title: Text(
                        item.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        item.detail,
                        style: const TextStyle(color: Colors.white70),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cerrar informe'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _routePanel(CrowdWave wave) {
    if (wave.boss) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            const Text(
              'BATALLA FINAL',
              style: TextStyle(
                color: _gold,
                fontSize: 15,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              '${wave.enemies.first} rivales · Prepárate para dar órdenes.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white),
            ),
          ],
        ),
      );
    }
    final left = wave.apply(_count, 0);
    final right = wave.apply(_count, 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          wave.isGate ? 'RUTAS DE REFUERZO' : 'TROPAS ENEMIGAS',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: .6,
          ),
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            for (var lane = 0; lane < 2; lane++) ...[
              if (lane == 1) const SizedBox(width: 6),
              Expanded(child: _laneButton(wave, lane, left, right)),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Toca un carril o desliza sobre el camino.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70, fontSize: 10),
        ),
      ],
    );
  }

  Widget _laneButton(CrowdWave wave, int lane, int left, int right) {
    final chosen = _laneChoice == lane;
    final value = lane == 0 ? left : right;
    final better = wave.isGate
        ? value > (lane == 0 ? right : left)
        : wave.enemies[lane] < wave.enemies[1 - lane];
    final teaching = _stage?.level == 1 && _index == 0;
    final tone = wave.isGate && !wave.gates[lane].positive
        ? _red
        : teaching && better
        ? _blue
        : Colors.white;
    return Semantics(
      selected: chosen,
      button: true,
      child: FilledButton(
        onPressed: () => _chooseLane(lane),
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 66),
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          backgroundColor: chosen
              ? const Color(0xff325b59)
              : const Color(0xff242e34),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
            side: BorderSide(color: chosen ? _blue : const Color(0xff53616a)),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${lane == 0 ? '← IZQ.' : 'DER. →'}${chosen ? ' ✓' : ''}',
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
            ),
            Text(
              wave.isGate
                  ? (teaching
                        ? '${wave.gates[lane].label} = $value'
                        : wave.gates[lane].label)
                  : '${wave.enemies[lane]} rivales',
              maxLines: 1,
              style: TextStyle(
                color: tone,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              wave.isGate
                  ? '${teaching && better ? 'Más unidades' : 'Refuerzo / pérdida'}${wave.supplyLane == lane ? ' · +1 sello' : ''}'
                  : 'Grupo enemigo',
              maxLines: 1,
              style: const TextStyle(fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }

  IconData _orderIcon(LegionOrder order) => switch (order) {
    LegionOrder.guard => Icons.shield_outlined,
    LegionOrder.dash => Icons.bolt_rounded,
    LegionOrder.arc => Icons.open_in_full_rounded,
  };

  Future<void> _openArchive() async {
    final selected = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: _navy,
      builder: (context) => SafeArea(
        child: Column(
          children: [
            ListTile(
              title: const Text(
                'Archivo de campaña',
                style: TextStyle(color: _gold, fontWeight: FontWeight.bold),
              ),
              trailing: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close, color: Colors.white),
              ),
            ),
            ListTile(
              onTap: () => Navigator.pop(context, _frontier),
              leading: const Icon(Icons.flag_rounded, color: _blue),
              title: Text(
                'Continuar misión $_frontier',
                style: const TextStyle(color: Colors.white),
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: _frontier - 1,
                itemBuilder: (context, index) {
                  final level = _frontier - index - 1;
                  final stars = _medals[level] ?? 0;
                  return ListTile(
                    onTap: () => Navigator.pop(context, level),
                    title: Text(
                      'Misión $level · ${LegionMode.forLevel(level).title} · ${CrowdTheater.forLevel(level).title}',
                      style: const TextStyle(color: Colors.white),
                    ),
                    subtitle: Text(
                      stars == 0
                          ? 'Sin medalla registrada'
                          : '$stars de 3 estrellas',
                      style: const TextStyle(color: Colors.white70),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < 3; i++)
                          Icon(
                            i < stars
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            color: _gold,
                            size: 19,
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (mounted && selected != null && _phase == _Phase.ready && !_adBusy) {
      _reset(selected);
    }
  }

  Widget _campaignCard(CrowdStage stage) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: const Color(0xff0a151e),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xff344856)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'CAPÍTULO ${(stage.level - 1) ~/ 12 + 1}  ·  $_rank',
          style: const TextStyle(
            color: _gold,
            fontSize: 12,
            fontWeight: FontWeight.w900,
            letterSpacing: 1,
          ),
        ),
        Text(
          '$_totalStars estrellas de campaña · ${_frontier - 1} misiones',
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            for (var i = 0; i < 12; i++)
              Expanded(
                child: Container(
                  height: 5,
                  margin: const EdgeInsets.only(right: 2),
                  decoration: BoxDecoration(
                    color: i < (stage.level - 1) % 12
                        ? _gold
                        : i == (stage.level - 1) % 12
                        ? _blue
                        : const Color(0xff344856),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '${LegionMode.forLevel(stage.level).title} · ${CrowdTheater.forLevel(stage.level).title}\n${LegionMode.forLevel(stage.level).mission}',
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
        Text(
          'Jefe: ${CrowdTheater.forLevel(stage.level).commander}${stage.level % 5 == 0 ? ' · élite' : ''}',
          style: const TextStyle(color: _gold, fontSize: 12),
        ),
        Text(
          'Estrella extra: $_goal órdenes $_objectiveName\nEstrella extra: $_survivorTarget supervivientes',
          style: const TextStyle(color: Colors.white, fontSize: 12),
        ),
        if (_frontier > 1)
          TextButton.icon(
            onPressed: _adBusy ? null : _openArchive,
            icon: const Icon(Icons.map_outlined, size: 16),
            label: Text(
              _replay
                  ? 'Misiones · volver al frente'
                  : 'Repetir misiones y mejorar estrellas',
            ),
            style: TextButton.styleFrom(
              foregroundColor: _gold,
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 30),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        const SizedBox(height: 8),
        const Text(
          'ESTANDARTE · reduce bajas de su orden especial',
          style: TextStyle(
            color: Colors.white70,
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            for (final banner in LegionBanner.values)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: InkWell(
                    onTap: _bannerUnlocked(banner) && !_adBusy
                        ? () => setState(() => _banner = banner)
                        : null,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 7,
                        horizontal: 2,
                      ),
                      decoration: BoxDecoration(
                        color: banner == _banner
                            ? Color(banner.color).withValues(alpha: .18)
                            : const Color(0xff192833),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: banner == _banner
                              ? Color(banner.color)
                              : Colors.transparent,
                        ),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            _bannerUnlocked(banner)
                                ? _orderIcon(banner.specialty)
                                : Icons.lock_outline,
                            color: Color(banner.color),
                            size: 21,
                          ),
                          Text(
                            banner.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                            ),
                          ),
                          Text(
                            _bannerUnlocked(banner)
                                ? banner.specialty.title
                                : banner == LegionBanner.wolf
                                ? 'Nv. 4'
                                : 'Nv. 8',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );

  Widget _enemySignal(CrowdBattle battle) {
    final threat = battle.intent;
    final icon = switch (threat) {
      LegionThreat.charge => Icons.bolt_rounded,
      LegionThreat.shield => Icons.shield_rounded,
      LegionThreat.volley => Icons.arrow_downward_rounded,
    };
    final interval = battle.strikes == 0 ? 1.55 : battle.interval;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 240),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 7, 14, 8),
        decoration: BoxDecoration(
          color: const Color(0xee171d23),
          border: Border.all(color: _red, width: 1.5),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'ENEMIGO',
              style: TextStyle(
                color: _red,
                fontSize: 10,
                letterSpacing: 2,
                fontWeight: FontWeight.w800,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: _red, size: 22),
                const SizedBox(width: 6),
                Text(
                  LegionMode.forLevel(_stage?.level ?? 1).threatTitle(threat),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return SizedBox(
                  height: 6,
                  child: Stack(
                    children: [
                      const Positioned.fill(
                        child: ColoredBox(color: Color(0xff35434c)),
                      ),
                      Positioned(
                        left: width * .12 / interval,
                        width: width * .34 / interval,
                        top: 0,
                        bottom: 0,
                        child: const ColoredBox(color: _gold),
                      ),
                      Positioned(
                        left: (width * battle.timing - 2)
                            .clamp(0.0, math.max(0.0, width - 4))
                            .toDouble(),
                        width: 4,
                        top: 0,
                        bottom: 0,
                        child: const ColoredBox(color: Colors.white),
                      ),
                    ],
                  ),
                );
              },
            ),
            if (_guided && battle.order == null) ...[
              const SizedBox(height: 5),
              Text(
                'Tutorial: pulsa ${threat.counter.title}',
                style: const TextStyle(
                  color: _gold,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _battlePanel(CrowdBattle battle) {
    final choice = battle.order;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'TUS ÓRDENES',
                style: TextStyle(
                  color: _blue,
                  fontWeight: FontWeight.w900,
                  fontSize: 12,
                  letterSpacing: 1,
                ),
              ),
            ),
            Text(
              '${_objectiveCount + (_precisionMission ? battle.perfectCount : battle.correct)}/$_goal ${_precisionMission ? 'perfectas' : 'aciertos'}',
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          !_duelReady
              ? (_duelHold > 0
                    ? 'Resolviendo maniobra…'
                    : 'Cambio de perspectiva…')
              : choice == null
              ? 'Responde antes del impacto'
              : '${choice.title} preparada',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final order in LegionOrder.values)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: _orderButton(battle, order),
                ),
              ),
          ],
        ),
        const SizedBox(height: 5),
        if (_rallyFlash > 0 && _notice.startsWith('¡Contraataque!'))
          Text(
            _notice,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _gold,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          )
        else if (battle.strikes > 0)
          Text(
            '${battle.result} · −$_lastLoss tuyos / −$_lastDamage rivales',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: battle.result == 'Orden fallida'
                  ? _red
                  : battle.result == 'Choque sin orden'
                  ? Colors.white70
                  : _blue,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          )
        else
          const Text(
            'Una orden por choque · Dorado = precisión',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, fontSize: 11),
          ),
        const SizedBox(height: 4),
        OutlinedButton.icon(
          onPressed: _canRally ? _rally : null,
          style: OutlinedButton.styleFrom(
            foregroundColor: _gold,
            padding: EdgeInsets.zero,
            minimumSize: const Size(0, 32),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          icon: const Icon(Icons.flash_on, size: 17),
          label: Text(
            battle.hasRallied
                ? 'Contraataque usado en esta batalla'
                : _rallyUsed && _supplies < 2
                ? 'Contraataque agotado'
                : 'Contraataque · −${battle.rallyDamage} rivales · ${_rallyUsed ? '2 sellos' : 'gratis'}',
            style: const TextStyle(fontSize: 11),
          ),
        ),
      ],
    );
  }

  Widget _orderButton(CrowdBattle battle, LegionOrder order) {
    final picked = battle.order == order;
    final hint =
        _guided &&
        _duelReady &&
        battle.canCommand &&
        order == battle.intent.counter;
    return Semantics(
      selected: picked,
      button: true,
      label: order.title,
      child: FilledButton(
        onPressed: _duelReady && battle.canCommand
            ? () => _command(order)
            : null,
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          minimumSize: const Size(0, 59),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          backgroundColor: hint
              ? const Color(0xff285552)
              : const Color(0xff29353c),
          foregroundColor: Colors.white,
          disabledBackgroundColor: picked
              ? const Color(0xff604d2b)
              : const Color(0xff232c31),
          disabledForegroundColor: Colors.white70,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
            side: BorderSide(
              color: picked
                  ? _gold
                  : hint
                  ? _blue
                  : const Color(0xff49565d),
            ),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_orderIcon(order), size: 22),
            const SizedBox(height: 3),
            Text(
              order.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, String value, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
    decoration: BoxDecoration(
      color: const Color(0xff19232a),
      borderRadius: BorderRadius.circular(5),
      border: Border.all(color: const Color(0xff45535b)),
    ),
    child: Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    ),
  );
}

class _RoadPainter extends CustomPainter {
  _RoadPainter({
    required this.stage,
    required this.distance,
    required this.index,
    required this.count,
    required this.x,
    required this.time,
    required this.enemy,
    required this.combat,
    required this.impact,
    required this.rally,
    required this.banner,
    this.intent,
    this.order,
    this.selectedLane,
    this.duel,
    this.duelBlend = 0,
    this.retreat = false,
  });
  final LegionDuel? duel;
  final double duelBlend;
  final bool retreat;
  final int? selectedLane;
  final LegionBanner banner;
  final LegionThreat? intent;
  final LegionOrder? order;
  final CrowdStage stage;
  final double distance, x, time, combat, impact, rally;
  final int index, count, enemy;
  late Size s;
  static const _view = 46.0;
  double _perspective(double z) => 1 / (1 + math.max(-3.0, z) * .10);
  Offset _p(double lane, double z) {
    final k = _perspective(z);
    return Offset(
      s.width / 2 + lane * s.width * .46 * k,
      s.height * (.17 + .58 * k),
    );
  }

  void _quad(Canvas c, List<Offset> points, Color color) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    path.close();
    c.drawPath(path, Paint()..color = color);
  }

  void _line(Canvas c, Offset a, Offset b, Color color, double width) =>
      c.drawLine(
        a,
        b,
        Paint()
          ..color = color
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round,
      );
  void _label(
    Canvas c,
    String label,
    Offset center,
    double size,
    Color color, {
    bool dark = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: FontWeight.w900,
          shadows: [
            Shadow(
              color: dark ? Colors.white54 : Colors.black54,
              blurRadius: 3,
              offset: const Offset(0, 1),
            ),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas c, Size size) {
    s = size;
    final blend = Curves.easeInOutCubic.transform(duelBlend);
    if (duel != null && blend >= .999) {
      duel!.paint(c, size);
      return;
    }
    final scenery = CrowdScenery(
      CrowdTheater.forLevel(stage.level),
      s,
      distance,
      time,
      stage.level,
      _p,
    );
    const far = _view + 16;
    if (_mode == LegionMode.air) {
      _airCorridor(c, far);
    } else {
      scenery.background(c);
      _quad(c, [
        _p(-1.06, far),
        _p(1.06, far),
        _p(1.06, -3),
        _p(-1.06, -3),
      ], Color.lerp(scenery.road, Colors.black, .28)!);
      final start = (distance / 4).floor() * 4;
      for (var i = 17; i >= -1; i--) {
        final z = start + i * 4 - distance;
        if (z + 4 < -3 || z > far) continue;
        final near = math.max(-3.0, z);
        scenery.roadTile(c, near, z + 4, start ~/ 4 + i);
      }
      scenery.roadside(c);
    }
    if (!retreat &&
        enemy == 0 &&
        index < stage.waves.length &&
        !stage.waves[index].boss) {
      final next = stage.waves[index];
      final z = (next.distance - distance).clamp(0.0, _view).toDouble();
      final lane = selectedLane == null
          ? 0.0
          : selectedLane == 0
          ? -.49
          : .49;
      if (lane != 0) {
        _quad(c, [
          _p(lane - .28, z),
          _p(lane + .28, z),
          _p(lane + .28, .5),
          _p(lane - .28, .5),
        ], const Color(0x4473b8af));
        for (var arrow = 1.0; arrow < z; arrow += 3) {
          _line(
            c,
            _p(lane - .10, arrow),
            _p(lane, arrow + .6),
            const Color(0xffa5d8ce),
            2,
          );
          _line(
            c,
            _p(lane, arrow + .6),
            _p(lane + .10, arrow),
            const Color(0xffa5d8ce),
            2,
          );
        }
      }
    }
    final finishZ = stage.finish - distance;
    if (finishZ >= -3 && finishZ < far) {
      for (var i = 0; i < 10; i++) {
        final a = -1 + i * .2, b = a + .2;
        _quad(c, [
          _p(a, finishZ),
          _p(b, finishZ),
          _p(b, finishZ + .8),
          _p(a, finishZ + .8),
        ], i.isEven ? Colors.white : _navy);
      }
    }
    for (var i = stage.waves.length - 1; i >= index; i--) {
      final wave = stage.waves[i];
      final z = wave.distance - distance;
      if (z > _view || z < -.5 || (i == index && (enemy > 0 || retreat))) {
        continue;
      }
      if (wave.isGate) {
        for (var lane = 0; lane < 2; lane++) {
          _gate(c, wave.gates[lane], lane, z, cache: wave.supplyLane == lane);
        }
      } else if (wave.boss) {
        _group(c, wave.enemies.first, 0, z + 1, _red, false, boss: true);
      } else {
        for (var lane = 0; lane < 2; lane++) {
          _group(
            c,
            wave.enemies[lane],
            lane == 0 ? -.5 : .5,
            z + 1,
            _red,
            false,
          );
        }
      }
    }
    if (!retreat && enemy > 0 && index < stage.waves.length) {
      _melee(c, stage.waves[index].boss);
    } else {
      _group(c, count, x, .1, _blue, true);
    }
    if (_mode != LegionMode.air) scenery.atmosphere(c);
    final frame = Offset.zero & s;
    c.drawRect(
      frame,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, .10),
          radius: .88,
          colors: const [
            Colors.transparent,
            Colors.transparent,
            Color(0x66101b25),
          ],
          stops: const [0, .55, 1],
        ).createShader(frame),
    );
    if (duel != null && blend > 0) {
      c.saveLayer(
        frame,
        Paint()..color = Colors.white.withValues(alpha: blend),
      );
      duel!.paint(c, size);
      c.restore();
    }
  }

  void _airCorridor(Canvas c, double far) {
    final frame = Offset.zero & s;
    c.drawRect(
      frame,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xff235c8b),
            Color(0xff78bfdc),
            Color(0xffb5dce4),
            Color(0xff527c99),
          ],
          stops: [0, .24, .36, 1],
        ).createShader(frame),
    );
    final horizon = s.height * .17;
    c.drawRect(
      Rect.fromLTWH(0, horizon - 6, s.width, 12),
      Paint()..color = const Color(0x337ce2ff),
    );
    for (var i = 0; i < 34; i++) {
      final z = ((i * 6.7 - distance) % 70 + 70) % 70;
      final lane = math.sin(i * 3.71) * 2.4;
      final p = _p(lane, z);
      final k = _perspective(z);
      for (var j = 0; j < 4; j++) {
        final cloud = Rect.fromCenter(
          center: p + Offset((j - 1.5) * 27 * k, -j * 4 * k + 22 * k),
          width: (80 + j * 12) * k,
          height: (18 + j * 5) * k,
        );
        c.drawOval(cloud, Paint()..color = const Color(0x77f1f9fc));
      }
    }
    for (final lane in [-1.0, 1.0]) {
      for (var i = 0; i < 16; i++) {
        final z = ((i * 4.0 - distance) % far + far) % far;
        _line(
          c,
          _p(lane, z),
          _p(lane, z + 1.5),
          const Color(0x77e1faff),
          math.max(.7, 1.8 * _perspective(z)),
        );
      }
    }
  }

  void _melee(Canvas c, bool boss) {
    final advance = Curves.easeOutCubic.transform(
      (combat / .58).clamp(0.0, 1.0).toDouble(),
    );
    final center = Offset(_p(x, 4.2).dx, s.height * .51);
    final scale = math
        .min(s.width / 365, s.height / 570)
        .clamp(.45, 1.35)
        .toDouble();
    final units = <({Offset pos, bool ally, int id, double size})>[];
    final shake = math.sin(time * 82) * impact * 14 * scale;
    c.save();
    c.translate(shake, 0);
    final aura = Rect.fromCenter(
      center: center,
      width: 150 * scale,
      height: 86 * scale,
    );
    c.drawOval(
      aura,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xfffbc17b).withValues(alpha: .12 + impact),
            Colors.transparent,
          ],
        ).createShader(aura),
    );
    for (final ally in [true, false]) {
      final total = ally ? count : enemy;
      final visible = math.min(total, math.min(24, _mode.visibleLimit));
      final cols = math.min(
        _mode.columns,
        math.max(1, math.sqrt(visible).ceil()),
      );
      for (var i = 0; i < visible; i++) {
        final row = i ~/ cols;
        final col = i % cols;
        final wide = ally
            ? order == LegionOrder.arc
            : intent == LegionThreat.volley;
        final spread =
            (col - (math.min(cols, visible - row * cols) - 1) / 2) *
            (wide ? 23.0 : 19.0) *
            (_mode == LegionMode.infantry ? 1.0 : 1.65);
        final phase = combat * 13 + i * 1.71;
        final attack =
            advance * math.pow(math.max(0.0, math.sin(phase)), 2).toDouble();
        final side = ally ? 1.0 : -1.0;
        final px =
            center.dx +
            (spread + math.sin(i * 4.19 + combat * 3) * 4 + (ally ? -4 : 4)) *
                scale;
        final push = ally && order == LegionOrder.dash
            ? 10.0
            : !ally && intent == LegionThreat.charge
            ? 6.0
            : 0.0;
        final py =
            center.dy +
            side *
                (39 * (1 - advance) +
                    5 +
                    row *
                        (_mode == LegionMode.infantry
                            ? 13
                            : _mode == LegionMode.air
                            ? 32
                            : 26) -
                    attack * (row == 0 ? 14 : 6) -
                    push) *
                scale;
        units.add((
          pos: Offset(px, py),
          ally: ally,
          id: i,
          size: (boss && !ally && i == 0) ? 1.6 : 1.05,
        ));
      }
    }
    units.sort((a, b) => a.pos.dy.compareTo(b.pos.dy));
    for (final unit in units) {
      _soldier(
        c,
        unit.pos,
        unit.size,
        unit.ally ? _blue : _red,
        combat * 13 + unit.id * 1.71,
        player: unit.ally,
        fighting: advance > .75,
        commander: boss && !unit.ally && unit.id == 0,
        roadView: false,
      );
    }
    if (intent != null && advance > .7) {
      final pulse = .45 + math.sin(combat * 9) * .17;
      final cue = center - Offset(0, 16 * scale);
      final cuePaint = Paint()
        ..color = _gold.withValues(alpha: pulse)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7 * scale;
      if (intent == LegionThreat.charge) {
        for (var i = 0; i < 3; i++) {
          final yy = cue.dy - 18 * scale + i * 9 * scale;
          final path = Path()
            ..moveTo(cue.dx - 12 * scale, yy - 4 * scale)
            ..lineTo(cue.dx, yy + 3 * scale)
            ..lineTo(cue.dx + 12 * scale, yy - 4 * scale);
          c.drawPath(path, cuePaint);
        }
      } else if (intent == LegionThreat.shield) {
        c.drawArc(
          Rect.fromCenter(center: cue, width: 100 * scale, height: 32 * scale),
          math.pi * .10,
          math.pi * .80,
          false,
          cuePaint,
        );
      } else {
        for (var i = 0; i < 3; i++) {
          final start = cue + Offset((i - 1) * 32 * scale, -37 * scale);
          final end = cue + Offset((i - 1) * 44 * scale, 4 * scale);
          final path = Path()
            ..moveTo(start.dx, start.dy)
            ..quadraticBezierTo(
              start.dx - 8 * scale,
              start.dy - 19 * scale,
              end.dx,
              end.dy,
            );
          c.drawPath(path, cuePaint);
        }
      }
    }
    if (advance > .85 && impact > 0) {
      final age = 1 - impact / .20;
      for (var i = 0; i < 12; i++) {
        final a = i * 2.399 + (combat * 4).floor();
        final r = (12 + age * 38 + i % 3 * 7) * scale;
        final v =
            center +
            Offset(math.cos(a) * r, math.sin(a) * r * .58 - 12 * scale);
        _line(
          c,
          v,
          v + Offset(math.cos(a) * 9 * scale, math.sin(a) * 9 * scale),
          const Color(
            0xffffdd89,
          ).withValues(alpha: (1 - age).clamp(0.0, 1.0).toDouble()),
          2.5 * scale,
        );
      }
      for (var i = 0; i < 5; i++) {
        final dx = math.sin(i * 3.9 + combat.floor()) * (32 + age * 38) * scale;
        final p = center + Offset(dx, (10 + i * 5) * scale);
        c.drawOval(
          Rect.fromCenter(
            center: p,
            width: (9 + age * 14) * scale,
            height: (4 + age * 6) * scale,
          ),
          Paint()
            ..color = const Color(
              0xffd4c2a8,
            ).withValues(alpha: (1 - age) * .30),
        );
      }
      for (var i = 0; i < 2; i++) {
        final p =
            center +
            Offset(
              (i == 0 ? -1 : 1) * (15 + age * 50) * scale,
              (i == 0 ? 1 : -1) * 9 * scale,
            );
        c.save();
        c.translate(p.dx, p.dy);
        c.rotate((i == 0 ? 1 : -1) * age * 1.5);
        final fragment = Path()
          ..moveTo(-5 * scale, -8 * scale)
          ..lineTo(4 * scale, -12 * scale)
          ..lineTo(6 * scale, 1 * scale)
          ..lineTo(0, 5 * scale)
          ..close();
        c.drawPath(
          fragment,
          Paint()..color = const Color(0xffc8b18a).withValues(alpha: 1 - age),
        );
        c.restore();
      }
    }
    if (rally > 0) {
      final age = 1 - rally / .65;
      c.drawOval(
        Rect.fromCenter(
          center: center,
          width: (45 + age * 195) * scale,
          height: (24 + age * 90) * scale,
        ),
        Paint()
          ..color = const Color(0xffffce69).withValues(alpha: 1 - age)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4 * scale * (1 - age),
      );
    }
    c.restore();
    if (_mode == LegionMode.infantry || _mode == LegionMode.cavalry) {
      _standard(
        c,
        center + Offset(-55 * scale, 23 * scale),
        .9,
        Color(banner.color),
      );
    }
    if (boss) {
      _label(
        c,
        CrowdTheater.forLevel(stage.level).commander,
        center - Offset(0, 95 * scale),
        12 * scale,
        _gold,
      );
    }
  }

  void _gate(
    Canvas c,
    CrowdGate gate,
    int lane,
    double z, {
    bool cache = false,
  }) {
    final k = _perspective(z);
    final l = _p(lane == 0 ? -.98 : .025, z),
        r = _p(lane == 0 ? -.025 : .98, z);
    final h = math.min(94.0, s.width * .25) * k;
    final color = gate.positive
        ? const Color(0xff61d6b8)
        : const Color(0xffe77c62);
    final rect = Rect.fromLTRB(l.dx, l.dy - h, r.dx, r.dy);
    final arch = Path()
      ..moveTo(l.dx, l.dy)
      ..lineTo(l.dx, l.dy - h * .67)
      ..quadraticBezierTo(
        rect.center.dx,
        rect.top - h * .28,
        r.dx,
        r.dy - h * .67,
      )
      ..lineTo(r.dx, r.dy);
    final field = Path.from(arch)..close();
    c.drawPath(
      field,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: .13), color.withValues(alpha: .01)],
        ).createShader(rect),
    );
    c.drawPath(
      arch,
      Paint()
        ..color = color.withValues(alpha: .16)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12 * k
        ..strokeCap = StrokeCap.round,
    );
    c.drawPath(
      arch,
      Paint()
        ..color = const Color(0xff21363e)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7 * k
        ..strokeCap = StrokeCap.round,
    );
    c.drawPath(
      arch,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * k
        ..strokeCap = StrokeCap.round,
    );
    for (final p in [l, r]) {
      c.drawOval(
        Rect.fromCenter(center: p, width: 18 * k, height: 7 * k),
        Paint()..color = const Color(0xff1b282e),
      );
      c.drawCircle(p - Offset(0, h * .68), 3.4 * k, Paint()..color = _gold);
    }
    final plate = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: rect.center + Offset(0, -h * .18),
        width: (r.dx - l.dx) * .78,
        height: h * .40,
      ),
      Radius.circular(5 * k),
    );
    c.drawRRect(plate, Paint()..color = const Color(0xe51c2a31));
    c.drawRRect(
      plate,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5 * k,
    );
    _label(c, gate.label, plate.outerRect.center, math.max(8.0, 29 * k), color);
    if (cache) {
      final p = Offset(rect.center.dx, rect.top - h * .04);
      final rune = Path()
        ..moveTo(p.dx, p.dy - 9 * k)
        ..lineTo(p.dx + 7 * k, p.dy)
        ..lineTo(p.dx, p.dy + 9 * k)
        ..lineTo(p.dx - 7 * k, p.dy)
        ..close();
      c.drawPath(rune, Paint()..color = const Color(0xff28373b));
      c.drawPath(
        rune,
        Paint()
          ..color = _gold
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * k,
      );
      c.drawCircle(p, 2.5 * k, Paint()..color = _gold);
    }
  }

  void _group(
    Canvas c,
    int total,
    double lane,
    double z,
    Color color,
    bool player, {
    bool boss = false,
  }) {
    if (total <= 0) return;
    final visible = math.min(
      total,
      player
          ? _mode.visibleLimit
          : z > 15
          ? math.min(10, _mode.visibleLimit)
          : math.min(20, _mode.visibleLimit),
    );
    final cols = math.min(
      player ? _mode.columns : math.min(6, _mode.columns),
      math.max(1, math.sqrt(visible).ceil()),
    );
    final rows = (visible / cols).ceil();
    final spread = math.min(
      _mode == LegionMode.air ? .96 : .76,
      _mode.spread * cols,
    );
    for (var row = rows - 1; row >= 0; row--) {
      final n = math.min(cols, visible - row * cols);
      for (var i = 0; i < n; i++) {
        final lx = (lane + (i - (n - 1) / 2) * spread / cols)
            .clamp(-.92, .92)
            .toDouble();
        final zz = z + row * _mode.rowSpacing + (i % 2) * .14;
        final k = _perspective(zz);
        final p = _p(lx, zz);
        _soldier(
          c,
          p,
          k * (boss ? 1.16 : 1),
          color,
          time * 12 + i * 1.9 + row * .7,
          player: player,
          commander: boss && row == 0 && i == 0,
          roadView: true,
        );
      }
    }
    final k = _perspective(z);
    final anchor =
        _p(lane, z + rows * _mode.rowSpacing) - Offset(0, (boss ? 53 : 44) * k);
    if (player && total > 0 && _mode == LegionMode.infantry) {
      _standard(
        c,
        _p(
          (lane - .14).clamp(-.92, .92).toDouble(),
          z + rows * _mode.rowSpacing,
        ),
        k,
        Color(banner.color),
      );
    }
    final text = boss ? 'JEFE $total' : '$total';
    final font = math.max(10.0, 19 * k);
    final w = font * (text.length * .65 + 1);
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: anchor, width: w, height: font * 1.45),
        Radius.circular(6 * k),
      ),
      Paint()..color = _navy.withValues(alpha: .92),
    );
    _label(c, text, anchor, font, color);
  }

  LegionMode get _mode => LegionMode.forLevel(stage.level);

  void _soldier(
    Canvas c,
    Offset p,
    double k,
    Color color,
    double phase, {
    required bool player,
    bool fighting = false,
    bool commander = false,
    bool roadView = false,
  }) {
    final scale = math.min(1.35, s.width / 365) * k * (commander ? 1.10 : 1.0);
    LegionUnitArt.draw(
      c,
      p,
      scale,
      _mode,
      player ? Color.lerp(color, Color(banner.color), .24)! : color,
      phase,
      ally: player,
      fighting: fighting,
      commander: commander,
      order: order,
      roadView: roadView,
      banner: banner,
    );
  }

  void _standard(Canvas c, Offset p, double k, Color color) {
    if (k <= 0) return;
    final scale = k * math.min(1.3, s.width / 365);
    c.save();
    c.translate(p.dx, p.dy);
    c.scale(scale);
    _line(
      c,
      const Offset(0, 0),
      const Offset(0, -62),
      const Color(0xff534635),
      2.6,
    );
    _line(c, const Offset(-1, -62), const Offset(-1, -3), _gold, .8);
    c.drawCircle(const Offset(0, -63), 2.8, Paint()..color = _gold);
    final wave = math.sin(time * 4) * 4;
    final flag = Path()
      ..moveTo(1, -58)
      ..quadraticBezierTo(13, -62 + wave, 26, -57)
      ..lineTo(23, -34)
      ..quadraticBezierTo(11, -39 + wave, 1, -35)
      ..close();
    c.drawPath(
      flag,
      Paint()
        ..shader = LinearGradient(
          colors: [color, Color.lerp(color, Colors.black, .56)!],
        ).createShader(const Rect.fromLTWH(0, -62, 27, 28)),
    );
    c.drawPath(
      flag,
      Paint()
        ..color = _gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    final emblem = Path()
      ..moveTo(13, -54 + wave * .35)
      ..lineTo(19, -47)
      ..lineTo(13, -40 + wave * .35)
      ..lineTo(7, -47)
      ..close();
    c.drawPath(emblem, Paint()..color = _gold);
    c.restore();
  }

  @override
  bool shouldRepaint(covariant _RoadPainter oldDelegate) => true;
}

class _LaneAssault extends StatefulWidget {
  const _LaneAssault({super.key, required this.level, required this.banner, required this.onWin});
  final int level;
  final LegionBanner banner;
  final Future<void> Function() onWin;
  @override
  State<_LaneAssault> createState() => _LaneAssaultState();
}

class _LaneObject {
  _LaneObject(this.lane, this.position, this.kind, this.value, {this.reward = 0});
  final int lane, kind, reward;
  double position;
  int value;
  bool used = false;
  int hitPoints = 0;
}

class _LaneAssaultState extends State<_LaneAssault>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker ticker;
  Duration? last;
  final objects = <_LaneObject>[];
  double distance = 0, x = 0, target = 0, shot = 0, clock = 0, hordeShot = 0;
  int count = 8;
  late _LaneObject horde;
  late int initialEnemies;
  double get progress => (1 - horde.value / initialEnemies).clamp(0.0, 1.0).toDouble();
  bool clash = false;
  bool running = false, won = false, lost = false, saving = false;
  String? error;
  static const courseLength = 260.0;
  static const roadSpeed = 2.9;
  static const hordeSpeed = 1.04;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    reset();
    ticker = createTicker(tick)..start();
  }

  void reset() {
    objects.clear();
    final random = math.Random(widget.level);
    final tier = math.min(12, widget.level ~/ 4 - 1);
    for (var i = 0; i < 18; i++) {
      final pos = 8.0 + i * 12;
      final side = random.nextBool() ? -1 : 1;
      objects.add(_LaneObject(side, pos, 0, 5 + i ~/ 3));
      objects.add(_LaneObject(-side, pos, i == 3 || i == 11 ? 1 : 2,
        i == 3 || i == 11 ? 2 : 20 + i * 5 + tier * 3, reward: 12 + i));
    }
    initialEnemies = 420 + tier * 35;
    horde = _LaneObject(0, 54, 3, initialEnemies, reward: 4);
    objects.add(horde);
    distance = x = target = shot = clock = hordeShot = 0;
    count = 8;
    clash = false;
    running = won = lost = saving = false;
    error = null;
  }

  void tick(Duration now) {
    final prev = last;
    last = now;
    if (!running || prev == null) return;
    final dt = ((now - prev).inMicroseconds / 1000000).clamp(0.0, .05).toDouble();
    setState(() {
      clock += dt;
      x += (target - x) * (1 - math.exp(-dt * 22));
      distance = math.min(courseLength, distance + dt * roadSpeed);
      final lane = x < -.33 ? -1 : x > .33 ? 1 : 0;
      for (final o in objects) {
        if (o.kind == 3 && !o.used) {
          o.position = math.max(distance + 3, distance + math.max(3.0, 54 - clock * hordeSpeed));
        }
      }
      shot += dt;
      while (shot >= .12) {
        shot -= .12;
        final targets = objects.where((o) => !o.used && o.value > 0 &&
          (o.kind == 2 || o.kind == 3) && (o.lane == lane || (o.kind == 3 && lane == 0)) &&
          o.position >= distance && o.position - distance <= 55).toList()
          ..sort((a,b) => a.position.compareTo(b.position));
        if (targets.isNotEmpty) {
          final o = targets.first;
          final damage = math.max(1, math.sqrt(count).floor());
          if (o.kind == 3) {
            o.hitPoints += damage;
            final defeated = math.min(o.value, o.hitPoints ~/ o.reward);
            o.hitPoints -= defeated * o.reward;
            o.value -= defeated;
            if (o.value == 0) o.used = true;
          } else {
            o.value = math.max(0, o.value - damage);
          }
        }
      }
      for (final o in objects) {
        if (o.used || o.kind == 3 || o.position > distance) continue;
        o.used = true;
        if (o.lane != lane) continue;
        if (o.kind == 0) count += o.value;
        if (o.kind == 1) count *= o.value;
        if (o.kind == 2) count += o.value == 0 ? o.reward : -math.min(count, o.value);
        count = math.min(180, count);
      }
      hordeShot += dt;
      if (hordeShot >= .25) {
        hordeShot -= .25;
        for (final o in objects) {
          if (o.used || o.kind != 3 || o.position > distance + 3.1) continue;
          if (o.lane == lane || o == horde) {
            final loss = math.min(count, math.max(1, o.value ~/ 8));
            count -= loss;
            o.value = math.max(0, o.value - loss);
            if (o.value == 0) o.used = true;
          } else if (o != horde) {
            o.used = true;
          }
        }
      }
      if (count <= 0 || horde.value == 0) {
        running = false;
        lost = count <= 0;
        won = !lost;
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && mounted) setState(() => running = false);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ticker.dispose();
    super.dispose();
  }

  Future<void> finish() async {
    if (!won || saving) return;
    setState(() { saving = true; error = null; });
    try {
      await widget.onWin();
    } catch (_) {
      if (mounted) setState(() { saving = false; error = 'No se pudo guardar'; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _navy,
      appBar: AppBar(title: Text('Asalto de carriles · ${widget.level}'), actions: [
        IconButton(onPressed: won || lost ? null : () => setState(() => running = !running), icon: Icon(running ? Icons.pause : Icons.play_arrow)),
      ]),
      body: SafeArea(child: LayoutBuilder(builder: (context, box) {
        void steer(double dx) => target = ((dx / box.maxWidth - .5) / .31).clamp(-1.0, 1.0).toDouble();
        return Stack(fit: StackFit.expand, children: [
          GestureDetector(behavior: HitTestBehavior.opaque,
            onPanDown: (d) => steer(d.localPosition.dx),
            onPanUpdate: (d) => steer(d.localPosition.dx),
            child: CustomPaint(painter: _LaneAssaultPainter(objects, distance, x, count, clock, widget.banner, initialEnemies))),
          Positioned(top: 12, left: 20, right: 20, child: Column(children: [
            LinearProgressIndicator(value: progress),
            Text('$count aliados · ${(progress * 100).floor()}% · ${horde.value} rivales', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ])),
          if (!running) Center(child: Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(won ? '¡Victoria!' : lost ? 'Intenta nuevamente' : 'Asalto de carriles'),
            if (!won && !lost) const Text('Desliza, elige las mejores puertas y supera a la horda.'),
            if (error != null) Text(error!),
            FilledButton(onPressed: saving ? null : won ? finish : () => setState(() { if (lost) reset(); running = true; }), child: Text(won ? 'Continuar' : lost ? 'Reintentar' : 'Jugar')),
          ])))),
        ]);
      })),
    );
  }
}

class _LaneAssaultPainter extends CustomPainter {
  _LaneAssaultPainter(this.objects, this.distance, this.x, this.count, this.clock, this.banner, this.initialEnemies);
  final LegionBanner banner;
  final int initialEnemies;
  static const viewDepth = 55.0;
  final List<_LaneObject> objects;
  final double distance, x, clock;
  final int count;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final p = Paint();
    double perspective(double gap) =>
        (1 - gap / viewDepth).clamp(0.0, 1.20).toDouble();
    double laneWidth(double gap) => w * (.075 + .23 * perspective(gap));
    Offset project(double lane, double gap) {
      final t = perspective(gap);
      final y = gap > viewDepth
          ? .08 - (gap - viewDepth) * .008
          : .08 + .70 * t * t;
      return Offset(w / 2 + lane * laneWidth(gap), h * y);
    }
    Path strip(double left, double right, double far, double near) {
      final steps = math.max(1, ((far - near).abs() / 2.5).ceil());
      final start = project(left, far);
      final path = Path()..moveTo(start.dx, start.dy);
      for (var i = 1; i <= steps; i++) {
        final point = project(left, far + (near - far) * i / steps);
        path.lineTo(point.dx, point.dy);
      }
      for (var i = steps; i >= 0; i--) {
        final point = project(right, far + (near - far) * i / steps);
        path.lineTo(point.dx, point.dy);
      }
      return path..close();
    }
    void surface(double left, double right, double far, double near, Color color) {
      canvas.drawPath(strip(left, right, far, near), p..color = color);
    }
    const far = 65.0, near = -10.5;
    canvas.drawRect(Offset.zero & size, p..shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xff52634a), Color(0xff7c8e5a)],
    ).createShader(Offset.zero & size));
    p.shader = null;
    surface(-1.84, 1.84, far, near, const Color(0xff8b9074));
    surface(-1.65, 1.65, far, near, const Color(0xffa3a49a));
    surface(-1.53, 1.53, far, near, const Color(0xff484c50));
    surface(-.51, .51, far, near, const Color(0xff55595c));
    for (final side in [-1.0, 1.0]) {
      surface(side * 1.49, side * 1.53, far, near, const Color(0xffc7c9c3));
      surface(side * 1.59, side * 1.65, far, near, const Color(0xff767a72));
      for (var i = -10; i < 31; i++) {
        final gap = i * 4.0 - distance % 4.0;
        if (gap < near || gap > viewDepth) continue;
        surface(side * 1.53, side * 1.59, gap + 3.86, gap,
          i.isEven ? const Color(0xffd4d4cd) : const Color(0xffb7bab4));
      }
    }
    for (final lane in [-.5, .5]) {
      for (var i = -5; i < 23; i++) {
        final gap = i * 2.7 - distance % 2.7;
        if (gap < near || gap > viewDepth) continue;
        surface(lane - .014, lane + .014, gap + 1.3, gap, const Color(0xffd4d6d4));
      }
    }
    void label(String value, Offset center, double font) {
      final tp = TextPainter(text: TextSpan(text: value, style: TextStyle(color: Colors.white, fontSize: font, fontWeight: FontWeight.w900, shadows: const [Shadow(color: Colors.black, blurRadius: 4)])), textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
    }
    final visible = objects.where((o) => !o.used && o.position >= distance && o.position - distance <= viewDepth).toList()
      ..sort((a, b) => b.position.compareTo(a.position));
    for (final o in visible) {
      final gap = o.position - distance;
      final pos = project(o.lane.toDouble(), gap);
      final scale = perspective(gap).clamp(.15, 1.0).toDouble();
      final width = w * (.07 + .16 * scale);
      if (o.kind == 3) {
        const columns = 9;
        const rowStep = .78;
        final firstAlive = initialEnemies - o.value;
        final firstRow = firstAlive ~/ columns;
        final units = <({Offset position, double scale, int index})>[];
        for (var id = initialEnemies - 1; id >= firstAlive; id--) {
          final row = id ~/ columns;
          final col = id % columns;
          final formationGap = gap + (row - firstRow) * rowStep;
          if (formationGap > viewDepth) continue;
          final n = math.min(columns, initialEnemies - row * columns);
          final laneOffset = (col - (n - 1) / 2) * .90 / columns;
          final rowScale = perspective(formationGap).clamp(0.0, 1.0).toDouble();
          final spriteScale = (.23 + .72 * rowScale) *
              (w / 365).clamp(.65, 1.4).toDouble();
          units.add((position: project(laneOffset, formationGap),
            scale: spriteScale, index: id));
        }
        LegionUnitArt.drawInfantryBatch(canvas, units, clock,
            ally: false, banner: banner);
        label('${o.value} · ${o.reward} PV', pos + Offset(0, 9 + 10 * scale), 12 + 8 * scale);
      } else {
        final rect = Rect.fromCenter(center: pos - Offset(0, 14 * scale), width: width, height: 12 + 35 * scale);
        final color = o.kind == 2 && o.value > 0 ? const Color(0xff875c42) : o.kind == 1 ? const Color(0xff2188c9) : const Color(0xff29bd45);
        canvas.drawRRect(RRect.fromRectAndRadius(rect.shift(Offset(0, 4 * scale)), const Radius.circular(5)), p..color = const Color(0xff263344));
        canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(5)), p..color = color);
        canvas.drawRRect(RRect.fromRectAndRadius(rect.deflate(2), const Radius.circular(4)), p..color = Colors.white24..style = PaintingStyle.stroke..strokeWidth = 2);
        p.style = PaintingStyle.fill;
        final value = o.kind == 0 ? '+${o.value}' : o.kind == 1 ? '×${o.value}' : o.value > 0 ? '${o.value}' : '+${o.reward}';
        label(value, rect.center, 10 + 13 * scale);
        if (o.kind == 2 && o.value > 0) label('+${o.reward}', rect.topCenter - Offset(0, 9 * scale), 9 + 10 * scale);
      }
    }
    final player = project(x, 0);
    final columns = math.max(1, math.min(count, math.min(12, math.max(7, math.sqrt(count * 1.4).ceil()))));
    final rows = (count / columns).ceil();
    final columnPitch = math.min(w * .043, w * .26 / columns);
    final rowPitch = math.min(w * .024, h * .16 / math.max(1, rows - 1));
    final allyScale = (columnPitch / 18.5).clamp(.12, .9).toDouble();
    final allies = <({Offset position, double scale, int index})>[];
    for (var row = 0; row < rows; row++) {
      final n = math.min(columns, count - row * columns);
      for (var col = 0; col < n; col++) {
        final pos = player + Offset((col - (n - 1) / 2) * columnPitch, row * rowPitch);
        allies.add((position: pos, scale: allyScale, index: row * columns + col));
      }
    }
    LegionUnitArt.drawInfantryBatch(canvas, allies, clock, ally: true, banner: banner);
    for (var i = 0; i < math.min(count, 14); i++) {
      final phase = (clock * 2.4 + i * .137) % 1;
      final origin = player + Offset((i % 7 - 3) * 9.0, -22);
      final dest = project(x, 55);
      final pos = Offset.lerp(origin, dest, phase)!;
      canvas.drawLine(pos, pos + const Offset(0, -9), p..color = Colors.cyanAccent..strokeWidth = 2.5);
    }
    label('$count', player + const Offset(0, -43), 22);
  }
  @override
  bool shouldRepaint(covariant _LaneAssaultPainter oldDelegate) => true;
}
