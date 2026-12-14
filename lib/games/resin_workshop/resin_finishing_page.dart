import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'resin_art.dart';
import 'resin_model.dart';
import 'resin_finish_model.dart';
import 'resin_cure_page.dart';

class ResinFinishingPage extends StatefulWidget {
  const ResinFinishingPage({
    super.key,
    required this.board,
    required this.play,
    this.rewardedAd,
    this.onGrade,
    this.cureOverride,
  });
  final ResinBoard board;
  final Future<void> Function(String) play;
  final Future<bool> Function()? rewardedAd;
  final void Function(int stars, int assisted)? onGrade;
  final Future<int?> Function()? cureOverride;
  @override
  State<ResinFinishingPage> createState() => _ResinFinishingPageState();
}

class _ResinFinishingPageState extends State<ResinFinishingPage> {
  late ResinFinishWork _work = ResinFinishWork(
    widget.board.design.level,
    widget.board.design.chambers,
  );
  Offset? _position;
  Offset? _previous;
  bool _busy = false, _cancelled = false, _accessible = false;
  static const _gold = Color(0xffffd591);
  static const _background = Color(0xff171a24);
  static const _titles = [
    '',
    'Burbujas atrapadas',
    'Desmolde de precisión',
    'Pulido a mano',
  ];
  static const _instructions = [
    '',
    'Localiza y toca cada burbuja. Desliza el soplete para limpiar varias en un movimiento.',
    'Sigue el punto dorado alrededor del borde. La silicona se libera progresivamente.',
    'Desliza el paño sobre cada zona opaca hasta que el brillo sea uniforme.',
  ];
  static const _tools = [
    '',
    'Cámara de vacío',
    'Molde flexible',
    'Pulidora eléctrica',
  ];

  void _contact(Offset local, Size size, {bool tap = false}) {
    if (_busy || _work.done || size.width <= 0 || size.height <= 0) return;
    final point = Offset(
      local.dx * ResinArt.width / size.width,
      local.dy * ResinArt.height / size.height,
    );
    final origin = _previous ?? point;
    final delta = point - origin;
    final steps = (delta.distance / 7).ceil().clamp(1, 60).toInt();
    var work = _work;
    for (var i = 0; i <= steps; i++) {
      final sample = origin + delta * (i / steps);
      final candidates = work.tasks
          .where((t) => work.canTreat(t.index))
          .toList();
      candidates.sort(
        (a, b) => (ResinArt.taskPoint(widget.board.design, a) - sample).distance
            .compareTo(
              (ResinArt.taskPoint(widget.board.design, b) - sample).distance,
            ),
      );
      if (candidates.isNotEmpty &&
          (ResinArt.taskPoint(widget.board.design, candidates.first) - sample)
                  .distance <=
              (work.stage == 1
                  ? 14
                  : work.stage == 2
                  ? 17
                  : 22)) {
        work = work.treat(candidates.first.index);
      }
    }
    final hit = work.completed.length > _work.completed.length;
    if (tap && !hit && ResinArt.hit(local, size, widget.board.design) != null) {
      work = work.miss();
    }
    setState(() {
      _work = work;
      _position = point;
      _previous = point;
    });
    if (hit) {
      unawaited(HapticFeedback.selectionClick());
      unawaited(
        widget.play(
          _work.stage == 1
              ? 'resin_bubble'
              : _work.stage == 2
              ? 'resin_peel'
              : 'resin_polish',
        ),
      );
    }
  }

  void _clearPointer() {
    if (mounted) {
      setState(() {
        _position = null;
        _previous = null;
      });
    }
  }

  void _accessibleNext() {
    if (_busy || _work.done) return;
    final task = _work.tasks.firstWhere((t) => t.index == _work.next);
    setState(() {
      _work = _work.treat(task.index);
      _position = ResinArt.taskPoint(widget.board.design, task);
    });
    unawaited(HapticFeedback.selectionClick());
    unawaited(
      widget.play(
        _work.stage == 1
            ? 'resin_bubble'
            : _work.stage == 2
            ? 'resin_peel'
            : 'resin_polish',
      ),
    );
  }

  Future<void> _assist() async {
    if (_busy || _work.done || widget.rewardedAd == null) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_tools[_work.stage]),
        content: const Text(
          'Mira un anuncio opcional para completar las tareas restantes de esta etapa. No perderás tu avance si lo cancelas.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Continuar a mano'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ver anuncio'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted || _busy) return;
    setState(() => _busy = true);
    try {
      final granted = await widget.rewardedAd!();
      if (!mounted) return;
      setState(() {
        _cancelled = !granted;
        if (granted) _work = _work.assist();
      });
      if (granted) unawaited(widget.play('resin_release'));
    } catch (_) {
      if (mounted) setState(() => _cancelled = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _advance() async {
    if (!_work.done || _busy) return;
    if (_work.stage == 3) {
      widget.onGrade?.call(_work.stars, _work.assisted);
      Navigator.pop(context, true);
      return;
    }
    if (_work.stage == 1) {
      setState(() => _busy = true);
      int? result;
      try {
        result = widget.cureOverride == null
            ? await Navigator.of(context).push<int>(
                MaterialPageRoute(
                  builder: (_) =>
                      ResinCurePage(board: widget.board, play: widget.play),
                ),
              )
            : await widget.cureOverride!();
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      if (!mounted || result == null) return;
      _work = _work.miss(result);
    }
    unawaited(widget.play('resin_release'));
    setState(() {
      _work = _work.advance();
      _position = null;
      _previous = null;
      _cancelled = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final count = _work.tasks.length;
    final stage = _work.stage;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        backgroundColor: _background,
        appBar: AppBar(
          backgroundColor: _background,
          foregroundColor: Colors.white,
          title: const Text('Acabado artesanal'),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 22),
                children: [
                  Row(
                    children: [
                      for (var i = 1; i <= 3; i++)
                        Expanded(
                          child: Container(
                            height: 5,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              color: i <= stage ? _gold : Colors.white12,
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'ACABADO  0$stage / 03',
                          style: const TextStyle(
                            color: _gold,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 2,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      for (var i = 0; i < 3; i++)
                        Icon(
                          i < _work.stars
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          color: _gold,
                          size: 20,
                        ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _titles[stage],
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 27,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _instructions[stage],
                    style: const TextStyle(
                      color: Color(0xffb8bdcb),
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 390),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: LayoutBuilder(
                          builder: (context, box) {
                            final size = Size(box.maxWidth, box.maxHeight);
                            return GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapUp: (d) {
                                _contact(d.localPosition, size, tap: true);
                                _clearPointer();
                              },
                              onPanStart: (d) =>
                                  _contact(d.localPosition, size),
                              onPanUpdate: (d) =>
                                  _contact(d.localPosition, size),
                              onPanEnd: (_) => _clearPointer(),
                              onPanCancel: _clearPointer,
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  painter: ResinArt(
                                    board: widget.board,
                                    toolStage: stage,
                                    finishWork: _work,
                                    toolPosition: _position,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${_work.completed.length} / $count tareas',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Text(
                        _work.done
                            ? 'LISTO'
                            : stage == 1
                            ? 'AL VACÍO'
                            : stage == 2
                            ? 'BORDE'
                            : 'BRILLO',
                        style: const TextStyle(
                          color: _gold,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: _work.completed.length / count,
                      color: _gold,
                      backgroundColor: Colors.white12,
                      minHeight: 7,
                    ),
                  ),
                  const SizedBox(height: 13),
                  if (widget.rewardedAd != null && !_work.done)
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _assist,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _gold,
                        side: const BorderSide(color: Color(0xff9d825c)),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      icon: const Icon(Icons.play_circle_outline_rounded),
                      label: Text(
                        _busy
                            ? 'Preparando anuncio…'
                            : '${_tools[stage]} · completar etapa',
                      ),
                    ),
                  if (_cancelled)
                    const Padding(
                      padding: EdgeInsets.all(6),
                      child: Text(
                        'No se completó el anuncio. Puedes seguir a mano.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ),
                  if (!_work.done && _accessible)
                    Align(
                      alignment: Alignment.center,
                      child: TextButton(
                        onPressed: _busy ? null : _accessibleNext,
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white60,
                        ),
                        child: const Text('Tratar siguiente punto'),
                      ),
                    ),
                  if (!_work.done)
                    Align(
                      alignment: Alignment.center,
                      child: TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() => _accessible = !_accessible),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white38,
                        ),
                        child: Text(
                          _accessible
                              ? 'Ocultar modo accesible'
                              : 'Modo accesible',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    ),
                  const SizedBox(height: 7),
                  FilledButton.icon(
                    onPressed: _work.done && !_busy ? _advance : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: _gold,
                      foregroundColor: _background,
                      disabledBackgroundColor: Colors.white12,
                      disabledForegroundColor: Colors.white54,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                    ),
                    icon: Icon(
                      stage == 3
                          ? Icons.auto_awesome_rounded
                          : Icons.arrow_forward_rounded,
                    ),
                    label: Text(
                      stage == 3
                          ? 'ENTREGAR PIEZA'
                          : stage == 1
                          ? 'CURAR RESINA'
                          : 'PULIR PIEZA',
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Las herramientas son opcionales. Puedes terminar todos los encargos gratis.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white54, fontSize: 12),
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
