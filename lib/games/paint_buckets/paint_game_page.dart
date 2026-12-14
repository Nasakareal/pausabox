import 'dart:async';
import '../../services/daily_play.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart';
import '../../pausa_theme.dart';
import '../../services/rewarded_ads.dart';
import 'paint_model.dart';
import 'paint_progress.dart';
import 'sand_stage.dart';
import 'sand_flow.dart';
import 'belt_geometry.dart';
import 'paint_sound.dart';

PaintBoard _loadPaintBoard((int, int, List<int>, int) request) {
  final (level, version, moves, slots) = request;
  return PaintBoard.restore(
    PaintPuzzle.forVersion(level, version),
    moves,
    extraSlots: slots,
    settleLive: false,
  );
}

String _colorLabel(Color color) {
  final hsv = HSVColor.fromColor(color);
  if (hsv.saturation < .20) return hsv.value > .78 ? 'Marfil' : 'Gris';
  final hue = hsv.hue;
  final base = hue < 16 || hue >= 344
      ? 'Rojo'
      : hue < 45
      ? 'Naranja'
      : hue < 70
      ? 'Amarillo'
      : hue < 160
      ? 'Verde'
      : hue < 195
      ? 'Turquesa'
      : hue < 255
      ? 'Azul'
      : hue < 292
      ? 'Violeta'
      : 'Rosa';
  return '$base ${hsv.value < .65
      ? 'oscuro'
      : hsv.saturation < .45
      ? 'claro'
      : 'intenso'}';
}

class PaintGamePage extends StatefulWidget {
  const PaintGamePage({super.key, this.watchRewarded, this.generateInBackground = true});
  final bool generateInBackground;
  final Future<bool> Function()? watchRewarded;
  @override
  State<PaintGamePage> createState() => _PaintGamePageState();
}

class _PaintGamePageState extends State<PaintGamePage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final PaintSound _sound = PaintSound();
  late final AnimationController _motionController;
  late final AnimationController _idleBelt;
  SandFlow? _flow;
  int? _queuedLane;
  final List<int> _pendingLanes = [];
  bool _liveRunning = false;
  bool _paused = false;
  Completer<void>? _resumeSignal;
  Completer<void>? _liveDone;

  void _releasePause() {
    final signal = _resumeSignal;
    _resumeSignal = null;
    if (signal != null && !signal.isCompleted) signal.complete();
  }

  void _togglePause() {
    if (_busy || _board == null || _board!.won) return;
    setState(() => _paused = !_paused);
    if (_paused) {
      _resumeSignal = Completer<void>();
      _motionController.stop();
      _idleBelt.stop();
      _sound.setForeground(false);
    } else {
      _sound.setForeground(true);
      _releasePause();
      if (!_liveRunning) unawaited(_runLive());
    }
  }

  Future<bool> _playLiveMotion() async {
    while (mounted && !_busy) {
      if (_paused) {
        await _resumeSignal?.future;
        continue;
      }
      if (_motionController.value >= 1) return true;
      try {
        await _motionController.forward().orCancel;
        return mounted && !_busy;
      } on TickerCanceled {
        if (!mounted || _busy) return false;
      }
    }
    return false;
  }

  PaintBoard? get _inputBoard => _flow?.result ?? _board;
  int _pendingCount(int lane) => _pendingLanes.where((i) => i == lane).length;
  bool _canChooseLive(int lane) {
    final board = _inputBoard;
    return !_busy &&
        !_paused &&
        board != null &&
        !board.won &&
        board.active.length + _pendingLanes.length < board.slotCapacity &&
        board.lanes[lane].length > _pendingCount(lane);
  }

  Future<void> _runLive() async {
    if (_liveRunning ||
        _busy ||
        _paused ||
        _board?.puzzle.liveBelt != true ||
        !mounted) {
      return;
    }
    _liveRunning = true;
    final done = Completer<void>();
    _liveDone = done;
    _idleBelt.stop();
    _idleBelt.value = 0;
    try {
      while (mounted && !_busy) {
        if (_paused) {
          await _resumeSignal?.future;
          continue;
        }
        final current = _board!;
        if (_pendingLanes.isNotEmpty) {
          final next = current.copy();
          final pending = List<int>.of(_pendingLanes);
          for (final lane in pending) {
            next.select(lane, recordLive: true);
          }
          setState(() {
            _pendingLanes.clear();
            _board = next;
            _resetSlots(next);
            _error = null;
          });
          await PaintProgress.save(next.puzzle.level, next.choices);
          if (!mounted || _busy) return;
          if (_paused) {
            await _resumeSignal?.future;
            if (!mounted || _busy) return;
          }
        }
        final next = _board!.copy();
        next.prepareLiveBelt();
        final changed =
            next.active.map((b) => b.id).join(',') !=
            _board!.active.map((b) => b.id).join(',');
        if (changed) {
          setState(() {
            _board = next;
            _resetSlots(next);
          });
        }
        final selected = _board!;
        if (selected.won) {
          if (!_savedWin) {
            unawaited(_sound.play(PaintCue.victory));
            await _finish(selected);
          }
          break;
        }
        if (!selected.canSweepLive &&
            !selected.hasUnadvancedSelection &&
            (!selected.puzzle.slowSand || selected.active.isEmpty)) {
          if (_pendingLanes.isNotEmpty) continue;
          break;
        }
        final plan = SandFlow.plan(selected, selected.beltSlots, -1);
        _motionController.duration = Duration(
          milliseconds: plan.duration.ceil(),
        );
        _motionController.value = 0;
        setState(() => _flow = plan);
        _sound.begin(plan);
        if (!await _playLiveMotion()) return;
        if (!mounted || _busy) return;
        final settled = plan.result;
        setState(() {
          _board = settled;
          _flow = null;
          _resetSlots(settled);
        });
        if (plan.finishedAt.isNotEmpty) unawaited(HapticFeedback.lightImpact());
      }
    } on TickerCanceled {
      return;
    } catch (_) {
      if (mounted) {
        setState(() {
          _pendingLanes.clear();
          _flow = null;
          _error =
              'No se pudo continuar la cinta. Reinicia o deshaz la última elección.';
        });
      }
    } finally {
      _sound.end();
      _liveRunning = false;
      if (!done.isCompleted) done.complete();
      if (identical(_liveDone, done)) _liveDone = null;
      if (mounted) setState(() {});
    }
  }

  final Map<int, int> _slots = {};
  List<PaintBucket?> get _stageBuckets {
    final buckets = List<PaintBucket?>.filled(PaintBoard.maxSlots, null);
    for (final bucket in _board?.active ?? const <PaintBucket>[]) {
      final slot = _slots[bucket.id];
      if (slot != null) buckets[slot] = bucket;
    }
    return buckets;
  }

  void _resetSlots(PaintBoard board) {
    _slots.clear();
    if (board.puzzle.conveyor) {
      _slots.addAll(board.beltSlots);
    } else {
      for (var i = 0; i < board.active.length; i++) {
        _slots[board.active[i].id] = i;
      }
    }
  }

  int _freeSlot() => List<int>.generate(
    _board!.slotCapacity,
    (i) => i,
  ).firstWhere((i) => !_slots.containsValue(i));

  void _resumeBelt() {
    _idleBelt.stop();
    _idleBelt.value = 0;
    if (_board?.puzzle.liveBelt == true) return;
    if (_board?.puzzle.conveyor == true &&
        _board!.active.isNotEmpty &&
        !_board!.won &&
        !MediaQuery.disableAnimationsOf(context)) {
      _idleBelt.repeat();
    }
  }

  Future<void> _alignBelt(PaintBoard board) async {
    if (!board.puzzle.conveyor) return;
    if (board.active.isNotEmpty &&
        _idleBelt.isAnimating &&
        _idleBelt.value > .001) {
      final remaining = ((1 - _idleBelt.value) * BeltGeometry.periodMs).round();
      await _idleBelt
          .animateTo(
            1,
            duration: Duration(milliseconds: remaining),
            curve: Curves.linear,
          )
          .orCancel;
    }
    _idleBelt.stop();
    _idleBelt.value = 0;
  }

  void _soundFrame() {
    final flow = _flow;
    if (flow != null) _sound.tick(_motionController.value * flow.duration);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _sound.setForeground(state == AppLifecycleState.resumed && !_paused);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _releasePause();
    _motionController.removeListener(_soundFrame);
    unawaited(_sound.dispose());
    _motionController.dispose();
    _idleBelt.dispose();
    super.dispose();
  }

  PaintBoard? _board;
  bool _busy = true, _savedWin = false, _watchingAd = false;
  String? _adMessage;
  String? _error;
  @override
  void initState() {
    super.initState();
    _motionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 245),
      animationBehavior: AnimationBehavior.preserve,
    );
    _idleBelt = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: BeltGeometry.periodMs),
    );
    WidgetsBinding.instance.addObserver(this);
    _motionController.addListener(_soundFrame);
    _sound.warmUp();
    unawaited(_load());
    if (widget.watchRewarded == null) unawaited(RewardedAds.instance.preload());
  }

  Future<PaintBoard> _generateBoard((int, int, List<int>, int) request) async {
    if (!widget.generateInBackground) return _loadPaintBoard(request);
    return compute(_loadPaintBoard, request);
  }

  Future<void> _load() async {
    try {
      final level = await PaintProgress.level();
      var moves = await PaintProgress.load(level);
      var version = await PaintProgress.artVersion(level);
      if (version >= 9 && version < PaintPuzzle.latestVersion) {
        await PaintProgress.resetWithNewArt(level);
        moves = [];
        version = PaintPuzzle.latestVersion;
      }
      final extraSlots = await PaintProgress.extraSlots(level);
      final board = await _generateBoard((
        level,
        version,
        moves,
        extraSlots,
      ));
      if (!mounted) return;
      setState(() {
        _board = board;
        _error = null;
        _adMessage = null;
        _savedWin = false;
        _flow = null;
        _resetSlots(board);
      });
      _resumeBelt();
      if (board.won) await _finish(board);
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo cargar la pintura.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        if (_board?.puzzle.liveBelt == true) unawaited(_runLive());
      }
    }
  }

  Future<void> _finish(PaintBoard board) async {
    await PaintProgress.complete(board.puzzle.level);
    await RewardedAds.instance.showInterstitialAfterCompletion('pintura_pop');
    if (mounted && identical(_board, board)) setState(() => _savedWin = true);
  }

  Future<void> _choose(int lane) async {
    final board = _board!;
    if (board.puzzle.liveBelt) {
      if (!_canChooseLive(lane)) return;
      unawaited(DailyPlay.record());
      setState(() => _pendingLanes.add(lane));
      unawaited(HapticFeedback.selectionClick());
      unawaited(_sound.play(PaintCue.select));
      unawaited(_runLive());
      return;
    }
    if (_busy) {
      final after = _flow?.result;
      if (_queuedLane == null &&
          after != null &&
          !after.stuck &&
          !after.won &&
          after.lanes[lane].isNotEmpty) {
        setState(() => _queuedLane = lane);
        unawaited(HapticFeedback.selectionClick());
      }
      return;
    }
    if (board.stuck || board.won) return;
    final next = board.copy();
    if (!next.select(lane)) return;
    unawaited(DailyPlay.record());
    setState(() {
      _busy = true;
      _error = null;
    });
    var saved = false;
    var completed = false;
    try {
      await PaintProgress.save(board.puzzle.level, next.choices);
      saved = true;
      if (!mounted) return;
      await _alignBelt(board);
      if (!mounted) return;
      setState(() {
        _board = next;
        final added = next.active.last;
        _slots[added.id] = next.puzzle.conveyor
            ? next.beltSlots[added.id]!
            : _freeSlot();
      });
      final added = next.active.last;
      final plan = SandFlow.plan(next, _slots, _slots[added.id]!);
      unawaited(HapticFeedback.selectionClick());
      unawaited(_sound.play(PaintCue.select));
      _motionController.duration = Duration(milliseconds: plan.duration.ceil());
      _motionController.value = 0;
      setState(() => _flow = plan);
      _sound.begin(plan);
      if (MediaQuery.disableAnimationsOf(context)) {
        _motionController.value = 1;
      } else {
        await _motionController.forward().orCancel;
      }
      if (!mounted) return;
      final settled = plan.result;
      setState(() {
        _board = settled;
        _flow = null;
        _slots.removeWhere((id, _) => !settled.active.any((b) => b.id == id));
      });
      if (plan.finishedAt.isNotEmpty) unawaited(HapticFeedback.lightImpact());
      if (settled.won) {
        unawaited(_sound.play(PaintCue.victory));
        await _finish(settled);
      } else if (settled.stuck) {
        unawaited(_sound.play(PaintCue.blocked));
      }
      completed = true;
    } on TickerCanceled {
      return;
    } catch (_) {
      if (mounted) {
        final restored = PaintBoard.restore(
          next.puzzle,
          saved ? next.choices : board.choices,
          extraSlots: next.extraSlots,
        );
        setState(() {
          _board = restored;
          _resetSlots(restored);
          _flow = null;
          _error = 'No se pudo completar la animación. Tu partida se recuperó.';
        });
      }
    } finally {
      _sound.end();
      if (mounted) {
        final queued = completed ? _queuedLane : null;
        setState(() {
          _busy = false;
          _flow = null;
          _queuedLane = null;
        });
        if (queued != null) {
          unawaited(_choose(queued));
        } else {
          _resumeBelt();
        }
      }
    }
  }

  Future<void> _unlockSpace() async {
    final board = _board;
    if (_busy || board == null || !board.canUnlockSlot) return;
    setState(() {
      _busy = true;
      _watchingAd = true;
      _adMessage = null;
      _paused = false;
    });
    _motionController.stop();
    _idleBelt.stop();
    _releasePause();
    _sound.end();
    try {
      await _liveDone?.future;
      if (!mounted) return;
      setState(() => _flow = null);
      final earned =
          await (widget.watchRewarded?.call() ??
              RewardedAds.instance.showRewarded());
      if (!earned) {
        if (mounted) {
          setState(
            () => _adMessage = 'No se obtuvo la recompensa. Intenta de nuevo.',
          );
        }
        return;
      }
      final expanded = board.copy();
      if (!expanded.unlockSlot()) return;
      await PaintProgress.saveExtraSlots(
        board.puzzle.level,
        expanded.extraSlots,
      );
      if (mounted) {
        setState(() {
          _board = expanded;
          _adMessage = '¡Espacio extra desbloqueado!';
        });
        unawaited(_sound.play(PaintCue.unlock));
      }
      unawaited(HapticFeedback.lightImpact());
    } catch (_) {
      if (mounted) {
        setState(() => _adMessage = 'No se pudo guardar el espacio extra.');
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _watchingAd = false;
        });
        _sound.setForeground(true);
        if (_board?.puzzle.liveBelt == true) {
          unawaited(_runLive());
        } else {
          _resumeBelt();
        }
      }
    }
  }

  Future<void> _replace(List<int> moves, {bool upgrade = false}) async {
    if (_busy || _board == null || _board!.won) return;
    final puzzle = _board!.puzzle;
    setState(() {
      _busy = true;
      _error = null;
      _paused = false;
      _pendingLanes.clear();
      _queuedLane = null;
    });
    _motionController.stop();
    _idleBelt.stop();
    _releasePause();
    _sound.setForeground(true);
    _sound.end();
    try {
      await _liveDone?.future;
      if (!mounted) return;
      final useNewArt =
          upgrade &&
          puzzle.version < PaintPuzzle.latestVersion &&
          moves.isEmpty;
      final board = useNewArt
          ? await _generateBoard((
              puzzle.level,
              PaintPuzzle.latestVersion,
              moves,
              _board!.extraSlots,
            ))
          : PaintBoard.restore(
              puzzle,
              moves,
              extraSlots: _board!.extraSlots,
              settleLive: false,
            );
      if (useNewArt) {
        await PaintProgress.resetWithNewArt(puzzle.level);
      } else {
        await PaintProgress.save(puzzle.level, board.choices);
      }
      if (mounted) {
        setState(() {
          _board = board;
          _resetSlots(board);
          _flow = null;
        });
        _resumeBelt();
        unawaited(_sound.play(PaintCue.reset));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'No se pudo guardar. Inténtalo de nuevo.');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        if (_board?.puzzle.liveBelt == true) unawaited(_runLive());
      }
    }
  }

  Future<void> _next() async {
    if (_busy || !_savedWin) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    await _load();
  }

  Future<void> _retryWin() async {
    if (_busy || _board?.won != true) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _finish(_board!);
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo guardar el nivel.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _bucket(PaintBoard board, PaintBucket? bucket) {
    if (bucket == null) {
      return SizedBox(
        width: 40,
        height: 40,
        child: Center(
          child: Icon(
            Icons.remove_rounded,
            size: 15,
            color: Colors.brown.shade200,
          ),
        ),
      );
    }
    final color = Color(board.puzzle.palette[bucket.color]);
    return Semantics(
      label:
          'Color ${bucket.color + 1}, ${_colorLabel(color)}, ${bucket.filled} de ${bucket.capacity}',
      child: SizedBox(
        width: 40,
        height: 40,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 32,
              height: 28,
              child: CustomPaint(
                painter: SandBucketIcon(color, bucket.filled / bucket.capacity),
              ),
            ),
            Text(
              '${bucket.capacity}',
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w900,
                color: PausaColors.ink,
                height: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _lane(PaintBoard board, int i, List<int> readyLanes) {
    final lane = board.puzzle.liveBelt
        ? board.lanes[i].skip(_pendingCount(i)).toList()
        : board.lanes[i];
    final availableBoard = _busy ? _flow?.result : board;
    final enabled = board.puzzle.liveBelt
        ? _canChooseLive(i)
        : availableBoard != null &&
              !availableBoard.stuck &&
              !availableBoard.won &&
              _queuedLane == null &&
              lane.isNotEmpty;
    final queued = board.puzzle.liveBelt
        ? _pendingCount(i) > 0
        : _queuedLane == i;
    final ready = readyLanes.contains(i);
    final visible = lane.take(3).toList();
    return Expanded(
      child: Semantics(
        label: lane.isEmpty
            ? 'Cola ${i + 1} vacía'
            : 'Cola ${i + 1}. ${lane.length} cubetas.',
        child: Container(
          height: 82,
          decoration: BoxDecoration(
            color: const Color(0xffe8e9ef),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: queued
                  ? PausaColors.purple
                  : ready
                  ? const Color(0xff59a77b)
                  : const Color(0xffd8dbe5),
              width: queued || ready ? 2 : 1,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(17),
            child: Stack(
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withValues(alpha: .40),
                            const Color(0xff969db0).withValues(alpha: .25),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (visible.isEmpty)
                  const Center(
                    child: Icon(Icons.remove_rounded, color: Color(0xffa89880)),
                  ),
                for (var j = visible.length - 1; j >= 0; j--)
                  AnimatedPositioned(
                    key: ValueKey('queue-$i-${visible[j].id}'),
                    duration: const Duration(milliseconds: 185),
                    curve: Curves.easeOutCubic,
                    top: j * 24.0 + 4,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: j == 0
                          ? Semantics(
                              button: true,
                              enabled: enabled,
                              label:
                                  'Elegir ${_colorLabel(Color(board.puzzle.palette[visible[j].color]))}, capacidad ${visible[j].capacity}${ready ? ', color disponible' : ''}',
                              child: Material(
                                color: enabled
                                    ? (ready
                                          ? const Color(0xffecf8ef)
                                          : Colors.white)
                                    : const Color(0xffe9eaf0),
                                borderRadius: BorderRadius.circular(11),
                                child: InkWell(
                                  key: ValueKey('paint-lane-$i'),
                                  borderRadius: BorderRadius.circular(11),
                                  onTap: enabled ? () => _choose(i) : null,
                                  child: SizedBox(
                                    width: 46,
                                    height: 42,
                                    child: FittedBox(
                                      child: _bucket(board, visible[j]),
                                    ),
                                  ),
                                ),
                              ),
                            )
                          : ExcludeSemantics(
                              child: Opacity(
                                opacity: j == 1 ? .85 : .55,
                                child: SizedBox(
                                  width: 34,
                                  height: 33,
                                  child: FittedBox(
                                    child: _bucket(board, visible[j]),
                                  ),
                                ),
                              ),
                            ),
                    ),
                  ),
                if (lane.length > 2)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 18,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              const Color(0xffdfe2eb).withValues(alpha: 0),
                              const Color(0xffdfe2eb),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _progress(PaintBoard board, {required bool bar}) => AnimatedBuilder(
    animation: _motionController,
    builder: (_, __) {
      final flow = _flow;
      final gained = flow == null
          ? 0.0
          : flow.collectedAt(
              _motionController.value * flow.duration,
              board.puzzle.visualGrains,
            );
      final value = ((board.collected + gained) / board.puzzle.total)
          .clamp(0.0, 1.0)
          .toDouble();
      return bar
          ? LinearProgressIndicator(
              value: value,
              borderRadius: BorderRadius.circular(6),
            )
          : Text(
              '${((board.collected + gained) * 100 / board.puzzle.total).floor()}% limpio',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: PausaColors.purple,
              ),
            );
    },
  );

  @override
  Widget build(BuildContext context) {
    final board = _board;
    final readyLanes = board != null && !_busy && board.puzzle.version >= 5
        ? board.readyLanes
        : const <int>[];
    final needsRecovery =
        board != null &&
        !board.puzzle.liveBelt &&
        !_busy &&
        !board.won &&
        (board.stuck || (board.puzzle.version >= 5 && readyLanes.isEmpty));
    return Scaffold(
      backgroundColor: PausaColors.background,
      appBar: AppBar(
        title: const Text('Pintura Pop'),
        actions: [
          if (board != null && !board.won && board.puzzle.liveBelt)
            IconButton(
              key: const ValueKey('paint-pause'),
              tooltip: _paused ? 'Continuar' : 'Pausar',
              onPressed: _busy ? null : _togglePause,
              icon: Icon(
                _paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              ),
            ),
          if (board != null && !board.won)
            IconButton(
              tooltip: 'Deshacer',
              onPressed: _busy || board.choices.isEmpty
                  ? null
                  : () => _replace(
                      board.choices.take(board.choices.length - 1).toList(),
                    ),
              icon: const Icon(Icons.undo_rounded),
            ),
          if (board != null && !board.won)
            IconButton(
              key: const ValueKey('paint-restart'),
              tooltip: 'Reiniciar pintura',
              onPressed: _busy ? null : () => _replace([], upgrade: true),
              icon: const Icon(Icons.restart_alt_rounded),
            ),
        ],
      ),
      body: SafeArea(
        child: board == null
            ? Center(
                child: _error == null
                    ? const CircularProgressIndicator()
                    : FilledButton(
                        onPressed: _load,
                        child: const Text('Reintentar'),
                      ),
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 470),
                  child: LayoutBuilder(
                    builder: (_, viewport) => ListView(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Nivel ${board.puzzle.level}',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            _progress(board, bar: false),
                          ],
                        ),
                        const SizedBox(height: 4),
                        _progress(board, bar: true),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                board.puzzle.title,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Text(
                              '${board.active.length}/${board.slotCapacity} cubetas',
                              style: const TextStyle(
                                fontSize: 12,
                                color: PausaColors.muted,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _watchingAd
                              ? 'Cargando anuncio…'
                              : board.puzzle.liveBelt
                              ? (_paused
                                    ? 'En pausa'
                                    : board.won
                                    ? '¡Lienzo limpio!'
                                    : board.stuck
                                    ? 'Cinta bloqueada. Deshaz una jugada o reinicia gratis.'
                                    : 'Elige varias cubetas mientras se mueve la cinta.')
                              : _queuedLane != null
                              ? 'Siguiente cubeta preparada'
                              : _busy
                              ? 'Recogiendo arena…'
                              : board.won
                              ? '¡Lienzo limpio!'
                              : board.stuck
                              ? 'No quedan espacios libres.'
                              : board.puzzle.version >= 5
                              ? readyLanes.isEmpty
                                    ? 'No se encontró una ruta directa. Puedes recuperar gratis.'
                                    : 'Borde verde: ruta comprobada con tus espacios actuales.'
                              : 'Elige una cubeta del color del borde inferior.',
                          style: const TextStyle(fontSize: 12, height: 1.25),
                        ),
                        if (board.puzzle.version < PaintPuzzle.latestVersion &&
                            !_busy &&
                            !board.won)
                          const Padding(
                            padding: EdgeInsets.only(top: 4),
                            child: Text(
                              'Reinicia el nivel para activar las cubetas uniformes y los nuevos colores.',
                              style: TextStyle(
                                fontSize: 11,
                                color: PausaColors.muted,
                              ),
                            ),
                          ),
                        const SizedBox(height: 8),
                        LayoutBuilder(
                          builder: (_, constraints) {
                            final overhead =
                                (board.won ? 200 : 182) +
                                (board.puzzle.liveBelt && !board.puzzle.slowSand
                                    ? 34
                                    : 0) +
                                (board.puzzle.conveyor && board.canUnlockSlot
                                    ? 30
                                    : 0) +
                                (board.puzzle.version <
                                        PaintPuzzle.latestVersion
                                    ? 32
                                    : 0) +
                                (_adMessage != null || _error != null ? 36 : 0);
                            final available = (viewport.maxHeight - overhead)
                                .clamp(180.0, 570.0)
                                .toDouble();
                            final width = constraints.maxWidth
                                .clamp(0.0, available * 360 / 402)
                                .toDouble();
                            return Center(
                              child: SizedBox(
                                width: width,
                                child: SandStage(
                                  board: board,
                                  buckets: _stageBuckets,
                                  flow: _flow,
                                  animation: _motionController,
                                  idleBelt: _idleBelt,
                                  onExtraSlot: !_busy && board.canUnlockSlot
                                      ? _unlockSpace
                                      : null,
                                  watchingAd: _watchingAd,
                                ),
                              ),
                            );
                          },
                        ),
                        if (board.puzzle.conveyor && board.canUnlockSlot)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              key: const ValueKey('paint-extra-slot'),
                              onPressed: _busy ? null : _unlockSpace,
                              icon: const Icon(
                                Icons.ondemand_video_rounded,
                                size: 16,
                              ),
                              label: const Text('+1 espacio'),
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                              ),
                            ),
                          ),
                        if (board.puzzle.liveBelt && !board.puzzle.slowSand)
                          SizedBox(
                            height: 34,
                            child: Row(
                              children: [
                                const Text(
                                  'En espera: ',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: PausaColors.muted,
                                  ),
                                ),
                                if (board.parked.isEmpty)
                                  const Text(
                                    '—',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: PausaColors.muted,
                                    ),
                                  ),
                                Expanded(
                                  child: ListView(
                                    scrollDirection: Axis.horizontal,
                                    children: [
                                      for (final bucket in board.parked)
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 2,
                                          ),
                                          child: SizedBox(
                                            width: 30,
                                            height: 30,
                                            child: CustomPaint(
                                              painter: SandBucketIcon(
                                                Color(
                                                  board.puzzle.palette[bucket
                                                      .color],
                                                ),
                                                bucket.filled / bucket.capacity,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 9),
                        if (board.won && !_busy && !_liveRunning)
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: PausaStyle.panel(radius: 16),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.celebration_rounded,
                                  size: 36,
                                  color: PausaColors.purple,
                                ),
                                const Text(
                                  '¡Nivel completado!',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                if (_savedWin) ...[
                                  const Text('+25 monedas para Mi Refugio'),
                                  FilledButton(
                                    onPressed: _next,
                                    child: const Text('Siguiente pintura'),
                                  ),
                                ] else
                                  FilledButton(
                                    onPressed: _retryWin,
                                    child: const Text('Guardar recompensa'),
                                  ),
                              ],
                            ),
                          )
                        else ...[
                          const SizedBox(height: 2),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (var i = 0; i < board.lanes.length; i++) ...[
                                if (i > 0) const SizedBox(width: 5),
                                _lane(board, i, readyLanes),
                              ],
                            ],
                          ),
                          if (needsRecovery)
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    board.canUnlockSlot
                                        ? 'Recupera una jugada segura gratis o añade espacio.'
                                        : 'Recupera una jugada segura gratis.',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  key: const ValueKey('paint-safe-recovery'),
                                  onPressed: () =>
                                      _replace(board.safeCheckpoint()),
                                  child: const Text('Recuperar'),
                                ),
                              ],
                            ),
                        ],
                        if (_adMessage != null)
                          Text(
                            _adMessage!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 12),
                          ),
                        if (_error != null)
                          Text(
                            _error!,
                            style: const TextStyle(color: Colors.redAccent),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
