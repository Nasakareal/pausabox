import 'dart:async';
import '../../services/daily_play.dart';
import 'dart:math' as math;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show compute;
import 'bottle_solver.dart';
import 'bottle_liquid_geometry.dart';
import 'package:flutter/services.dart';
import '../../pausa_theme.dart';
import '../../services/rewarded_ads.dart';
import '../../services/music_service.dart';
import '../../services/game_audio_context.dart';
import 'bottle_progress.dart';
import 'bottle_puzzle.dart';
import 'bottle_mouth_geometry.dart';

class BottleGamePage extends StatefulWidget {
  const BottleGamePage({
    super.key,
    this.difficulty = BottleDifficulty.easy,
    this.generateInBackground = true,
  });
  final bool generateInBackground;
  final BottleDifficulty difficulty;

  @override
  State<BottleGamePage> createState() => _BottleGamePageState();
}

class _BottleGamePageState extends State<BottleGamePage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation;
  final AudioPlayer _soundPlayer = AudioPlayer();
  final List<_BottleHistory> _history = [];
  final GlobalKey _boardKey = GlobalKey();
  final List<GlobalKey> _tileKeys = List.generate(40, (_) => GlobalKey());
  BottlePuzzle? _puzzle;
  BottlePuzzle? _previous;
  late BottleDifficulty _difficulty;
  _PourFlight? _flight;
  OverlayEntry? _flightOverlay;
  int _level = 1;
  int _moves = 0;
  int? _selected;
  bool _busy = false;
  bool _soundEnabled = true;
  BottlePuzzle? _initial;
  BottleMove? _hint;
  String? _message;
  bool _findingHint = false;
  bool _paused = false;
  int _loadToken = 0;
  int? _best;
  int get _scene => ((_level - 1) ~/ 10 + _difficulty.index) % 3;
  Color get _accent =>
      const [Color(0xFF69E5DA), Color(0xFFFFC68A), Color(0xFFBDB3FF)][_scene];
  Color get _background =>
      const [Color(0xFF102B39), Color(0xFF352339), Color(0xFF20264B)][_scene];

  @override
  void initState() {
    super.initState();
    _difficulty = widget.difficulty;
    _animation = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
      value: 1,
    );
    unawaited(_load());
  }

  Future<void> _load() async {
    final token = ++_loadToken;
    final mode = _difficulty;
    var level = await BottleProgress.currentLevel(mode);
    var saved = await BottleProgress.load(level, mode);
    var moves = await BottleProgress.moves(level, mode);
    if (saved?.solved == true) {
      await BottleProgress.complete(level, moves, mode);
      level++;
      saved = await BottleProgress.load(level, mode);
      moves = await BottleProgress.moves(level, mode);
    }
    final best = await BottleProgress.best(level, mode);
    final initial =
        !widget.generateInBackground || (mode.index < 2 && level < 10)
        ? BottlePuzzle.create(level, difficulty: mode)
        : await compute(generateBottleBoard, (level, mode));
    if (!mounted || token != _loadToken) return;
    setState(() {
      _level = level;
      _initial = initial;
      _puzzle = saved ?? initial.copy();
      _moves = saved == null ? 0 : moves;
      _best = best;
      _history.clear();
      _selected = null;
      _hint = null;
      _message = null;
      _busy = false;
      _findingHint = false;
      _paused = false;
      _previous = null;
    });
  }

  Future<void> _cue(String file, {double volume = .40}) async {
    if (!_soundEnabled) return;
    try {
      await _soundPlayer.stop();
      await _soundPlayer.play(
        AssetSource('audio/$file.wav'),
        volume: volume,
        ctx: GameAudioContext.effects,
      );
    } catch (_) {}
  }

  BottleMove? _knownHint(BottlePuzzle current) {
    final initial = _initial;
    if (initial == null) return null;
    final replay = initial.copy();
    while (replay.bonusBottleCount < current.bonusBottleCount) {
      if (!replay.addRewardBottle()) break;
    }
    for (final move in initial.solution) {
      if (replay.sameAs(current)) return move;
      if (replay.pour(move.source, move.target) == null) break;
    }
    return null;
  }

  Future<void> _showHint() async {
    final board = _puzzle;
    if (_busy || _findingHint || _paused || board == null) return;
    setState(() {
      _findingHint = true;
      _message = 'Buscando una ruta…';
      _selected = null;
      _hint = null;
    });
    final token = _loadToken;
    BottleMove? move = _knownHint(board);
    try {
      move ??= (await compute(findBottleHint, board.copy())).move;
    } catch (_) {}
    if (!mounted || token != _loadToken || !identical(board, _puzzle)) return;
    setState(() {
      _findingHint = false;
      _hint = move;
      _message = move == null
          ? 'No encontré una ruta. Deshaz un movimiento o reinicia.'
          : 'Pista: toca la botella ${move.source + 1} y después la ${move.target + 1}.';
    });
    if (move != null) {
      final target = _tileKeys[move.source].currentContext;
      if (target != null && target.mounted) {
        unawaited(
          Scrollable.ensureVisible(
            target,
            duration: const Duration(milliseconds: 220),
            alignment: .5,
          ),
        );
      }
    }
  }

  Future<void> _pause() async {
    if (_busy || _findingHint || _puzzle == null) return;
    setState(() => _paused = true);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _background,
        title: const Text('En pausa', style: TextStyle(color: Colors.white)),
        content: const Text(
          'Tu partida se guarda automáticamente.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.pop(context);
            },
            child: Text('Salir', style: TextStyle(color: _accent)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
    if (mounted) setState(() => _paused = false);
  }

  @override
  void dispose() {
    _removeOverlay();
    _animation.dispose();
    unawaited(_soundPlayer.dispose());
    super.dispose();
  }

  void _removeOverlay() {
    _flightOverlay?.remove();
    _flightOverlay?.dispose();
    _flightOverlay = null;
    _flight = null;
  }

  Future<void> _playSound() async {
    if (!_soundEnabled) return;
    try {
      await _soundPlayer.stop();
      await _soundPlayer.play(
        AssetSource('audio/water_pour.wav'),
        volume: 0.42,
        ctx: GameAudioContext.effects,
      );
    } catch (_) {}
  }

  Rect? _tileRect(int index) {
    final render = _tileKeys[index].currentContext?.findRenderObject();
    final overlayRender = Overlay.of(context).context.findRenderObject();
    if (render is! RenderBox ||
        overlayRender is! RenderBox ||
        !render.hasSize ||
        !overlayRender.hasSize) {
      return null;
    }
    final rect =
        render.localToGlobal(Offset.zero, ancestor: overlayRender) &
        render.size;
    final viewport = _boardKey.currentContext?.findRenderObject();
    if (viewport is RenderBox && viewport.hasSize) {
      final bounds =
          viewport.localToGlobal(Offset.zero, ancestor: overlayRender) &
          viewport.size;
      if (!bounds.contains(rect.center)) return null;
    }
    return rect;
  }

  void _tapBottle(int index) {
    if (_busy || _findingHint || _paused || _puzzle == null) return;
    final puzzle = _puzzle!;
    if (puzzle.isSealed(index)) return;
    unawaited(HapticFeedback.selectionClick());
    if (_selected == null) {
      if (puzzle.bottles[index].isNotEmpty) {
        setState(() {
          _selected = index;
          _message = null;
        });
        unawaited(_cue('water_select', volume: .22));
      }
      return;
    }
    if (_selected == index) {
      setState(() => _selected = null);
      return;
    }
    final source = _selected!;
    final sourceRect = _tileRect(source);
    final targetRect = _tileRect(index);
    final before = puzzle.copy();
    final poured = puzzle.pour(source, index);
    if (poured == null) {
      setState(() {
        if (puzzle.bottles[index].isNotEmpty) _selected = index;
        _hint = null;
        _message = index == puzzle.giantIndex
            ? 'La MEGA solo admite el color de su insignia.'
            : 'Solo puedes verter sobre el mismo color o en un recipiente vacío.';
      });
      unawaited(HapticFeedback.lightImpact());
      return;
    }
    unawaited(DailyPlay.record());
    _history.add(_BottleHistory(before, _moves));
    unawaited(
      _transition(
        before,
        _moves + 1,
        source: source,
        target: index,
        sourceRect: sourceRect,
        targetRect: targetRect,
        poured: poured,
      ),
    );
  }

  Future<void> _transition(
    BottlePuzzle before,
    int nextMoves, {
    int? source,
    int? target,
    Rect? sourceRect,
    Rect? targetRect,
    BottlePour? poured,
  }) async {
    final puzzle = _puzzle!;
    final animated =
        source != null &&
        target != null &&
        sourceRect != null &&
        targetRect != null &&
        poured != null;
    if (animated) {
      _flight = _PourFlight(
        source: source,
        target: target,
        sourceRect: sourceRect,
        targetRect: targetRect,
        before: before.bottles[source],
        after: puzzle.bottles[source],
        capacity: puzzle.capacities[source],
        giant: source == puzzle.giantIndex,
        color: poured.color,
        specialColor: source == puzzle.giantIndex ? puzzle.giantColor : null,
      );
    }
    setState(() {
      _previous = before;
      _moves = nextMoves;
      _selected = null;
      _hint = null;
      _message = null;
      _busy = true;
    });
    _animation.duration = Duration(
      milliseconds: animated ? 680 + poured.amount * 85 : 220,
    );
    if (animated) {
      _flightOverlay = OverlayEntry(builder: (_) => _flightVisual());
      Overlay.of(context).insert(_flightOverlay!);
      unawaited(
        Future<void>.delayed(
          Duration(
            milliseconds: (_animation.duration!.inMilliseconds * .44).round(),
          ),
          () {
            if (mounted && _flight != null && _busy) unawaited(_playSound());
          },
        ),
      );
    }
    try {
      await Future.wait([
        _animation.forward(from: 0).orCancel,
        BottleProgress.save(_level, puzzle, _moves, _difficulty),
      ]);
    } on TickerCanceled {
      return;
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'No se pudo guardar el movimiento.');
      }
    }
    if (!mounted) return;
    _removeOverlay();
    setState(() {
      _previous = null;
      _busy = puzzle.solved;
      if (!puzzle.solved && !puzzle.hasUsefulMove) {
        _message = 'Sin movimientos útiles. Deshaz, reinicia o añade espacio.';
      }
    });
    if (target != null && puzzle.isSealed(target) && !before.isSealed(target)) {
      unawaited(HapticFeedback.mediumImpact());
      if (!puzzle.solved) unawaited(_cue('water_cork'));
    }
    if (puzzle.solved) {
      unawaited(_cue('water_win'));
      await BottleProgress.complete(_level, _moves, _difficulty);
      await RewardedAds.instance.showInterstitialAfterCompletion('gota_a_gota');
      if (mounted) unawaited(_showVictory());
    }
  }

  Widget _flightVisual() {
    final flight = _flight;
    if (flight == null) return const SizedBox.shrink();
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _animation,
          builder: (context, _) {
            final t = _animation.value;
            final towards = Curves.easeInOutCubic.transform(
              (t / .43).clamp(0.0, 1.0),
            );
            final back = Curves.easeInOutCubic.transform(
              ((t - .76) / .24).clamp(0.0, 1.0),
            );
            final overlayWidth = MediaQuery.sizeOf(context).width;
            final sign = flight.targetRect.center.dx < overlayWidth * .50
                ? -1.0
                : 1.0;
            final w = flight.sourceRect.width;
            final h = flight.sourceRect.height;
            final tilt = sign * 1.84 * towards * (1 - back);
            final lip = BottleMouthGeometry.localLip(
              width: w,
              height: h,
              angle: tilt,
              pouringRight: sign > 0,
            );
            final mouth = Offset(
              flight.targetRect.center.dx,
              flight.targetRect.top + flight.targetRect.height * 15 / 156,
            );
            final ready = mouth - lip - Offset(0, math.max(12.0, h * .12));
            final finalPosition = Offset.lerp(
              flight.sourceRect.topLeft,
              ready,
              towards * (1 - back),
            )!;
            final spout = finalPosition + lip;
            final liquidProgress = ((t - .43) / .32).clamp(0.0, 1.0);
            final streamPhase =
                ((t - .43) / .035).clamp(0.0, 1.0) *
                (1 - ((t - .72) / .045).clamp(0.0, 1.0));
            return Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _StreamPainter(
                      start: spout,
                      end: mouth,
                      color: _BottlePainter.colorFor(flight.color),
                      visibility: streamPhase,
                      progress: liquidProgress,
                    ),
                  ),
                ),
                Positioned(
                  left: finalPosition.dx,
                  top: finalPosition.dy,
                  width: w,
                  height: h,
                  child: Transform.rotate(
                    angle: tilt,
                    alignment: Alignment.bottomCenter,
                    child: CustomPaint(
                      painter: _BottlePainter(
                        current: flight.after,
                        previous: flight.before,
                        progress: liquidProgress,
                        capacity: flight.capacity,
                        giant: flight.giant,
                        specialColor: flight.specialColor,
                        tilt: tilt,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _undo() {
    if (_busy || _findingHint || _history.isEmpty || _puzzle == null) return;
    final earlier = _history.removeLast();
    final now = _puzzle!.copy();
    final restore = earlier.board.copy();
    while (restore.bonusBottleCount < now.bonusBottleCount) {
      if (!restore.addRewardBottle()) break;
    }
    _puzzle = restore;
    unawaited(_transition(now, earlier.moves));
  }

  void _reset() {
    if (_busy || _findingHint || _puzzle == null) return;
    final previous = _puzzle!.copy();
    final reset = _initial!.copy();
    for (var i = 0; i < previous.bonusBottleCount; i++) {
      reset.addRewardBottle();
    }
    _puzzle = reset;
    _history.clear();
    unawaited(_transition(previous, 0));
  }

  Future<void> _rewardBottle() async {
    final current = _puzzle;
    if (_busy ||
        _findingHint ||
        current == null ||
        !current.canAddRewardBottle) {
      return;
    }
    final mode = _difficulty;
    final level = _level;
    setState(() => _busy = true);
    var earned = false;
    try {
      earned = await RewardedAds.instance.showRewarded();
      if (!mounted ||
          mode != _difficulty ||
          level != _level ||
          !identical(current, _puzzle)) {
        return;
      }
      if (earned && current.addRewardBottle()) {
        _hint = null;
        _message = null;
        await BottleProgress.save(_level, current, _moves, _difficulty);
        if (!mounted) return;
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('¡Botella extra desbloqueada! Ya puedes usarla.'),
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 2),
          ),
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se obtuvo la recompensa. Intenta de nuevo cuando haya un anuncio disponible.',
            ),
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 3),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No fue posible guardar la recompensa. Reintenta.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted && mode == _difficulty && level == _level) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _showModes() async {
    if (_busy || _findingHint) return;
    final selected = await showModalBottomSheet<BottleDifficulty>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: const Color(0xFFF8FBFF),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 10, 22, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Elige tu reto',
                  style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Cada dificultad conserva su propio progreso.',
                  style: TextStyle(color: PausaColors.muted),
                ),
                const SizedBox(height: 18),
                for (final mode in BottleDifficulty.values) ...[
                  Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(17),
                    child: ListTile(
                      onTap: () => Navigator.of(sheetContext).pop(mode),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 17,
                        vertical: 7,
                      ),
                      leading: Text(
                        mode.emoji,
                        style: const TextStyle(fontSize: 27),
                      ),
                      title: Text(
                        mode.title,
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                      subtitle: Text(
                        mode.subtitle,
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: Icon(
                        mode == _difficulty
                            ? Icons.check_circle_rounded
                            : Icons.chevron_right_rounded,
                        color: const Color(0xFF2C95C6),
                      ),
                    ),
                  ),
                  const SizedBox(height: 9),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted || selected == null || selected == _difficulty) return;
    _animation.value = 1;
    setState(() {
      _difficulty = selected;
      _puzzle = null;
    });
    await _load();
  }

  Future<void> _showVictory() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: Dialog(
          backgroundColor: _background,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 26, 22, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: .55, end: 1.0),
                  duration: const Duration(milliseconds: 550),
                  curve: Curves.elasticOut,
                  builder: (_, value, child) =>
                      Transform.scale(scale: value, child: child),
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          _accent.withValues(alpha: .36),
                          _accent.withValues(alpha: .07),
                        ],
                      ),
                      border: Border.all(color: _accent.withValues(alpha: .45)),
                    ),
                    child: Icon(
                      Icons.emoji_events_rounded,
                      size: 55,
                      color: _accent,
                    ),
                  ),
                ),
                const SizedBox(height: 15),
                Text(
                  'NIVEL $_level COMPLETADO',
                  style: TextStyle(
                    color: _accent,
                    fontWeight: FontWeight.w900,
                    fontSize: 11,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 7),
                const Text(
                  '¡Colores en su lugar!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .07),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _stat('MOVIMIENTOS', '$_moves'),
                      _stat('BOTELLAS', '${_puzzle?.sealedCount ?? 0}'),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(dialogContext);
                      _nextLevel();
                    },
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: const Text('Siguiente nivel'),
                    style: FilledButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: _background,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                    Navigator.pop(context);
                  },
                  child: const Text(
                    'Volver a la biblioteca',
                    style: TextStyle(color: Colors.white70),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _nextLevel() {
    _animation.value = 1;
    setState(() {
      _puzzle = null;
      _busy = true;
    });
    unawaited(_load());
  }

  @override
  Widget build(BuildContext context) {
    final puzzle = _puzzle;
    final blocked = _busy || _findingHint || _paused;
    return Scaffold(
      backgroundColor: _background,
      body: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(painter: _WaterBackdrop(_scene)),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 850),
                child: puzzle == null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(color: _accent),
                            const SizedBox(height: 16),
                            const Text(
                              'Preparando el nivel…',
                              style: TextStyle(color: Colors.white70),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: Text(
                                'Volver',
                                style: TextStyle(color: _accent),
                              ),
                            ),
                          ],
                        ),
                      )
                    : Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                            child: Row(
                              children: [
                                IconButton(
                                  onPressed: _busy
                                      ? null
                                      : () => Navigator.pop(context),
                                  icon: const Icon(Icons.arrow_back_rounded),
                                  color: Colors.white,
                                  tooltip: 'Volver',
                                ),
                                const Expanded(
                                  child: Text(
                                    'Gota a Gota',
                                    maxLines: 1,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 22,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -.7,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  onPressed: blocked ? null : _showModes,
                                  color: _accent,
                                  disabledColor: Colors.white24,
                                  icon: const Icon(Icons.tune_rounded),
                                  tooltip: 'Elegir dificultad',
                                ),
                                IconButton(
                                  onPressed: blocked ? null : _pause,
                                  color: _accent,
                                  disabledColor: Colors.white24,
                                  icon: const Icon(Icons.pause_rounded),
                                  tooltip: 'Pausa',
                                ),
                                PopupMenuButton<String>(
                                  icon: const Icon(
                                    Icons.more_vert_rounded,
                                    color: Colors.white70,
                                  ),
                                  onSelected: (value) async {
                                    if (value == 'sound') {
                                      setState(
                                        () => _soundEnabled = !_soundEnabled,
                                      );
                                    }
                                    if (value == 'music') {
                                      await MusicService.instance.toggle();
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    PopupMenuItem(
                                      value: 'sound',
                                      child: Text(
                                        _soundEnabled
                                            ? 'Silenciar efectos'
                                            : 'Activar efectos',
                                      ),
                                    ),
                                    PopupMenuItem(
                                      value: 'music',
                                      child: Text(
                                        MusicService.instance.enabled.value
                                            ? 'Pausar música'
                                            : 'Activar música',
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(15, 4, 15, 0),
                            child: _overview(puzzle),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(15, 8, 15, 2),
                            child: Row(
                              children: [
                                Text(
                                  'Capacidad por botella: ${puzzle.normalCapacity} capas',
                                  style: const TextStyle(
                                    color: Colors.white60,
                                    fontSize: 11,
                                  ),
                                ),
                                const Spacer(),
                                if (puzzle.hasGiant)
                                  Text(
                                    'MEGA · ${puzzle.giantCapacity}',
                                    style: const TextStyle(
                                      color: Color(0xFFFFCC81),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: LayoutBuilder(
                              builder: (context, c) {
                                final count = puzzle.bottles.length;
                                final availableWidth = math.max(
                                  1.0,
                                  c.maxWidth - 24,
                                );
                                final availableHeight = math.max(
                                  1.0,
                                  c.maxHeight - 12,
                                );
                                var bestWidth = 0.0;
                                var columns = 3;
                                for (var n = 2; n <= math.min(count, 9); n++) {
                                  final rows = (count / n).ceil();
                                  final candidate = math.min(
                                    availableWidth / n - 5,
                                    (availableHeight / rows - 24) /
                                        (puzzle.hasGiant ? 2.45 : 2.12),
                                  );
                                  if (candidate > bestWidth) {
                                    bestWidth = candidate;
                                    columns = n;
                                  }
                                }
                                final width = math.min(
                                  math.max(1.0, availableWidth - 5),
                                  bestWidth.clamp(43.0, 94.0).toDouble(),
                                );
                                if (columns * (width + 5) > availableWidth) {
                                  columns = math.max(
                                    1,
                                    (availableWidth / (width + 5)).floor(),
                                  );
                                }
                                return SingleChildScrollView(
                                  key: _boardKey,
                                  physics: _busy
                                      ? const NeverScrollableScrollPhysics()
                                      : const BouncingScrollPhysics(),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      minHeight: availableHeight,
                                    ),
                                    child: Center(
                                      child: AnimatedBuilder(
                                        animation: _animation,
                                        builder: (_, __) => Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            for (
                                              var start = 0;
                                              start < count;
                                              start += columns
                                            )
                                              Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      vertical: 2,
                                                    ),
                                                child: Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.end,
                                                  children: [
                                                    for (
                                                      var i = start;
                                                      i <
                                                          math.min(
                                                            start + columns,
                                                            count,
                                                          );
                                                      i++
                                                    )
                                                      Padding(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 2.5,
                                                            ),
                                                        child: _bottleTile(
                                                          i,
                                                          width,
                                                          puzzle.bottles[i],
                                                          _previous != null &&
                                                                  i <
                                                                      _previous!
                                                                          .bottles
                                                                          .length
                                                              ? _previous!
                                                                    .bottles[i]
                                                              : null,
                                                          puzzle,
                                                        ),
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
                              },
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 2, 12, 9),
                            child: _controls(puzzle, blocked),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _overview(BottlePuzzle puzzle) {
    final shown = _busy && _previous != null ? _previous! : puzzle;
    final sealed = shown.sealedCount;
    final goal = puzzle.goalCount;
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 10, 13, 11),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _difficulty.title.toUpperCase(),
                      style: TextStyle(
                        color: _accent,
                        fontSize: 10,
                        letterSpacing: 1.6,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      'Nivel $_level',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 25,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
              _stat('MOVIMIENTOS', '$_moves'),
              const SizedBox(width: 18),
              _stat('LISTAS', '$sealed/$goal'),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: goal == 0 ? 0 : (sealed / goal).clamp(0.0, 1.0),
              minHeight: 5,
              color: _accent,
              backgroundColor: Colors.white12,
            ),
          ),
          if (_best != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Récord: $_best movimientos',
                style: const TextStyle(color: Colors.white54, fontSize: 10),
              ),
            ),
        ],
      ),
    );
  }

  Widget _stat(String caption, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Text(
        caption,
        style: const TextStyle(
          color: Colors.white60,
          fontSize: 9,
          letterSpacing: .5,
          fontWeight: FontWeight.w700,
        ),
      ),
      Text(
        value,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 23,
          fontWeight: FontWeight.w900,
        ),
      ),
    ],
  );

  Widget _controls(BottlePuzzle puzzle, bool blocked) {
    final message =
        _message ??
        (_selected != null
            ? 'Toca un recipiente iluminado para verter.'
            : _level == 1 && _moves == 0
            ? '¡A poner todo en orden!'
            : 'Un color por botella. Sin prisa.');
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          message,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: _hint != null ? _accent : Colors.white70,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (_level == 1 && _moves == 0 && _selected == null && _message == null)
          const Text(
            'Toca una botella y después otra del mismo color o vacía.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white54, fontSize: 10),
          ),
        const SizedBox(height: 7),
        Row(
          children: [
            _tool(
              Icons.undo_rounded,
              'Deshacer',
              blocked || _history.isEmpty ? null : _undo,
            ),
            const SizedBox(width: 6),
            _tool(
              Icons.lightbulb_outline_rounded,
              'Pista',
              blocked ? null : _showHint,
            ),
            const SizedBox(width: 6),
            _tool(Icons.refresh_rounded, 'Reiniciar', blocked ? null : _reset),
          ],
        ),
        if (puzzle.canAddRewardBottle)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: SizedBox(
              width: double.infinity,
              height: 43,
              child: FilledButton.icon(
                onPressed: blocked ? null : _rewardBottle,
                icon: const Icon(Icons.ondemand_video_rounded, size: 18),
                label: const Text(
                  'Ver anuncio · +1 botella vacía',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: _accent,
                  foregroundColor: _background,
                  disabledBackgroundColor: Colors.white12,
                  disabledForegroundColor: Colors.white38,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          )
        else if (puzzle.bonusBottleCount >= BottlePuzzle.maxRewardBottles)
          const Padding(
            padding: EdgeInsets.only(top: 7),
            child: Text(
              '4 botellas extra desbloqueadas',
              style: TextStyle(color: Colors.white54, fontSize: 11),
            ),
          ),
      ],
    );
  }

  Widget _tool(IconData icon, String label, VoidCallback? action) => Expanded(
    child: Material(
      color: Colors.white.withValues(alpha: action == null ? .035 : .09),
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: action,
        borderRadius: BorderRadius.circular(13),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                color: action == null ? Colors.white24 : _accent,
                size: 23,
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  color: action == null ? Colors.white30 : Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _bottleTile(
    int index,
    double width,
    List<int> colors,
    List<int>? previous,
    BottlePuzzle puzzle,
  ) {
    final sealed = puzzle.isSealed(index);
    final active = _selected == index;
    final giant = index == puzzle.giantIndex;
    final destination = _selected != null && puzzle.canPour(_selected!, index);
    final hinted = _hint?.source == index || _hint?.target == index;
    final glassHeight =
        width * (giant ? 2.45 : 1.85 + (puzzle.capacities[index] - 4) * .12);
    final displayProgress = _flight == null
        ? _animation.value
        : ((_animation.value - .43) / .32).clamp(0.0, 1.0);
    final visibleSealed =
        sealed &&
        (_previous == null ||
            _previous!.isSealed(index) ||
            displayProgress >= .98);
    final highlight = active || hinted || destination;
    final label = giant
        ? 'MEGA ${colors.length}/${puzzle.capacities[index]}'
        : visibleSealed
        ? '✓'
        : '${index + 1}';
    return Semantics(
      button: !sealed,
      selected: active,
      label:
          '${giant ? 'Botella gigante' : 'Botella ${index + 1}'}, ${colors.length} de ${puzzle.capacities[index]} capas${sealed ? ', terminada y sellada' : ''}',
      child: GestureDetector(
        onTap: sealed ? null : () => _tapBottle(index),
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: width,
          height: glassHeight + 20,
          child: Column(
            children: [
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  decoration: BoxDecoration(
                    gradient: highlight
                        ? RadialGradient(
                            colors: [
                              _accent.withValues(
                                alpha: active || hinted ? .23 : .12,
                              ),
                              Colors.transparent,
                            ],
                          )
                        : null,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: active || hinted
                          ? _accent.withValues(alpha: .75)
                          : destination
                          ? _accent.withValues(alpha: .27)
                          : Colors.transparent,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Transform.translate(
                      offset: Offset(0, active ? -5 : 0),
                      child: SizedBox.expand(
                        key: _tileKeys[index],
                        child: Opacity(
                          opacity: _flight?.source == index ? 0 : 1,
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: _BottlePainter(
                                current: colors,
                                previous: previous ?? colors,
                                progress:
                                    previous == null ||
                                        _BottlePainter._sameColors(
                                          colors,
                                          previous,
                                        )
                                    ? 1.0
                                    : displayProgress,
                                capacity: puzzle.capacities[index],
                                giant: giant,
                                specialColor: giant ? puzzle.giantColor : null,
                                sealed: visibleSealed,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                height: 3,
                width: width * .75,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(5),
                  color: highlight
                      ? _accent.withValues(alpha: .5)
                      : Colors.white12,
                ),
              ),
              SizedBox(
                height: 17,
                child: Center(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    style: TextStyle(
                      color: visibleSealed
                          ? const Color(0xFF84F5B1)
                          : giant
                          ? const Color(0xFFFFCA77)
                          : highlight
                          ? _accent
                          : Colors.white38,
                      fontSize: giant ? 8 : 11,
                      fontWeight: FontWeight.w900,
                    ),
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

class _BottleHistory {
  const _BottleHistory(this.board, this.moves);
  final BottlePuzzle board;
  final int moves;
}

class _PourFlight {
  const _PourFlight({
    required this.source,
    required this.target,
    required this.sourceRect,
    required this.targetRect,
    required this.before,
    required this.after,
    required this.capacity,
    required this.giant,
    required this.color,
    this.specialColor,
  });
  final int? specialColor;
  final int source;
  final int target;
  final Rect sourceRect;
  final Rect targetRect;
  final List<int> before;
  final List<int> after;
  final int capacity;
  final bool giant;
  final int color;
}

class _StreamPainter extends CustomPainter {
  const _StreamPainter({
    required this.start,
    required this.end,
    required this.color,
    required this.visibility,
    required this.progress,
  });
  final Offset start;
  final Offset end;
  final Color color;
  final double visibility;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (visibility <= 0) return;
    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo(
        (start.dx + end.dx) / 2 + 9,
        (start.dy + end.dy) / 2,
        end.dx,
        end.dy,
      );
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: 0.18 * visibility)
        ..strokeWidth = 10 * visibility
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: 0.95 * visibility)
        ..strokeWidth = 4 * visibility
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = Color.lerp(
          color,
          Colors.white,
          .58,
        )!.withValues(alpha: .72 * visibility)
        ..strokeWidth = 1.25 * visibility
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
    for (var i = 0; i < 5; i++) {
      final phase = (progress * 3 + i * .19) % 1;
      final spread = (i.isEven ? -1 : 1) * (2 + phase * 9);
      final point = end + Offset(spread, -math.sin(phase * math.pi) * 9);
      canvas.drawCircle(
        point,
        (1.7 - phase * .8) * visibility,
        Paint()..color = color.withValues(alpha: (1 - phase) * visibility),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StreamPainter old) =>
      old.start != start ||
      old.end != end ||
      old.visibility != visibility ||
      old.progress != progress ||
      old.color != color;
}

class _BottlePainter extends CustomPainter {
  const _BottlePainter({
    required this.current,
    required this.previous,
    required this.progress,
    required this.capacity,
    required this.giant,
    this.specialColor,
    this.sealed = false,
    this.tilt = 0,
  });

  final List<int> current;
  final List<int> previous;
  final double progress;
  final int capacity;
  final bool giant;
  final int? specialColor;
  final bool sealed;
  final double tilt;

  static const _originalColors = <Color>[
    Color(0xFFF84A5A),
    Color(0xFFFFD43E),
    Color(0xFF00D9D7),
    Color(0xFF9361F7),
    Color(0xFF19C878),
    Color(0xFF4188FF),
    Color(0xFFFF883A),
    Color(0xFFFF72C8),
    Color(0xFFB5EA48),
  ];

  static Color colorFor(int index) {
    if (index < _originalColors.length) return _originalColors[index];
    return HSVColor.fromAHSV(
      1,
      (index * 137.50776 + 41) % 360,
      0.58 + (index % 3) * 0.10,
      0.80 + (index % 4) * 0.044,
    ).toColor();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 84, size.height / 156);
    final shadow = Paint()
      ..color = giant ? const Color(0x33B9933F) : const Color(0x1D3D698D)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    canvas.drawOval(const Rect.fromLTWH(18, 143, 49, 7), shadow);

    final glassPath = Path()
      ..moveTo(30, 17)
      ..lineTo(30, 34)
      ..cubicTo(30, 41, 16, 42, 16, 54)
      ..lineTo(16, 132)
      ..quadraticBezierTo(16, 146, 30, 146)
      ..lineTo(55, 146)
      ..quadraticBezierTo(69, 146, 69, 132)
      ..lineTo(69, 54)
      ..cubicTo(69, 42, 55, 41, 55, 34)
      ..lineTo(55, 17)
      ..close();
    canvas.drawPath(
      glassPath,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0x6044A4C1), Color(0x183DA5C8), Color(0x7057A5C2)],
          stops: [0, 0.42, 1],
        ).createShader(const Rect.fromLTWH(14, 15, 58, 132)),
    );
    canvas.save();
    canvas.clipPath(glassPath);
    canvas.clipPath(
      Path()..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(19, 46, 47, 97),
          const Radius.circular(9),
        ),
      ),
    );
    final amounts = <(int, double)>[];
    final count = math.max(previous.length, current.length);
    for (var i = 0; i < count; i++) {
      final existed = i < previous.length;
      final remains = i < current.length;
      final amount = existed && remains
          ? 1.0
          : existed
          ? 1 - progress
          : progress;
      if (amount <= 0) continue;
      final value = remains ? current[i] : previous[i];
      if (amounts.isNotEmpty && amounts.last.$1 == value) {
        final last = amounts.removeLast();
        amounts.add((value, last.$2 + amount));
      } else {
        amounts.add((value, amount));
      }
    }
    var filled = amounts.fold<double>(0, (n, layer) => n + layer.$2);
    for (final layer in amounts.reversed) {
      final polygon = BottleLiquidGeometry.fill(
        filled / capacity,
        tilt,
        size.width / 84,
        size.height / 156,
      );
      if (polygon.isNotEmpty) {
        final shape = Path()..addPolygon(polygon, true);
        final color = colorFor(layer.$1);
        canvas.drawPath(
          shape,
          Paint()
            ..shader = LinearGradient(
              colors: [
                Color.lerp(color, Colors.black, .17)!,
                color,
                Color.lerp(color, Colors.white, .30)!,
                color,
                Color.lerp(color, Colors.black, .22)!,
              ],
              stops: const [0, .22, .46, .68, 1],
            ).createShader(BottleLiquidGeometry.reservoir),
        );
        if (tilt.abs() < .001) {
          final surface = 143 - 97 * (filled / capacity);
          canvas.drawOval(
            Rect.fromLTWH(19, surface - 2, 47, 4),
            Paint()..color = Color.lerp(color, Colors.white, .40)!,
          );
          canvas.drawLine(
            Offset(25, surface + 1),
            Offset(60, surface + 1),
            Paint()
              ..color = Colors.white.withValues(alpha: .35)
              ..strokeWidth = .8,
          );
        }
      }
      filled -= layer.$2;
    }
    canvas.restore();
    canvas.drawPath(
      glassPath,
      Paint()
        ..color = giant ? const Color(0xFFB69350) : const Color(0xFF9EC8D9)
        ..strokeWidth = giant ? 3.2 : 2.6
        ..style = PaintingStyle.stroke,
    );
    canvas.drawPath(
      Path()
        ..moveTo(26, 49)
        ..quadraticBezierTo(23, 56, 23, 68)
        ..lineTo(23, 129),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.70)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3.8
        ..style = PaintingStyle.stroke,
    );
    canvas.drawLine(
      const Offset(62, 68),
      const Offset(62, 128),
      Paint()
        ..color = const Color(0x5082BCD4)
        ..strokeWidth = 1.6,
    );
    canvas.drawArc(
      const Rect.fromLTWH(21, 131, 43, 12),
      0,
      math.pi,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: .35)
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
    final rim = RRect.fromRectAndRadius(
      const Rect.fromLTWH(26, 10, 33, 10),
      const Radius.circular(4),
    );
    canvas.drawRRect(
      rim,
      Paint()
        ..shader = LinearGradient(
          colors: giant
              ? const [Color(0xFFFFEAC7), Color(0xFFFDFCF8), Color(0xFFCA9D52)]
              : const [Color(0xFFD1EBF8), Color(0xFFFFFFFF), Color(0xFF9DC8DB)],
        ).createShader(const Rect.fromLTWH(26, 10, 33, 10)),
    );
    canvas.drawRRect(
      rim,
      Paint()
        ..color = giant ? const Color(0xFFAE8034) : const Color(0xFF729BAF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7,
    );
    canvas.drawOval(
      const Rect.fromLTWH(30, 11.5, 25, 6),
      Paint()
        ..color = giant ? const Color(0xFF7E6743) : const Color(0xFF203C50),
    );
    canvas.drawArc(
      const Rect.fromLTWH(30, 11.5, 25, 6),
      0,
      math.pi,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.73)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85,
    );
    if (sealed) {
      final cork = Path()
        ..moveTo(29, 14)
        ..lineTo(28, 2)
        ..quadraticBezierTo(42, -4, 57, 2)
        ..lineTo(56, 14)
        ..close();
      canvas.drawPath(
        cork,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFF9E602D), Color(0xFFD8A464), Color(0xFFB77B40)],
          ).createShader(const Rect.fromLTWH(28, 0, 30, 15)),
      );
      canvas.drawPath(
        cork,
        Paint()
          ..color = const Color(0xFF80512C)
          ..strokeWidth = 1.7
          ..style = PaintingStyle.stroke,
      );
      canvas.drawOval(
        const Rect.fromLTWH(28, -2, 30, 7),
        Paint()..color = const Color(0xFFEBC48A),
      );
      canvas.drawLine(
        const Offset(33, 8),
        const Offset(53, 8),
        Paint()
          ..color = const Color(0x66814E26)
          ..strokeWidth = 1.1,
      );
    }
    if (giant) {
      canvas.drawCircle(
        const Offset(42.5, 32),
        6,
        Paint()..color = const Color(0xFFF8E5B1),
      );
      canvas.drawCircle(
        const Offset(42.5, 32),
        4,
        Paint()..color = colorFor(specialColor ?? 0),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BottlePainter old) =>
      old.progress != progress ||
      old.tilt != tilt ||
      old.capacity != capacity ||
      old.giant != giant ||
      old.specialColor != specialColor ||
      old.sealed != sealed ||
      !_sameColors(old.current, current) ||
      !_sameColors(old.previous, previous);

  static bool _sameColors(List<int> a, List<int> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

class _WaterBackdrop extends CustomPainter {
  const _WaterBackdrop(this.scene);
  final int scene;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final palette = const [
      [Color(0xFF12394B), Color(0xFF071723), Color(0xFF246E79)],
      [Color(0xFF482D46), Color(0xFF19172B), Color(0xFFBC7866)],
      [Color(0xFF303B69), Color(0xFF10182D), Color(0xFF7475CA)],
    ][scene];
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [palette[0], palette[1]],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -.12),
          radius: .85,
          colors: [palette[2].withValues(alpha: .33), Colors.transparent],
        ).createShader(rect),
    );
    final lines = Paint()
      ..color = Colors.white.withValues(alpha: .035)
      ..strokeWidth = 1;
    for (var i = 0; i < 9; i++) {
      final y = size.height * (.14 + i * .095);
      final wave = Path()
        ..moveTo(0, y)
        ..cubicTo(
          size.width * .30,
          y - 28,
          size.width * .65,
          y + 29,
          size.width,
          y - 6,
        );
      canvas.drawPath(wave, lines..style = PaintingStyle.stroke);
    }
    final random = math.Random(64 + scene);
    for (var i = 0; i < 30; i++) {
      final p = Offset(
        random.nextDouble() * size.width,
        random.nextDouble() * size.height,
      );
      final radius = 2 + random.nextDouble() * 11;
      canvas.drawCircle(
        p,
        radius,
        Paint()
          ..color = palette[2].withValues(alpha: .10)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WaterBackdrop oldDelegate) =>
      oldDelegate.scene != scene;
}
