import 'dart:async';
import 'dart:convert';
import '../../services/daily_play.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/scheduler.dart';
import '../../services/rewarded_ads.dart';
import '../../services/product_analytics.dart';
import 'marbles_engine.dart';
import 'marbles_ad_streak.dart';
import 'marbles_art.dart';
import 'marbles_progress.dart';
import 'marbles_sound.dart';
import 'marbles_music.dart';
import 'marbles_tournament.dart';
import 'marbles_rewarded_ads.dart';
import 'marbles_reward_gate.dart';

class MarblesGamePage extends StatefulWidget {
  const MarblesGamePage({
    super.key,
    this.showInterstitial,
    this.preloadInterstitial,
  });

  final Future<bool> Function()? showInterstitial;
  final Future<void> Function()? preloadInterstitial;

  @override
  State<MarblesGamePage> createState() => _MarblesGamePageState();
}

class _MarblesGamePageState extends State<MarblesGamePage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final MarblesSound _sound = MarblesSound();
  final MarblesMusic _music = MarblesMusic();
  static String _rewardMaskPref(int level) =>
      'pausabox_canicas_reward_mask_v31_level_$level';
  final MarblesRewardedAds _rewardedAds = MarblesRewardedAds();
  late final MarblesRewardGate _rewardGate;
  bool _adBusy = false;
  Future<void> _pendingRewardSave = Future<void>.value();
  bool _appVisible = true;
  MarbleArt? _art;
  String? _artProblem;
  late final Ticker _ticker;
  late CanicasEngine _game;
  Duration? _lastTick;
  final ValueNotifier<int> _paintFrame = ValueNotifier<int>(0);
  double _hudElapsed = 0;
  static const _snapshotKey = 'pausabox_canicas_active_game_v1';
  SharedPreferences? _snapshotPrefs;
  Future<void> _snapshotWrites = Future<void>.value();
  double _snapshotElapsed = 0;

  CanicasEngine _restoreGame(int level, SharedPreferences prefs) {
    try {
      final raw = prefs.getString(_snapshotKey);
      if (raw != null) {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        if (data['level'] == level) return CanicasEngine.fromSnapshot(data);
      }
    } catch (error) {
      debugPrint('CANICAS restore: $error');
    }
    return CanicasEngine(level: level);
  }

  void _saveSnapshot() {
    final prefs = _snapshotPrefs;
    if (_loading || prefs == null || _artProblem != null) return;
    final active = _game.status == MarbleStatus.playing || _game.status == MarbleStatus.paused;
    final raw = active ? jsonEncode(_game.snapshot()) : null;
    _snapshotWrites = _snapshotWrites.then((_) async {
      try {
        if (raw == null) {
          await prefs.remove(_snapshotKey);
        } else {
          await prefs.setString(_snapshotKey, raw);
        }
      } catch (error) {
        debugPrint('CANICAS save: $error');
      }
    });
  }

  bool _loading = true;
  bool _saved = false;
  int _bestScore = 0;
  MarbleTournamentResult? _tournament;
  bool _tournamentFailed = false;
  final MarblesAdStreak _adStreak = MarblesAdStreak();
  bool _rewardedUsedThisLevel = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _game = CanicasEngine(level: 1);
    _rewardGate = MarblesRewardGate(1);
    _rewardedAds.addListener(_onRewardedAvailability);
    _rewardedAds.preload();
    unawaited(_preloadInterstitial());
    _ticker = createTicker(_onTick)..start();
    _sound.warmUp();
    unawaited(_initialize());
  }

  void _onRewardedAvailability() {
    if (mounted && !_loading) setState(() {});
  }

  Future<void> _initialize() async {
    try {
      final result = await Future.wait<Object>([
        MarblesProgress.unlockedLevel().catchError((Object _) => 1),
        MarblesProgress.bestScore().catchError((Object _) => 0),
        MarbleArt.load(),
        _music.ready.then((_) => true),
        SharedPreferences.getInstance(),
      ]);
      final art = result[2] as MarbleArt;
      if (!mounted) {
        art.dispose();
        return;
      }
      final previous = _art;
      setState(() {
        _art = art;
        _artProblem = art.errors.isEmpty ? null : art.errors.join('\n');
        _bestScore = result[1] as int;
        _snapshotPrefs = result[4] as SharedPreferences;
        _game = _restoreGame(result[0] as int, _snapshotPrefs!);
        _rewardGate.restore(
          _game.level,
          (result[4] as SharedPreferences).getInt(
                _rewardMaskPref(_game.level),
              ) ??
              0,
        );
        _saved = false;
        _lastTick = null;
        _tournament = null;
        _tournamentFailed = false;
        _loading = false;
      });
      previous?.dispose();
      _syncMusic();
    } catch (error) {
      debugPrint('CANICAS V25: error al preparar el juego: $error');
      if (mounted) {
        setState(() {
          _artProblem = error.toString();
          _loading = false;
        });
      }
    }
  }

  void _retryLoading() {
    if (_loading) return;
    setState(() {
      _loading = true;
      _artProblem = null;
    });
    unawaited(_initialize());
  }

  Widget _startupScreen() {
    final failed = !_loading;
    return Scaffold(
      backgroundColor: const Color(0xFF11262D),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final color in const [
                      Color(0xFFFFC765),
                      Color(0xFF3FDEBF),
                      Color(0xFFA18CFF),
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: color,
                            border: Border.all(
                              color: const Color(0xFFF7ECD5),
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 22),
                const Text(
                  'Canicas',
                  style: TextStyle(
                    color: Color(0xFFF7ECD5),
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 9),
                Text(
                  failed
                      ? 'No pudimos cargar el juego'
                      : 'Preparando tu siguiente aventura...',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFAFC8C2),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 25),
                if (!failed)
                  const SizedBox(
                    width: 27,
                    height: 27,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Color(0xFFECC681),
                    ),
                  )
                else ...[
                  SizedBox(
                    height: 100,
                    child: SingleChildScrollView(
                      child: Text(
                        _artProblem ?? 'Error desconocido',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFFF2B1A0),
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: _retryLoading,
                    child: const Text('Reintentar'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(
                      'Regresar',
                      style: TextStyle(color: Color(0xFFF7ECD5)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _onTick(Duration elapsed) {
    if (_loading || !_appVisible || _adBusy || _art == null || _artProblem != null) return;
    final previous = _lastTick;
    _lastTick = elapsed;
    if (previous == null || _game.status != MarbleStatus.playing) return;
    final delta = (elapsed - previous).inMicroseconds / 1000000.0;
    final earlierStatus = _game.status;
    _game.update(delta);
    _snapshotElapsed += delta;
    if (_snapshotElapsed >= 1 || earlierStatus != _game.status) {
      _snapshotElapsed = 0;
      _saveSnapshot();
    }
    _playEvents();
    _syncMusic();
    _paintFrame.value++;
    if (!_saved &&
        (_game.status == MarbleStatus.won ||
            _game.status == MarbleStatus.lost)) {
      _saved = true;
      if (_game.score > _bestScore) _bestScore = _game.score;
      if (_game.status == MarbleStatus.won) {
        unawaited(
          ProductAnalytics.instance.track(
            'game_complete',
            game: 'canicas',
            values: {'level': _game.level, 'result': 'win'},
          ),
        );
        RewardedAds.instance.recordOrganicCompletion();
        final showInterstitial = _adStreak.recordWin(
          rewardedUsed: _rewardedUsedThisLevel,
        );
        if (showInterstitial) {
          _adBusy = true;
          _syncMusic();
        }
        unawaited(
          _finishLevel(
            _game.level,
            _game.score,
            showInterstitial: showInterstitial,
          ),
        );
      } else {
        unawaited(
          ProductAnalytics.instance.track(
            'game_complete',
            game: 'canicas',
            values: {'level': _game.level, 'result': 'loss'},
          ),
        );
        _adStreak.recordLoss();
        unawaited(MarblesProgress.recordScore(_game.score));
      }
    }
    _hudElapsed += delta;
    if (mounted && (_hudElapsed >= 0.085 || earlierStatus != _game.status)) {
      _hudElapsed = 0;
      setState(() {});
    }
  }

  Future<void> _preloadInterstitial() =>
      widget.preloadInterstitial?.call() ??
      RewardedAds.instance.preloadLegionInterstitial();

  Future<void> _finishLevel(
    int level,
    int score, {
    required bool showInterstitial,
  }) async {
    try {
      final tournament = await MarblesTournament.recordWin(level, score);
      await MarblesProgress.finish(level, score);
      if (showInterstitial) {
        try {
          final shown =
              await (widget.showInterstitial?.call() ??
                  RewardedAds.instance.showLegionInterstitialIfReady());
          unawaited(
            ProductAnalytics.instance.track(
              shown ? 'interstitial_shown' : 'interstitial_unavailable',
              game: 'canicas',
            ),
          );
        } finally {
          if (mounted) {
            setState(() => _adBusy = false);
            _lastTick = null;
            _syncMusic();
          }
        }
      }
      if (!mounted ||
          _game.level != level ||
          _game.status != MarbleStatus.won) {
        return;
      }
      setState(() => _tournament = tournament);
    } catch (error) {
      if (showInterstitial && mounted && _adBusy) {
        setState(() => _adBusy = false);
        _syncMusic();
      }
      debugPrint('CANICAS V27: no se pudo guardar el torneo: $error');
      if (!mounted ||
          _game.level != level ||
          _game.status != MarbleStatus.won) {
        return;
      }
      setState(() => _tournamentFailed = true);
    }
  }

  void _playEvents() {
    for (final cue in _game.drainEvents()) {
      unawaited(_sound.play(cue));
    }
  }

  Offset _toWorld(Offset local, Size area) {
    final scale = math.min(area.width / 400, area.height / 640);
    final dx = (area.width - 400 * scale) / 2;
    final dy = (area.height - 640 * scale) / 2;
    return Offset((local.dx - dx) / scale, (local.dy - dy) / scale);
  }

  void _fire(Offset target) {
    if (_loading) return;
    var fired = false;
    setState(() => fired = _game.fire(target));
    if (fired) {
      unawaited(DailyPlay.record());
      _saveSnapshot();
    }
    _playEvents();
  }

  void _swap() {
    if (_loading) return;
    setState(_game.swapAmmo);
    _saveSnapshot();
    _playEvents();
  }

  void _pause() {
    if (_loading) return;
    setState(_game.togglePause);
    _saveSnapshot();
    _syncMusic();
  }

  void _syncMusic() {
    if (_loading || _art == null || _artProblem != null) return;
    final background =
        MarbleArt.biomeBackground[_game.track.themeKind %
            MarbleArt.biomeBackground.length];
    _music.setScene(
      background,
      playing: _appVisible && !_adBusy && _game.status == MarbleStatus.playing,
    );
  }

  Future<void> _useReward(MarblesRewardType kind) async {
    if (_loading ||
        _adBusy ||
        !_rewardGate.availableFor(kind) ||
        !_rewardedAds.configured) {
      return;
    }
    if (!_rewardedAds.ready) {
      _rewardedAds.preload();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Preparando el anuncio. Inténtalo de nuevo cuando cargue.',
          ),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }
    final game = _game;
    if (kind == MarblesRewardType.continueGame) {
      if (game.status != MarbleStatus.lost) return;
    } else if (game.status != MarbleStatus.playing) {
      return;
    }
    setState(() => _adBusy = true);
    _lastTick = null;
    _syncMusic();
    final earned = await _rewardedAds.watch();
    if (!mounted) return;
    if (earned) RewardedAds.instance.recordRewardEarned();
    if (earned && identical(_game, game) && _rewardGate.availableFor(kind)) {
      final applied = switch (kind) {
        MarblesRewardType.continueGame => game.continueAfterReward(),
        MarblesRewardType.bomb => game.armRewardBomb(),
        MarblesRewardType.freeze => game.freezeAllFor(7),
      };
      if (applied && _rewardGate.claim(kind)) {
        _rewardedUsedThisLevel = true;
        unawaited(
          ProductAnalytics.instance.track(
            'rewarded_completed',
            game: 'canicas',
            values: {'reward': kind.name},
          ),
        );
        if (kind == MarblesRewardType.continueGame) _saved = false;
        await _saveRewardClaim(game.level, _rewardGate.usedMask);
        _saveSnapshot();
      }
    }
    if (!mounted) return;
    setState(() => _adBusy = false);
    _lastTick = null;
    _syncMusic();
    _playEvents();
    if (!earned) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No se completó el anuncio. Puedes intentarlo después.',
          ),
          duration: Duration(seconds: 3),
        ),
      );
    }
  }

  Future<void> _saveRewardClaim(int level, int usedMask) {
    _pendingRewardSave = _pendingRewardSave.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt(_rewardMaskPref(level), usedMask);
      } catch (error) {
        debugPrint('CANICAS ADS: no se guardó el límite: $error');
      }
    });
    return _pendingRewardSave;
  }

  void _toggleMusic() {
    _music.toggleEnabled();
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final visible = state == AppLifecycleState.resumed;
    if (_appVisible == visible) return;
    if (!visible) _saveSnapshot();
    _appVisible = visible;
    _music.onAppLifecycleChanged(state);
    _lastTick = null;
    _syncMusic();
  }

  void _restart({bool next = false}) {
    setState(() {
      _game = CanicasEngine(level: _game.level + (next ? 1 : 0));
      _rewardGate.changeLevel(_game.level);
      _rewardedAds.preload();
      unawaited(_preloadInterstitial());
      _saved = false;
      _lastTick = null;
      _tournament = null;
      _tournamentFailed = false;
      _rewardedUsedThisLevel = false;
    });
    _saveSnapshot();
    _syncMusic();
  }

  Future<void> _chooseLevel() async {
    if (_loading) return;
    final wasPlaying = _game.status == MarbleStatus.playing;
    if (wasPlaying) _pause();
    final currentLevel = _game.level;
    final cup = (currentLevel - 1) ~/ MarblesTournament.roundsPerCup;
    final round = (currentLevel - 1) % MarblesTournament.roundsPerCup;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFFF5ECDD),
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.route_rounded,
                    size: 30,
                    color: _CanicasLook.ink,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          MarblesTournament.cupName(cup),
                          style: const TextStyle(
                            fontSize: 19,
                            color: _CanicasLook.ink,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          'Nivel $currentLevel · Ronda ${round + 1} de 8',
                          style: const TextStyle(
                            color: Color(0xFF64736C),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: List.generate(
                  MarblesTournament.roundsPerCup,
                  (index) => Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Container(
                        height: 10,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          color: index < round
                              ? const Color(0xFF65A78C)
                              : index == round
                              ? const Color(0xFFD48A50)
                              : const Color(0xFFE0D8C8),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Cada nivel genera una ruta diferente. Los niveles '
                'superados quedan atrás; tu aventura continúa desde aquí.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: _CanicasLook.ink,
                ),
              ),
              const SizedBox(height: 17),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: _CanicasLook.ink,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text('Seguir con mi nivel'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted && wasPlaying && _game.status == MarbleStatus.paused) {
      _pause();
    }
  }

  Future<void> _help() async {
    final wasPlaying = _game.status == MarbleStatus.playing;
    if (wasPlaying) _pause();
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _CanicasLook.cream,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Cómo jugar',
          style: TextStyle(
            color: _CanicasLook.ink,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: const Text(
          'Toca cualquier punto del tablero para lanzar una canica. '
          'También puedes arrastrar el dedo para apuntar y soltar para disparar.\n\n'
          'Junta 3 o más del mismo color para hacerlas estallar. '
          'Encadena explosiones para multiplicar tus puntos.\n\n'
          'CAMBIAR intercambia la canica cargada con la siguiente.\n\n'
          'Algunas canicas de cualquier color llevan un símbolo brillante. '
          'Al hacer desaparecer esas bolas activas su poder.\n'
          '✹ Bomba: explota y limpia las canicas cercanas.\n'
          '❄ Hielo: frena el gusano durante 7 segundos.\n'
          '↶ Retroceso: devuelve el gusano hacia la entrada.\n\n'
          'Cuando una explosión divide la serpiente, el segmento delantero '
          'SE DETIENE y el trasero lo alcanza. Si ambos extremos tienen el '
          'mismo color, el delantero RETROCEDE hasta juntarse y producir '
          'otra explosión.\n\n'
          'Los escenarios se generan con variantes distintas en cada nivel. '
          'Ocasionalmente aparecerá DIFÍCIL: DOS SERPIENTES al mismo tiempo. '
          'Hay que limpiar las dos para ganar. El progreso se guarda automáticamente.\n\n'
          'Anuncios opcionales: puedes conseguir una bomba o congelar los '
          'gusanos durante 7 segundos. Si pierdes, también puedes continuar '
          'con un anuncio. Puedes usar una bomba, una congelación y una '
          'continuación por nivel, una vez cada una. Cada poder requiere '
          'su propio video. Cancelar un anuncio no consume el premio.',
          style: TextStyle(color: _CanicasLook.ink, height: 1.45),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            style: FilledButton.styleFrom(
              backgroundColor: _CanicasLook.ink,
              foregroundColor: _CanicasLook.cream,
            ),
            child: const Text('¡A jugar!'),
          ),
        ],
      ),
    );
    if (mounted && wasPlaying && _game.status == MarbleStatus.paused) {
      _pause();
    }
  }

  @override
  void dispose() {
    _saveSnapshot();
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _paintFrame.dispose();
    _rewardedAds.removeListener(_onRewardedAvailability);
    _rewardedAds.dispose();
    unawaited(_music.dispose());
    unawaited(_sound.dispose());
    _art?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _art == null || _artProblem != null) {
      return _startupScreen();
    }
    final game = _game;
    final state = game.status;
    return Scaffold(
      backgroundColor: _CanicasLook.ink,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 7, 14, 5),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Volver a PausaBox',
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: _CanicasLook.cream,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Canicas',
                        style: TextStyle(
                          color: _CanicasLook.cream,
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          letterSpacing: .1,
                        ),
                      ),
                      Text(
                        game.track.title.toLowerCase(),
                        style: const TextStyle(
                          color: _CanicasLook.muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Material(
                    color: _CanicasLook.panel,
                    borderRadius: BorderRadius.circular(20),
                    child: InkWell(
                      onTap: _chooseLevel,
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Nivel ${game.level}',
                              style: const TextStyle(
                                color: _CanicasLook.cream,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 3),
                            const Icon(
                              Icons.route_rounded,
                              color: _CanicasLook.gold,
                              size: 19,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  IconButton(
                    onPressed: _pause,
                    tooltip: state == MarbleStatus.paused
                        ? 'Continuar'
                        : 'Pausar',
                    style: IconButton.styleFrom(
                      backgroundColor: _CanicasLook.panel,
                      foregroundColor: _CanicasLook.cream,
                    ),
                    icon: Icon(
                      state == MarbleStatus.paused
                          ? Icons.play_arrow_rounded
                          : Icons.pause_rounded,
                      size: 22,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(13, 6, 13, 4),
              child: Row(
                children: [
                  Expanded(
                    child: _TopAmmoCard(
                      label: 'En mano',
                      ammo: game.current,
                      art: _art,
                      prominent: true,
                      onTap: _swap,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: IconButton(
                      onPressed: _swap,
                      tooltip: 'Cambiar canicas',
                      style: IconButton.styleFrom(
                        backgroundColor: _CanicasLook.panel,
                        foregroundColor: _CanicasLook.gold,
                        minimumSize: const Size(42, 42),
                      ),
                      icon: const Icon(Icons.swap_horiz_rounded, size: 23),
                    ),
                  ),
                  Expanded(
                    child: _TopAmmoCard(
                      label: 'En reserva',
                      ammo: game.next,
                      art: _art,
                      prominent: false,
                      onTap: _swap,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(17, 6, 17, 9),
              child: Row(
                children: [
                  const Icon(
                    Icons.adjust_rounded,
                    color: _CanicasLook.gold,
                    size: 15,
                  ),
                  const SizedBox(width: 7),
                  const Text(
                    'Camino al portal',
                    style: TextStyle(color: _CanicasLook.muted, fontSize: 11),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: game.progress,
                        minHeight: 6,
                        backgroundColor: _CanicasLook.panel,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          game.progress > .78
                              ? const Color(0xFFE48A78)
                              : _CanicasLook.mint,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Text(
                    '${game.waiting} más',
                    style: const TextStyle(
                      color: _CanicasLook.muted,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final area = Size(
                    constraints.maxWidth,
                    constraints.maxHeight,
                  );
                  return Stack(
                    children: [
                      Positioned.fill(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapUp: (details) =>
                              _fire(_toWorld(details.localPosition, area)),
                          onPanStart: (details) => game.setAim(
                            _toWorld(details.localPosition, area),
                          ),
                          onPanUpdate: (details) => game.setAim(
                            _toWorld(details.localPosition, area),
                          ),
                          onPanEnd: (_) => _fire(game.aim),
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: _MarblesPainter(
                                game,
                                _art,
                                repaint: _paintFrame,
                              ),
                              child: const SizedBox.expand(),
                            ),
                          ),
                        ),
                      ),
                      if (game.reverseTime > 0 && state == MarbleStatus.playing)
                        Positioned(
                          top: 13,
                          left: 13,
                          child: _EffectTag(
                            icon: Icons.replay_rounded,
                            text: 'Retroceso ${game.reverseTime.ceil()} s',
                            color: _CanicasLook.gold,
                          ),
                        ),
                      if (game.frozenTime > 0 && state == MarbleStatus.playing)
                        Positioned(
                          top: game.reverseTime > 0 ? 53 : 13,
                          right: 13,
                          child: _EffectTag(
                            icon: Icons.ac_unit_rounded,
                            text: 'Congelado ${game.frozenTime.ceil()} s',
                            color: const Color(0xFF95EFFF),
                          ),
                        ),
                      if (game.slowTime > 0 &&
                          game.frozenTime <= 0 &&
                          state == MarbleStatus.playing)
                        Positioned(
                          top: game.reverseTime > 0 ? 53 : 13,
                          right: 13,
                          child: _EffectTag(
                            icon: Icons.ac_unit_rounded,
                            text: 'Hielo ${game.slowTime.ceil()} s',
                            color: const Color(0xFF95D6EA),
                          ),
                        ),
                      if (state == MarbleStatus.playing &&
                          game.combo > 1 &&
                          game.elapsed - game.lastClearTime < 3.4)
                        Positioned(
                          bottom: 22,
                          left: 0,
                          right: 0,
                          child: IgnorePointer(
                            child: Center(
                              child: _ComboToast(combo: game.combo),
                            ),
                          ),
                        ),
                      if (state != MarbleStatus.playing)
                        Positioned.fill(
                          child: _StageOverlay(
                            loading: _loading,
                            status: state,
                            score: game.score,
                            level: game.level,
                            tournament: _tournament,
                            tournamentFailed: _tournamentFailed,
                            offerContinue: _rewardGate.availableFor(
                              MarblesRewardType.continueGame,
                            ),
                            canWatchAd: _rewardedAds.configured && !_adBusy,
                            adReady: _rewardedAds.ready,
                            watchingAd: _adBusy,
                            onContinue: () =>
                                _useReward(MarblesRewardType.continueGame),
                            onPrimary: () {
                              if (_adBusy) return;
                              if (state == MarbleStatus.paused) {
                                _pause();
                              } else {
                                _restart(next: state == MarbleStatus.won);
                              }
                            },
                            onExit: () => Navigator.of(context).pop(),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(13, 9, 13, 8),
              decoration: const BoxDecoration(
                color: _CanicasLook.ink,
                border: Border(top: BorderSide(color: _CanicasLook.edge)),
              ),
              child: Row(
                children: [
                  Material(
                    color: _CanicasLook.cream,
                    borderRadius: BorderRadius.circular(25),
                    child: InkWell(
                      onTap: _swap,
                      borderRadius: BorderRadius.circular(25),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.swap_horiz_rounded,
                              size: 19,
                              color: _CanicasLook.ink,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Cambiar',
                              style: TextStyle(
                                fontSize: 12,
                                color: _CanicasLook.ink,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),
                  _AmmoPreview(
                    label: 'Ahora',
                    ammo: game.current,
                    size: 29,
                    art: _art,
                  ),
                  const SizedBox(width: 16),
                  _AmmoPreview(
                    label: 'Sigue',
                    ammo: game.next,
                    size: 25,
                    art: _art,
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: _toggleMusic,
                    tooltip: _music.enabled
                        ? 'Apagar música'
                        : 'Encender música',
                    constraints: const BoxConstraints(
                      minWidth: 34,
                      minHeight: 40,
                    ),
                    padding: const EdgeInsets.all(5),
                    icon: Icon(
                      _music.enabled
                          ? Icons.music_note_rounded
                          : Icons.music_off_rounded,
                      size: 20,
                      color: _music.enabled
                          ? _CanicasLook.gold
                          : _CanicasLook.muted,
                    ),
                  ),
                  IconButton(
                    onPressed: _help,
                    tooltip: 'Cómo jugar',
                    constraints: const BoxConstraints(
                      minWidth: 34,
                      minHeight: 40,
                    ),
                    padding: const EdgeInsets.all(5),
                    icon: const Icon(
                      Icons.help_outline_rounded,
                      color: _CanicasLook.muted,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: _RewardPowerButton(
                      icon: Icons.brightness_7_rounded,
                      title: 'Bomba',
                      subtitle:
                          !_rewardGate.availableFor(MarblesRewardType.bomb)
                          ? 'Ya utilizada'
                          : !_rewardedAds.configured
                          ? 'No disponible'
                          : _rewardedAds.ready
                          ? 'Ver anuncio'
                          : 'Preparar video',
                      color: const Color(0xFFF3B66E),
                      enabled:
                          state == MarbleStatus.playing &&
                          _rewardGate.availableFor(MarblesRewardType.bomb) &&
                          _rewardedAds.configured &&
                          !_adBusy,
                      onTap: () => _useReward(MarblesRewardType.bomb),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _RewardPowerButton(
                      icon: Icons.ac_unit_rounded,
                      title: 'Congelar',
                      subtitle:
                          !_rewardGate.availableFor(MarblesRewardType.freeze)
                          ? 'Ya utilizado'
                          : !_rewardedAds.configured
                          ? 'No disponible'
                          : _rewardedAds.ready
                          ? 'Ver anuncio'
                          : 'Preparar video',
                      color: const Color(0xFF91DDF0),
                      enabled:
                          state == MarbleStatus.playing &&
                          _rewardGate.availableFor(MarblesRewardType.freeze) &&
                          _rewardedAds.configured &&
                          !_adBusy,
                      onTap: () => _useReward(MarblesRewardType.freeze),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RewardPowerButton extends StatelessWidget {
  const _RewardPowerButton({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: enabled ? 1 : .53,
    child: Material(
      color: _CanicasLook.panel,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(13),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          child: Row(
            children: [
              Icon(icon, color: color, size: 25),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _CanicasLook.cream,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Row(
                      children: [
                        if (enabled) ...[
                          const Icon(
                            Icons.ondemand_video_rounded,
                            color: _CanicasLook.muted,
                            size: 12,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Flexible(
                          child: Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _CanicasLook.muted,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _CanicasLook {
  static const ink = Color(0xFF11262D);
  static const panel = Color(0xFF1D3840);
  static const cream = Color(0xFFF7ECD5);
  static const muted = Color(0xFFAFC8C2);
  static const gold = Color(0xFFECC681);
  static const mint = Color(0xFF7CCAB1);
  static const edge = Color(0xFF305157);
}

class _TopAmmoCard extends StatelessWidget {
  const _TopAmmoCard({
    required this.label,
    required this.ammo,
    required this.art,
    required this.prominent,
    required this.onTap,
  });
  final String label;
  final MarbleAmmo ammo;
  final MarbleArt? art;
  final bool prominent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sprite = art?.ammoFor(ammo);
    final color = ammo.kind == MarbleShotKind.prism
        ? const Color(0xFFF2E8FF)
        : marblePalette[ammo.color];
    return Material(
      color: _CanicasLook.panel,
      borderRadius: BorderRadius.circular(25),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(25),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          child: Row(
            children: [
              SizedBox(
                width: prominent ? 38 : 31,
                height: prominent ? 38 : 31,
                child: sprite != null
                    ? RawImage(image: sprite, fit: BoxFit.contain)
                    : DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: color,
                          border: Border.all(color: Colors.white54),
                        ),
                      ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: prominent ? _CanicasLook.cream : _CanicasLook.muted,
                    fontWeight: prominent ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ComboToast extends StatelessWidget {
  const _ComboToast({required this.combo});
  final int combo;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 9),
    decoration: BoxDecoration(
      color: const Color(0xEC263E3B),
      border: Border.all(color: _CanicasLook.gold),
      borderRadius: BorderRadius.circular(24),
      boxShadow: const [BoxShadow(color: Color(0x99061013), blurRadius: 13)],
    ),
    child: Text(
      '¡Combo x$combo!',
      style: const TextStyle(
        color: _CanicasLook.cream,
        fontSize: 17,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _AmmoPreview extends StatelessWidget {
  const _AmmoPreview({
    required this.label,
    required this.ammo,
    required this.size,
    this.art,
  });
  final String label;
  final MarbleAmmo ammo;
  final double size;
  final MarbleArt? art;

  @override
  Widget build(BuildContext context) {
    final color = ammo.kind == MarbleShotKind.prism
        ? const Color(0xFFF2E8FF)
        : marblePalette[ammo.color];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: _CanicasLook.muted,
            fontSize: 10,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 5),
        if (art?.ammoFor(ammo) != null)
          SizedBox(
            width: size,
            height: size,
            child: RawImage(image: art!.ammoFor(ammo), fit: BoxFit.contain),
          )
        else
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                center: const Alignment(-0.45, -0.55),
                radius: 0.92,
                colors: [
                  Colors.white.withValues(alpha: 0.95),
                  color,
                  Color.lerp(color, Colors.black, 0.50)!,
                ],
                stops: const [0, 0.44, 1],
              ),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.45),
                  blurRadius: 13,
                  spreadRadius: 1,
                ),
              ],
              border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
            ),
            child: Text(
              switch (ammo.kind) {
                MarbleShotKind.bomb => '✹',
                MarbleShotKind.frost => '❄',
                MarbleShotKind.prism => '✦',
                MarbleShotKind.normal => '',
              },
              style: const TextStyle(
                color: Color(0xFF27334C),
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
      ],
    );
  }
}

class _EffectTag extends StatelessWidget {
  const _EffectTag({
    required this.icon,
    required this.text,
    required this.color,
  });
  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
    decoration: BoxDecoration(
      color: const Color(0xDD1A3450),
      border: Border.all(color: color),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 17),
        const SizedBox(width: 5),
        Text(
          text,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    ),
  );
}

class _StageOverlay extends StatelessWidget {
  const _StageOverlay({
    required this.loading,
    required this.status,
    required this.score,
    required this.level,
    required this.onPrimary,
    required this.onExit,
    required this.tournament,
    required this.tournamentFailed,
    required this.offerContinue,
    required this.canWatchAd,
    required this.adReady,
    required this.watchingAd,
    required this.onContinue,
  });
  final bool loading;
  final MarbleStatus status;
  final int score;
  final int level;
  final MarbleTournamentResult? tournament;
  final bool tournamentFailed;
  final bool offerContinue;
  final bool canWatchAd;
  final bool adReady;
  final bool watchingAd;
  final VoidCallback onContinue;
  final VoidCallback onPrimary;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final won = status == MarbleStatus.won;
    final paused = status == MarbleStatus.paused;
    return Container(
      color: const Color(0xD80B1E24),
      alignment: Alignment.center,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 17),
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 350),
            padding: const EdgeInsets.fromLTRB(18, 21, 18, 15),
            decoration: BoxDecoration(
              color: _CanicasLook.cream,
              borderRadius: BorderRadius.circular(19),
              border: Border.all(color: const Color(0xFFDFC7A0), width: 2),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x99000710),
                  blurRadius: 24,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (loading)
                  const CircularProgressIndicator(color: _CanicasLook.ink)
                else
                  Icon(
                    won
                        ? Icons.emoji_events_rounded
                        : paused
                        ? Icons.pause_circle_outline_rounded
                        : Icons.refresh_rounded,
                    color: won ? const Color(0xFFB38A39) : _CanicasLook.ink,
                    size: 47,
                  ),
                const SizedBox(height: 8),
                Text(
                  loading
                      ? 'Cargando...'
                      : won
                      ? '¡Lo conseguiste!'
                      : paused
                      ? 'Un pequeño descanso'
                      : '¡Casi lo logras!',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _CanicasLook.ink,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  loading
                      ? 'Preparamos el tablero'
                      : won
                      ? 'Nivel $level completado · $score puntos'
                      : paused
                      ? 'Tu partida te espera aquí.'
                      : 'El portal se llenó. ¿Otra oportunidad?',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF526C67),
                    fontSize: 12,
                  ),
                ),
                if (won) ...[
                  const SizedBox(height: 14),
                  if (tournament != null)
                    _TournamentStandings(result: tournament!)
                  else if (!tournamentFailed)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Column(
                        children: [
                          CircularProgressIndicator(color: _CanicasLook.ink),
                          SizedBox(height: 10),
                          Text(
                            'Actualizando la copa...',
                            style: TextStyle(
                              color: _CanicasLook.ink,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'No se pudo guardar la clasificación. '
                        'Puedes continuar jugando.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xFF905A47)),
                      ),
                    ),
                ] else if (!loading && !paused) ...[
                  const SizedBox(height: 13),
                  Text(
                    '$score puntos',
                    style: const TextStyle(
                      color: _CanicasLook.ink,
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                if (!loading) ...[
                  if (!won && !paused && offerContinue) ...[
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: canWatchAd ? onContinue : null,
                        icon: watchingAd
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.ondemand_video_rounded,
                                size: 21,
                              ),
                        label: Text(
                          watchingAd
                              ? 'Abriendo anuncio...'
                              : !canWatchAd
                              ? 'Anuncio no disponible'
                              : adReady
                              ? 'Ver anuncio y continuar'
                              : 'Preparar anuncio',
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _CanicasLook.ink,
                          side: const BorderSide(color: _CanicasLook.ink),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      '1 continuación disponible en cada nivel',
                      style: TextStyle(color: Color(0xFF526C67), fontSize: 11),
                    ),
                  ],
                  const SizedBox(height: 17),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: onPrimary,
                      style: FilledButton.styleFrom(
                        backgroundColor: _CanicasLook.ink,
                        foregroundColor: _CanicasLook.cream,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      child: Text(
                        won
                            ? 'Siguiente nivel'
                            : paused
                            ? 'Seguir jugando'
                            : 'Volver a intentar',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: onExit,
                    child: const Text(
                      'Salir a PausaBox',
                      style: TextStyle(
                        color: _CanicasLook.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TournamentStandings extends StatelessWidget {
  const _TournamentStandings({required this.result});
  final MarbleTournamentResult result;

  @override
  Widget build(BuildContext context) {
    final change = result.positionsGained;
    final headline = result.promoted
        ? '¡Nueva copa: ${result.nextCup}!'
        : change > 0
        ? 'Subiste $change ${change == 1 ? 'puesto' : 'puestos'}'
        : result.rank == 1
        ? '¡Vas al frente de la copa!'
        : 'Vas en el puesto ${result.rank} de 6';
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: const Color(0xB30A1B2E),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFF536C87)),
      ),
      child: Column(
        children: [
          const Text(
            'Torneo de los templos',
            style: TextStyle(
              color: Color(0xFFFFD17B),
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.0,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            '${result.cup}  ·  Ronda ${result.round} de 8',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFFCCE3F6),
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 9),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              minHeight: 5,
              value: result.completedRounds / MarblesTournament.roundsPerCup,
              backgroundColor: const Color(0xFF284157),
              valueColor: const AlwaysStoppedAnimation(Color(0xFFFFCE7A)),
            ),
          ),
          const SizedBox(height: 9),
          Text(
            headline,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF8AF1C7),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            result.earnedPoints > 0
                ? '+${result.earnedPoints} puntos de copa'
                : 'Conservaste tu mejor marca',
            style: const TextStyle(
              color: Color(0xFFE5E7B2),
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 9),
          for (final entry in result.standings)
            Container(
              margin: const EdgeInsets.only(bottom: 4),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: entry.isPlayer
                    ? const Color(0xFF2C655D)
                    : const Color(0xFF1A2C41),
                borderRadius: BorderRadius.circular(9),
                border: entry.isPlayer
                    ? Border.all(color: const Color(0xFF83E5C3))
                    : null,
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 27,
                    child: Text(
                      '#${entry.position}',
                      style: TextStyle(
                        color: entry.position == 1
                            ? const Color(0xFFFFD17B)
                            : Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      entry.name,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: entry.isPlayer
                            ? Colors.white
                            : const Color(0xFFCDDEEF),
                        fontSize: 11,
                        fontWeight: entry.isPlayer
                            ? FontWeight.w900
                            : FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    '${entry.points}',
                    style: TextStyle(
                      color: entry.isPlayer
                          ? const Color(0xFFFFE19A)
                          : const Color(0xFFB6CBE0),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 5),
          const Text(
            'Rivales ficticios · Juegas sin conexión',
            style: TextStyle(
              color: Color(0xFF819DB9),
              fontSize: 8,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _MarblesPainter extends CustomPainter {
  _MarblesPainter(this.game, this.art, {required Listenable repaint})
    : super(repaint: repaint);
  final CanicasEngine game;
  final MarbleArt? art;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / 400, size.height / 640);
    final margin = Offset(
      (size.width - 400 * scale) / 2,
      (size.height - 640 * scale) / 2,
    );
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF07101D),
    );
    canvas.save();
    canvas.translate(margin.dx, margin.dy);
    canvas.scale(scale);
    canvas.clipRect(const Rect.fromLTWH(0, 0, 400, 640));
    final scene = art?.backgroundFor(game.track);
    if (scene != null) {
      if (((game.level - 1) ~/ 8).isOdd) {
        canvas.save();
        canvas.translate(400, 0);
        canvas.scale(-1, 1);
        _drawImage(canvas, scene, const Rect.fromLTWH(0, 0, 400, 640));
        canvas.restore();
      } else {
        _drawImage(canvas, scene, const Rect.fromLTWH(0, 0, 400, 640));
      }
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 400, 640),
        Paint()..color = const Color(0x1605111B),
      );
    } else {
      _background(canvas);
    }
    if (game.shake > 0) {
      canvas.save();
      canvas.translate(
        math.sin(game.elapsed * 93) * game.shake * 1.8,
        math.cos(game.elapsed * 109) * game.shake * 1.8,
      );
    }
    for (final lane in game.lanes) {
      _track(canvas, lane);
    }
    _aim(canvas);
    for (final lane in game.lanes) {
      for (final ball in lane.balls) {
        final display = ball.displayDistance;
        if (display >= 0 && display < lane.track.length) {
          _ball(canvas, lane.track.position(display), ball, marbleVisualRadius);
        }
      }
    }
    for (final shot in game.projectiles) {
      _ammoMarble(canvas, shot.position, shot.ammo, marbleVisualRadius);
    }
    _launcher(canvas);
    _particles(canvas);
    if (game.shake > 0) canvas.restore();
    _badge(canvas);
    canvas.restore();
  }

  void _drawImage(Canvas canvas, ui.Image image, Rect destination) {
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      destination,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  void _rollingSprite(
    Canvas canvas,
    ui.Image sheet,
    Offset center,
    double radius,
    double angle,
  ) {
    final frame = MarbleArt.rollingFrame(angle);
    canvas.drawImageRect(
      sheet,
      Rect.fromLTWH(
        (frame * MarbleArt.rollFrameSize).toDouble(),
        0,
        MarbleArt.rollFrameSize.toDouble(),
        MarbleArt.rollFrameSize.toDouble(),
      ),
      Rect.fromCircle(center: center, radius: radius + 0.6),
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  void _ball(Canvas canvas, Offset center, MarbleBall ball, double radius) {
    final rolling = art?.rollingFor(ball.color);
    final sprite = art?.ballFor(ball.color);
    final hasPower = ball.power != MarblePower.none;
    if (hasPower) {
      final pulse = (1 + math.sin(game.elapsed * 7.5 + ball.rollPhase)) / 2;
      final aura = switch (ball.power) {
        MarblePower.bomb => const Color(0xFFFFAE6F),
        MarblePower.frost => const Color(0xFF72E6FF),
        MarblePower.reverse => const Color(0xFFFFDD80),
        MarblePower.none => Colors.transparent,
      };
      canvas.drawCircle(
        center,
        radius + 3 + pulse * 1.5,
        Paint()..color = aura.withValues(alpha: 0.17 + pulse * 0.13),
      );
    }
    if (rolling == null && sprite == null) {
      _marble(canvas, center, marblePalette[ball.color], radius);
    } else {
      canvas.drawCircle(
        center + const Offset(1.2, 3.0),
        radius + 1.3,
        Paint()..color = const Color(0x90000000),
      );
      if (rolling != null) {
        _rollingSprite(
          canvas,
          rolling,
          center,
          radius,
          ball.displayDistance / radius + ball.rollPhase,
        );
      } else {
        _drawImage(
          canvas,
          sprite!,
          Rect.fromCircle(center: center, radius: radius + 0.6),
        );
      }
    }
    if (hasPower) _powerSeal(canvas, center, radius, ball.power);
  }

  void _powerSeal(Canvas canvas, Offset p, double radius, MarblePower power) {
    final color = switch (power) {
      MarblePower.bomb => const Color(0xFFFFB96E),
      MarblePower.frost => const Color(0xFF98F5FF),
      MarblePower.reverse => const Color(0xFFFFE28C),
      MarblePower.none => Colors.transparent,
    };
    final r = radius * 0.61;
    canvas.drawCircle(p, r + 2, Paint()..color = color.withValues(alpha: 0.80));
    canvas.drawCircle(p, r, Paint()..color = const Color(0xDF091625));
    final line = Paint()
      ..color = color
      ..strokeWidth = 1.65
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    if (power == MarblePower.bomb) {
      canvas.drawCircle(p, r * 0.36, line);
      for (var i = 0; i < 8; i++) {
        final a = i * math.pi / 4 + game.elapsed * 0.6;
        canvas.drawLine(
          p + Offset(math.cos(a), math.sin(a)) * r * 0.52,
          p + Offset(math.cos(a), math.sin(a)) * r * 0.80,
          line,
        );
      }
    } else if (power == MarblePower.frost) {
      for (var i = 0; i < 3; i++) {
        final a = i * math.pi / 3;
        final dir = Offset(math.cos(a), math.sin(a));
        canvas.drawLine(p - dir * r * 0.74, p + dir * r * 0.74, line);
      }
      canvas.drawCircle(p, r * 0.18, Paint()..color = color);
    } else if (power == MarblePower.reverse) {
      canvas.drawArc(
        Rect.fromCircle(center: p, radius: r * 0.63),
        -2.0,
        4.55,
        false,
        line,
      );
      final tip = p + Offset(-r * 0.52, -r * 0.36);
      canvas.drawLine(tip, tip + Offset(-r * 0.22, -r * 0.16), line);
      canvas.drawLine(tip, tip + Offset(r * 0.08, -r * 0.27), line);
    }
  }

  void _background(Canvas canvas) {
    const world = Rect.fromLTWH(0, 0, 400, 640);
    final base = game.track.background;
    canvas.drawRect(
      world,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          const Offset(380, 640),
          [
            Color.lerp(base, Colors.black, 0.18)!,
            base,
            Color.lerp(base, const Color(0xFF030910), 0.78)!,
          ],
          [0.0, 0.43, 1.0],
        ),
    );
    canvas.drawCircle(
      const Offset(175, 240),
      265,
      Paint()
        ..shader = ui.Gradient.radial(const Offset(175, 240), 265, [
          game.track.accent.withValues(alpha: 0.15),
          game.track.accent.withValues(alpha: 0),
        ]),
    );
    canvas.drawCircle(
      const Offset(350, 495),
      200,
      Paint()
        ..shader = ui.Gradient.radial(const Offset(350, 495), 200, [
          game.track.highlight.withValues(alpha: 0.09),
          game.track.highlight.withValues(alpha: 0),
        ]),
    );

    for (var row = 0; row < 17; row++) {
      for (var col = 0; col < 10; col++) {
        final phase = (col * 29 + row * 17) % 9;
        final x = col * 43.0 - (row.isOdd ? 18.0 : 5.0);
        final y = row * 41.0 - 10;
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, 40, 37),
          const Radius.circular(3),
        );
        canvas.drawRRect(
          rect,
          Paint()
            ..color = phase == 0
                ? game.track.accent.withValues(alpha: 0.065)
                : const Color(0x0C06111B),
        );
        canvas.drawLine(
          Offset(x + 4, y + 3),
          Offset(x + 34, y + 3),
          Paint()
            ..color = const Color(0x0DFFFFFF)
            ..strokeWidth = 1,
        );
      }
    }

    for (var i = 0; i < 43; i++) {
      final x = ((i * 137.51 + 13) % 400).toDouble();
      final y = ((i * 91.27 + 33) % 640).toDouble();
      final shine = (1 + math.sin(game.elapsed * 1.5 + i * 2.1)) / 2;
      canvas.drawCircle(
        Offset(x, y),
        i % 8 == 0 ? 1.6 : 0.75,
        Paint()
          ..color = Color.lerp(
            game.track.highlight.withValues(alpha: 0.1),
            game.track.highlight.withValues(alpha: 0.68),
            shine,
          )!,
      );
    }
    _environment(canvas);
    _relic(canvas, const Offset(35, 486), 28, 0);
    _relic(canvas, const Offset(363, 480), 29, 1);
    _relic(canvas, const Offset(52, 564), 15, 2);
    _relic(canvas, const Offset(349, 566), 15, 3);

    final rim = Paint()
      ..color = game.track.highlight.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(7, 7, 386, 626),
        const Radius.circular(12),
      ),
      rim,
    );
    for (final corner in <Offset>[
      const Offset(10, 10),
      const Offset(390, 10),
      const Offset(10, 630),
      const Offset(390, 630),
    ]) {
      canvas.drawCircle(
        corner,
        5,
        Paint()..color = game.track.accent.withValues(alpha: 0.68),
      );
    }
  }

  void _environment(Canvas canvas) {
    final random = math.Random(game.track.scenicSeed);
    final kind = game.track.themeKind % 8;
    final accent = game.track.accent;
    final glow = game.track.highlight;
    for (var i = 0; i < 28; i++) {
      final x = 22.0 + random.nextDouble() * 356;
      final y = 54.0 + random.nextDouble() * 431;
      final at = Offset(x, y);
      final radius = 9.0 + random.nextDouble() * 14;
      final phase = game.elapsed * (0.7 + (i % 4) * 0.16) + i;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate((i * 0.54) + random.nextDouble());
      switch (kind) {
        case 0:
          for (var petal = 0; petal < 4; petal++) {
            canvas.rotate(math.pi / 2);
            final leaf = Path()
              ..moveTo(0, 0)
              ..quadraticBezierTo(radius * .55, -radius * .8, 0, -radius * 1.5)
              ..quadraticBezierTo(-radius * .55, -radius * .8, 0, 0);
            canvas.drawPath(
              leaf,
              Paint()..color = accent.withValues(alpha: .15),
            );
          }
          break;
        case 1:
          for (var ring = 1; ring <= 3; ring++) {
            canvas.drawOval(
              Rect.fromCenter(
                center: Offset.zero,
                width: radius * ring * .9,
                height: radius * ring * .35,
              ),
              Paint()
                ..color = glow.withValues(alpha: .16 / ring)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.3,
            );
          }
          break;
        case 2:
          final crack = Path()
            ..moveTo(-radius, radius)
            ..lineTo(-radius * .3, radius * .1)
            ..lineTo(radius * .1, radius * .3)
            ..lineTo(radius * .7, -radius);
          canvas.drawPath(
            crack,
            Paint()
              ..color = accent.withValues(alpha: .25)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.4,
          );
          canvas.drawCircle(
            Offset.zero,
            2 + math.sin(phase),
            Paint()..color = glow.withValues(alpha: .25),
          );
          break;
        case 3:
          final crystal = Path()
            ..moveTo(0, -radius * 1.5)
            ..lineTo(radius * .75, 0)
            ..lineTo(0, radius * .5)
            ..lineTo(-radius * .8, 0)
            ..close();
          canvas.drawPath(
            crystal,
            Paint()..color = accent.withValues(alpha: .19),
          );
          canvas.drawLine(
            Offset(0, -radius * 1.5),
            Offset(0, radius * .5),
            Paint()
              ..color = glow.withValues(alpha: .26)
              ..strokeWidth = 1.3,
          );
          break;
        case 4:
          canvas.drawArc(
            Rect.fromCircle(center: Offset.zero, radius: radius),
            .1,
            math.pi * 1.6,
            false,
            Paint()
              ..color = accent.withValues(alpha: .21)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3,
          );
          for (var tick = 0; tick < 5; tick++) {
            final a = tick * math.pi * .42;
            canvas.drawCircle(
              Offset(math.cos(a) * radius, math.sin(a) * radius),
              2,
              Paint()..color = glow.withValues(alpha: .26),
            );
          }
          break;
        case 5:
          for (var line = 0; line < 3; line++) {
            canvas.rotate(math.pi / 3);
            canvas.drawLine(
              Offset(-radius, 0),
              Offset(radius, 0),
              Paint()
                ..color = glow.withValues(alpha: .28)
                ..strokeWidth = 1.5,
            );
          }
          break;
        case 6:
          for (var stem = 0; stem < 3; stem++) {
            canvas.rotate(math.pi * 2 / 3);
            final coral = Path()
              ..moveTo(0, radius)
              ..quadraticBezierTo(radius * .9, 0, radius * .2, -radius);
            canvas.drawPath(
              coral,
              Paint()
                ..color = accent.withValues(alpha: .24)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 3.2,
            );
          }
          break;
        case 7:
          canvas.drawCircle(
            Offset.zero,
            radius * .6,
            Paint()..color = accent.withValues(alpha: .13),
          );
          for (var tooth = 0; tooth < 8; tooth++) {
            final a = tooth * math.pi / 4;
            final from = Offset(math.cos(a), math.sin(a)) * radius * .65;
            final to = Offset(math.cos(a), math.sin(a)) * radius;
            canvas.drawLine(
              from,
              to,
              Paint()
                ..color = glow.withValues(alpha: .21)
                ..strokeWidth = 3.8,
            );
          }
          break;
      }
      canvas.restore();
      if (i % 4 == 0) {
        canvas.drawCircle(
          at,
          1.3 + (math.sin(phase) + 1) * 1.1,
          Paint()..color = glow.withValues(alpha: .32),
        );
      }
    }
    final line = Paint()
      ..color = glow.withValues(alpha: .19)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (var i = 0; i < 4; i++) {
      final x = i.isEven ? 11.0 : 389.0;
      final y = 155.0 + i * 95;
      canvas.drawCircle(Offset(x, y), 10, line);
      canvas.drawCircle(
        Offset(x, y),
        4,
        Paint()..color = accent.withValues(alpha: .32),
      );
    }
  }

  void _relic(Canvas canvas, Offset p, double radius, int variation) {
    canvas.drawCircle(
      p + const Offset(1.4, 4),
      radius + 6,
      Paint()..color = const Color(0x44000000),
    );
    canvas.drawCircle(
      p,
      radius + 1.8,
      Paint()..color = game.track.accent.withValues(alpha: 0.13),
    );
    final ring = Paint()
      ..color = game.track.highlight.withValues(alpha: 0.48)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7;
    canvas.drawCircle(p, radius, ring);
    canvas.drawCircle(p, radius * 0.70, ring);
    canvas.drawCircle(
      p,
      radius * 0.27,
      Paint()..color = game.track.accent.withValues(alpha: 0.65),
    );
    for (var i = 0; i < 8; i++) {
      final a = math.pi * 2 * i / 8 + variation * 0.31;
      final outside = p + Offset(math.cos(a), math.sin(a)) * radius;
      final inside = p + Offset(math.cos(a), math.sin(a)) * radius * 0.77;
      canvas.drawLine(outside, inside, ring);
    }
    canvas.drawCircle(p, radius * 0.14, Paint()..color = game.track.highlight);
  }

  void _track(Canvas canvas, MarbleLane lane) {
    final path = lane.track.path;
    final edge = lane.track.accent;
    canvas.drawPath(
      path,
      Paint()
        ..color = edge.withValues(alpha: 0.13)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 32
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xE8030711)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 28
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = Color.lerp(edge, const Color(0xFF66513C), 0.66)!
        ..style = PaintingStyle.stroke
        ..strokeWidth = 25
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF081521)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 22
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = Color.lerp(edge, const Color(0xFF122A36), 0.82)!
        ..style = PaintingStyle.stroke
        ..strokeWidth = 19
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF0B1C27)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 16
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = lane.track.highlight.withValues(alpha: 0.19)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );

    for (
      var distance = 24.0;
      distance < lane.track.length - 20;
      distance += 55.0
    ) {
      final p = lane.track.position(distance);
      final direction = lane.track.direction(distance);
      final magnitude = direction.distance;
      if (magnitude < 0.001) continue;
      final tangent = direction / magnitude;
      final normal = Offset(-tangent.dy, tangent.dx);
      final v = math.sin(game.elapsed * 1.9 + distance / 90);
      final shade = lane.track.highlight.withValues(alpha: 0.30 + v * 0.11);
      final arrow = Path()
        ..moveTo(
          (p - tangent * 5 + normal * 4).dx,
          (p - tangent * 5 + normal * 4).dy,
        )
        ..lineTo((p + tangent * 2).dx, (p + tangent * 2).dy)
        ..lineTo(
          (p - tangent * 5 - normal * 4).dx,
          (p - tangent * 5 - normal * 4).dy,
        );
      canvas.drawPath(
        arrow,
        Paint()
          ..color = shade
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.35
          ..strokeCap = StrokeCap.round,
      );
    }

    for (var i = 1; i < lane.balls.length; i++) {
      final ahead = lane.balls[i];
      final behind = lane.balls[i - 1];
      if (ahead.connectedToPrevious ||
          !ahead.retractAcrossGap ||
          ahead.color != behind.color) {
        continue;
      }
      final gap = ahead.distance - behind.distance;
      if (gap < marbleSpacing || gap > 230) continue;
      for (var d = behind.distance + 18; d < ahead.distance - 6; d += 14) {
        final p = lane.track.position(d);
        final pulse = (1 + math.sin(game.elapsed * 15 + d * 0.08)) / 2;
        canvas.drawCircle(
          p,
          2.4 + pulse * 1.2,
          Paint()
            ..color = marblePalette[ahead.color].withValues(
              alpha: 0.27 + pulse * 0.52,
            ),
        );
      }
    }

    final goal = lane.track.position(lane.track.length - 1);
    final danger =
        lane.balls.isNotEmpty &&
        lane.balls.last.distance / lane.track.length > 0.78;
    final pulse = (1 + math.sin(game.elapsed * (danger ? 8 : 3.1))) / 2;
    final portal = danger ? const Color(0xFFFF6376) : game.track.accent;
    canvas.drawCircle(
      goal,
      30 + pulse * 4,
      Paint()
        ..shader = ui.Gradient.radial(goal, 34, [
          portal.withValues(alpha: 0.46),
          portal.withValues(alpha: 0.0),
        ]),
    );
    canvas.drawCircle(
      goal,
      17,
      Paint()..color = Color.lerp(portal, const Color(0xFF8B7754), 0.55)!,
    );
    canvas.drawCircle(goal, 14, Paint()..color = const Color(0xFF0C1A27));
    canvas.drawCircle(
      goal,
      10 + pulse * 1.4,
      Paint()..color = portal.withValues(alpha: 0.70),
    );
    canvas.drawCircle(goal, 6, Paint()..color = const Color(0xFF070E1C));
    for (var i = 0; i < 10; i++) {
      final angle = 2 * math.pi * i / 10 + game.elapsed * 0.3;
      final point = goal + Offset(math.cos(angle), math.sin(angle)) * 15;
      canvas.drawCircle(point, 1.4, Paint()..color = lane.track.highlight);
    }
    final entrance = lane.track.position(4);
    canvas.drawCircle(
      entrance,
      11,
      Paint()..color = game.track.accent.withValues(alpha: 0.54),
    );
    canvas.drawCircle(entrance, 7, Paint()..color = const Color(0xFF09222B));
    canvas.drawCircle(
      entrance,
      4,
      Paint()..color = lane.track.highlight.withValues(alpha: 0.75),
    );
  }

  void _aim(Canvas canvas) {
    if (game.status != MarbleStatus.playing) return;
    final center = game.track.launcher;
    final delta = game.aim - center;
    if (delta.distance < 1) return;
    final direction = delta / delta.distance;
    final hitDistance = game.aimHitDistance;
    for (var i = 0; i < 23; i++) {
      final length = 35.0 + 17 * i;
      if (hitDistance != null && length > hitDistance) break;
      final p = center + direction * length;
      final opacity = (0.52 - i * 0.024).clamp(0.07, 0.52).toDouble();
      canvas.drawCircle(
        p,
        2.8 - i * 0.11,
        Paint()..color = game.track.highlight.withValues(alpha: opacity),
      );
    }
  }

  void _launcher(Canvas canvas) {
    final center = game.track.launcher;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(.72);
    canvas.translate(-center.dx, -center.dy);
    final launcherSprite = art?.launcherFor(game.track);
    if (launcherSprite != null) {
      final aim = game.aim - center;
      final angle = aim.distance < 1
          ? 0.0
          : math.atan2(aim.dy, aim.dx) + math.pi / 2;
      canvas.drawCircle(
        center + const Offset(0, 5),
        41,
        Paint()..color = const Color(0x80000000),
      );
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);
      _drawImage(canvas, launcherSprite, const Rect.fromLTWH(-44, -44, 88, 88));
      canvas.restore();
      _ammoMarble(canvas, center, game.current, 11.6);
      canvas.restore();
      return;
    }
    final accent = game.track.accent;
    canvas.drawCircle(
      center + const Offset(0, 7),
      43,
      Paint()..color = const Color(0x9201040B),
    );
    canvas.drawCircle(
      center,
      38,
      Paint()..color = accent.withValues(alpha: 0.18),
    );
    canvas.drawCircle(
      center,
      34,
      Paint()..color = Color.lerp(accent, const Color(0xFF92764B), 0.58)!,
    );
    canvas.drawCircle(center, 30, Paint()..color = const Color(0xFF162A3E));
    canvas.drawCircle(center, 25, Paint()..color = const Color(0xFF0A1B2C));
    for (var i = 0; i < 12; i++) {
      final angle = 2 * math.pi * i / 12;
      final p = center + Offset(math.cos(angle), math.sin(angle)) * 30;
      canvas.drawCircle(p, 2, Paint()..color = game.track.highlight);
    }
    final aim = game.aim - center;
    final angle = aim.distance < 1
        ? 0.0
        : math.atan2(aim.dy, aim.dx) + math.pi / 2;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    final barrel = Path()
      ..moveTo(-15, -4)
      ..lineTo(-12, -45)
      ..quadraticBezierTo(0, -54, 12, -45)
      ..lineTo(15, -4)
      ..close();
    canvas.drawPath(barrel, Paint()..color = accent);
    canvas.drawPath(
      barrel,
      Paint()
        ..color = const Color(0xFF283B53)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    canvas.drawLine(
      const Offset(0, -17),
      const Offset(0, -43),
      Paint()
        ..color = const Color(0xAAFFFFFF)
        ..strokeWidth = 2,
    );
    canvas.drawCircle(
      const Offset(0, -43),
      10,
      Paint()..color = const Color(0xFF14283F),
    );
    canvas.restore();
    canvas.drawCircle(center, 15, Paint()..color = game.track.highlight);
    canvas.drawCircle(center, 12, Paint()..color = const Color(0xFF15283B));
    _ammoMarble(canvas, center, game.current, 11.6);
    canvas.restore();
  }

  void _ammoMarble(Canvas canvas, Offset p, MarbleAmmo ammo, double radius) {
    final sprite = art?.ammoFor(ammo);
    final rolling = ammo.kind == MarbleShotKind.normal
        ? art?.rollingFor(ammo.color)
        : null;
    if (sprite != null || rolling != null) {
      canvas.drawCircle(
        p + const Offset(1, 2.5),
        radius + 1.2,
        Paint()..color = const Color(0x99000000),
      );
      if (rolling != null) {
        _rollingSprite(
          canvas,
          rolling,
          p,
          radius,
          game.elapsed * 5.4 + (p.dx + p.dy) * 0.015,
        );
      } else {
        _drawImage(
          canvas,
          sprite!,
          Rect.fromCircle(center: p, radius: radius + 0.6),
        );
      }
      return;
    }
    final color = ammo.kind == MarbleShotKind.prism
        ? const Color(0xFFF6DDFF)
        : marblePalette[ammo.color];
    _marble(canvas, p, color, radius);
    if (ammo.kind != MarbleShotKind.normal) {
      final glyph = switch (ammo.kind) {
        MarbleShotKind.bomb => '✹',
        MarbleShotKind.frost => '❄',
        MarbleShotKind.prism => '✦',
        MarbleShotKind.normal => '',
      };
      _write(canvas, glyph, p, radius * 1.23, const Color(0xFF1C2C42));
    }
  }

  void _marble(Canvas canvas, Offset center, Color color, double radius) {
    canvas.drawCircle(
      center + const Offset(1.4, 3.5),
      radius + 2.7,
      Paint()..color = const Color(0xB0020710),
    );
    canvas.drawCircle(
      center,
      radius + 1.5,
      Paint()..color = Color.lerp(color, const Color(0xFFF6E8BF), 0.66)!,
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = ui.Gradient.radial(
          center + Offset(-radius * 0.40, -radius * 0.47),
          radius * 1.65,
          [
            Color.lerp(color, Colors.white, 0.88)!,
            color,
            Color.lerp(color, const Color(0xFF04111F), 0.75)!,
          ],
          [0.0, 0.53, 1.0],
        ),
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.73),
      0.23,
      math.pi * 0.72,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.38)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25,
    );
    canvas.drawCircle(
      center + Offset(-radius * 0.37, -radius * 0.40),
      radius * 0.24,
      Paint()..color = const Color(0xE8FFFFFF),
    );
    canvas.drawCircle(
      center + Offset(radius * 0.42, radius * 0.39),
      radius * 0.08,
      Paint()..color = const Color(0x99FFFFFF),
    );
  }

  void _particles(Canvas canvas) {
    for (final particle in game.particles) {
      final opacity = (particle.life / particle.totalLife)
          .clamp(0.0, 1.0)
          .toDouble();
      final center = particle.position;
      canvas.drawCircle(
        center,
        particle.radius * opacity,
        Paint()..color = particle.color.withValues(alpha: opacity),
      );
      if (particle.radius > 2.4) {
        canvas.drawLine(
          center,
          center - particle.velocity * 0.027,
          Paint()
            ..color = particle.color.withValues(alpha: opacity * 0.58)
            ..strokeWidth = particle.radius * opacity * 0.55,
        );
      }
    }
    for (final label in game.labels) {
      _write(
        canvas,
        label.text,
        label.position,
        16,
        label.color.withValues(alpha: label.life.clamp(0.0, 1.0).toDouble()),
        shadow: true,
      );
    }
  }

  void _badge(Canvas canvas) {
    if (!game.track.difficult ||
        game.elapsed >= 3.0 ||
        game.status != MarbleStatus.playing) {
      return;
    }
    final opacity = game.elapsed > 2.3
        ? ((3.0 - game.elapsed) / 0.7).clamp(0.0, 1.0).toDouble()
        : 1.0;
    final pill = RRect.fromRectAndRadius(
      const Rect.fromLTWH(57, 18, 286, 42),
      const Radius.circular(21),
    );
    canvas.drawRRect(
      pill,
      Paint()..color = const Color(0xE0183038).withValues(alpha: opacity),
    );
    _write(
      canvas,
      '¡Dos caminos! Más desafío',
      const Offset(200, 39),
      15,
      const Color(0xFFF8DBA6).withValues(alpha: opacity),
    );
  }

  void _write(
    Canvas canvas,
    String text,
    Offset center,
    double size,
    Color color, {
    bool shadow = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w900,
          color: color,
          letterSpacing: size < 12 ? 0.5 : 0,
          shadows: shadow
              ? const [
                  Shadow(
                    color: Colors.black,
                    blurRadius: 8,
                    offset: Offset(1, 2),
                  ),
                ]
              : null,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    painter.paint(
      canvas,
      center - Offset(painter.width / 2, painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant _MarblesPainter oldDelegate) => true;
}
