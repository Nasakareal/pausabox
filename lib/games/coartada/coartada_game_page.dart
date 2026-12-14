import 'dart:async';
import '../../services/daily_play.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../services/rewarded_ads.dart';
import 'coartada_cases.dart';
import 'coartada_progress.dart';

const _bg = Color(0xFFF5EFE7);
const _panel = Color(0xFFFFFCF7);
const _ink = Color(0xFF2B2A28);
const _softInk = Color(0xFF6F685E);
const _line = Color(0xFFD8CFC3);
const _accent = Color(0xFF181225);
const _accentLight = Color(0xFFFF8C42);

const _art = 'assets/games/coartada/';
const _avatarColors = <Color>[
  Color(0xFF917879),
  Color(0xFF689480),
  Color(0xFFB97862),
  Color(0xFF6B9CA2),
  Color(0xFFB89A69),
  Color(0xFF8776A4),
  Color(0xFF7C8DA3),
  Color(0xFFA77965),
  Color(0xFF638B83),
  Color(0xFFAF887B),
  Color(0xFF8D7C68),
];

enum _ToolMode { note, place, cross, erase }

String _objectAsset(String name) {
  return '$_art${name.replaceAll('á', 'a').replaceAll('é', 'e').replaceAll('í', 'i').replaceAll('ó', 'o').replaceAll('ú', 'u')}.png';
}

String _floorFor(String name, int index) {
  final key = name.toLowerCase();
  if (['jardín', 'invernadero', 'pradera', 'patio'].any(key.contains))
    return 'grass';
  if (key.contains('piscina')) return 'water';
  if (key.contains('muelle')) return 'wood';
  if (['cocina', 'laboratorio', 'control', 'cabina'].any(key.contains))
    return 'tile';
  if (['paseo', 'archivo', 'taller', 'bodega', 'almacén'].any(key.contains))
    return 'stone';
  if (['terraza', 'plaza', 'mirador'].any(key.contains)) return 'sand';
  if ([
    'biblioteca',
    'estudio',
    'comedor',
    'escenario',
    'redacción',
  ].any(key.contains))
    return 'wood';
  if (['salón', 'camerino', 'sala privada', 'habitación', 'dormitorio', 'camarote'].any(key.contains)) return 'carpet';
  return [
    'terracotta',
    'stone',
    'sand',
    'wood',
    'tile',
    'carpet',
    'tile',
    'wood',
  ][index % 8];
}

class CoartadaGamePage extends StatefulWidget {
  const CoartadaGamePage({super.key});

  @override
  State<CoartadaGamePage> createState() => _CoartadaGamePageState();
}

class _CoartadaGamePageState extends State<CoartadaGamePage> {
  int _completed = 0;
  Set<int> _specialCompleted = <int>{};
  final TransformationController _zoom = TransformationController();
  final ScrollController _railScroll = ScrollController();
  bool _zoomed = false;
  bool _paused = false;
  int _caseIndex = 0;
  int _selected = 1;
  bool _loading = true;
  bool _busy = false;
  bool _resolved = false;
  _ToolMode _tool = _ToolMode.place;
  List<int> _positions = <int>[];
  Set<int> _marks = <int>{};
  Map<int, Set<int>> _notes = <int, Set<int>>{};
  final List<(List<int>, Set<int>, Map<int, Set<int>>)> _undo =
      <(List<int>, Set<int>, Map<int, Set<int>>)>[];
  Future<void> _writes = Future<void>.value();
  Timer? _timer;
  int _elapsedSeconds = 0;

  CoartadaCase get _case => coartadaCaseAt(_caseIndex);
  bool get _canSubmit =>
      !_resolved && _positions.isNotEmpty && _positions.every((p) => p >= 0);
  bool get _victimUnlocked =>
      _positions.length > 1 && _positions.skip(1).every((p) => p >= 0);

  List<int> get _railOrder => <int>[
    for (var i = 1; i < _case.size; i++) i,
    if (_victimUnlocked) 0,
  ];

  int _defaultSelected([List<int>? positions]) {
    final source = positions ?? _positions;
    for (var i = 1; i < source.length; i++) {
      if (source[i] < 0) return i;
    }
    if (source.isNotEmpty && source[0] < 0) return 0;
    return source.length > 1 ? 1 : 0;
  }

  Set<int> _autoMarks([List<int>? positions]) {
    final source = positions ?? _positions;
    final cells = <int>{};
    final n = _case.size;
    for (final cell in source.where((p) => p >= 0)) {
      final row = cell ~/ n;
      final col = cell % n;
      for (var c = 0; c < n; c++) {
        final other = row * n + c;
        if (other != cell && _case.canOccupy(other) && !source.contains(other))
          cells.add(other);
      }
      for (var r = 0; r < n; r++) {
        final other = r * n + col;
        if (other != cell && _case.canOccupy(other) && !source.contains(other))
          cells.add(other);
      }
    }
    return cells;
  }

  bool _isBlockedForPlacement(int cell) =>
      _marks.contains(cell) || _autoMarks().contains(cell);

  void _normalizeAfterMutation() {
    if (!_victimUnlocked && _positions.isNotEmpty) _positions[0] = -1;
    final blocked = _autoMarks();
    _marks.removeWhere((cell) => _positions.contains(cell));
    _notes.removeWhere(
      (cell, _) =>
          blocked.contains(cell) ||
          _positions.contains(cell) ||
          _marks.contains(cell),
    );
    final placed = <int>{
      for (var i = 0; i < _positions.length; i++)
        if (_positions[i] >= 0) i,
    };
    final emptyEntries = <int>[];
    for (final entry in _notes.entries) {
      entry.value.removeWhere((person) => placed.contains(person));
      if (entry.value.isEmpty) emptyEntries.add(entry.key);
    }
    for (final cell in emptyEntries) {
      _notes.remove(cell);
    }
    if (_selected == 0 && !_victimUnlocked) {
      _selected = _defaultSelected();
    } else if (_selected < _positions.length && _positions[_selected] >= 0) {
      _selected = _defaultSelected();
    }
    if (_victimUnlocked && _selected == 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _railScroll.hasClients)
          _railScroll.jumpTo(_railScroll.position.maxScrollExtent);
      });
    }
  }

  @override
  void initState() {
    super.initState();
    unawaited(_start());
    unawaited(RewardedAds.instance.preload());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _zoom.dispose();
    _railScroll.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final completed = await CoartadaProgress.completed();
    final specials = await CoartadaProgress.specialCompleted();
    final last = await CoartadaProgress.lastCase();
    if (!mounted) return;
    setState(() {
      _completed = completed;
      _specialCompleted = specials;
    });
    final initial =
        last ??
        (completed > 0
            ? completed.clamp(0, coartadaClassicCount - 1).toInt()
            : 0);
    await _open(initial);
    final saved = await CoartadaProgress.load(initial);
    if (mounted &&
        last == null &&
        completed == 0 &&
        specials.isEmpty &&
        saved.$1.every((p) => p < 0) &&
        saved.$2.isEmpty &&
        saved.$3.isEmpty) {
      await _showRules();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_paused && !_loading && !_busy && !_resolved) {
        setState(() => _elapsedSeconds++);
      }
    });
  }

  String _timerLabel() {
    final m = (_elapsedSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_elapsedSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _open(int index) async {
    setState(() => _loading = true);
    await _writes;
    final saved = await CoartadaProgress.load(index);
    await CoartadaProgress.rememberCase(index);
    if (!mounted) return;
    _zoom.value = Matrix4.identity();
    setState(() {
      _caseIndex = index;
      _positions = saved.$1;
      _marks = saved.$2;
      _notes = saved.$3;
      _selected = _defaultSelected(saved.$1);
      _tool = _ToolMode.place;
      _busy = false;
      _resolved = false;
      _undo.clear();
      _normalizeAfterMutation();
      _elapsedSeconds = 0;
      _zoomed = false;
      _paused = false;
      _loading = false;
    });
    _startTimer();
  }

  void _save() {
    final index = _caseIndex;
    final positions = List<int>.of(_positions);
    final marks = Set<int>.of(_marks);
    final notes = <int, Set<int>>{
      for (final e in _notes.entries) e.key: Set<int>.of(e.value),
    };
    _writes = _writes
        .then((_) => CoartadaProgress.save(index, positions, marks, notes))
        .catchError((_) {
          if (mounted) _toast('No se pudo guardar la partida.');
        });
  }

  void _pushUndo() {
    _undo.add((
      List<int>.of(_positions),
      Set<int>.of(_marks),
      {for (final e in _notes.entries) e.key: Set<int>.of(e.value)},
    ));
    if (_undo.length > 100) _undo.removeAt(0);
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
    );
  }

  void _selectPerson(int i) {
    if (i == 0 && !_victimUnlocked) {
      _toast(
        'La víctima aparece hasta el final. Primero acomoda a todos los sospechosos.',
      );
      return;
    }
    setState(() {
      _selected = i;
      if (_tool == _ToolMode.erase) _tool = _ToolMode.place;
    });
  }

  void _onCellTap(int cell) {
    if (_busy || _resolved || !_case.canOccupy(cell)) return;
    final occupant = _positions.indexOf(cell);
    final blocked = _isBlockedForPlacement(cell);
    switch (_tool) {
      case _ToolMode.note:
        if (occupant >= 0 ||
            blocked ||
            (_selected == 0 && !_victimUnlocked) ||
            (_selected < _positions.length && _positions[_selected] >= 0))
          return;
        unawaited(DailyPlay.record());
        _pushUndo();
        setState(() {
          final noteSet = _notes.putIfAbsent(cell, () => <int>{});
          if (!noteSet.remove(_selected)) noteSet.add(_selected);
          if (noteSet.isEmpty) _notes.remove(cell);
          _normalizeAfterMutation();
        });
        _save();
        break;
      case _ToolMode.cross:
        if (occupant >= 0 || _autoMarks().contains(cell)) return;
        unawaited(DailyPlay.record());
        _pushUndo();
        setState(() {
          _notes.remove(cell);
          if (!_marks.remove(cell)) _marks.add(cell);
          _normalizeAfterMutation();
        });
        _save();
        break;
      case _ToolMode.erase:
        if (occupant >= 0) {
          unawaited(DailyPlay.record());
          _pushUndo();
          setState(() {
            _positions[occupant] = -1;
            _normalizeAfterMutation();
          });
          _save();
        } else if (_marks.contains(cell) || _notes.containsKey(cell)) {
          unawaited(DailyPlay.record());
          _pushUndo();
          setState(() {
            _marks.remove(cell);
            _notes.remove(cell);
            _normalizeAfterMutation();
          });
          _save();
        }
        break;
      case _ToolMode.place:
        if (occupant >= 0 && occupant != _selected) return;
        if (_marks.contains(cell) ||
            _positions.asMap().entries.any(
              (e) =>
                  e.key != _selected &&
                  e.value >= 0 &&
                  _case.sameLine(e.value, cell),
            ))
          return;
        if (_selected == 0 && !_victimUnlocked) {
          _toast('La víctima aparece hasta el final.');
          return;
        }
        if (!_case.domains[_selected].contains(cell)) {
          _toast(
            '${_case.coordinateOf(cell)} contradice la declaración de ${_case.names[_selected]}.',
          );
          return;
        }
        unawaited(DailyPlay.record());
        _pushUndo();
        setState(() {
          if (occupant == _selected) {
            _positions[_selected] = -1;
          } else {
            _positions[_selected] = cell;
            _marks.remove(cell);
            _notes.remove(cell);
          }
          _normalizeAfterMutation();
          _selected = _defaultSelected();
        });
        _save();
        if (_canSubmit) unawaited(_submit());
        break;
    }
  }

  void _undoMove() {
    if (_undo.isEmpty || _busy || _resolved) return;
    final prev = _undo.removeLast();
    setState(() {
      _positions = prev.$1;
      _marks = prev.$2;
      _notes = {for (final e in prev.$3.entries) e.key: Set<int>.of(e.value)};
      _normalizeAfterMutation();
    });
    _save();
    if (_canSubmit) unawaited(_submit());
  }

  Future<void> _showObjects() async {
    final data = _case;
    final groups = <String, List<int>>{};
    for (var i = 0; i < data.objects.length; i++) {
      groups.putIfAbsent(data.objects[i], () => <int>[]).add(data.objectCells[i]);
    }
    final names = groups.keys.toList()..sort();
    setState(() => _paused = true);
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        backgroundColor: _panel,
        builder: (ctx) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(ctx).height * .72,
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text('Objetos del nivel', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Text('Identifica cada objeto y consulta su habitación y casilla.', textAlign: TextAlign.center),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    itemCount: names.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final name = names[i];
                      final cells = groups[name]!;
                      final seat = data.isSeat(cells.first);
                      return ListTile(
                        leading: SizedBox.square(
                          dimension: 48,
                          child: Image.asset(_objectAsset(name), fit: BoxFit.contain),
                        ),
                        title: Text('${name[0].toUpperCase()}${name.substring(1)}', style: const TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text(cells.map((cell) => '${data.coordinateOf(cell)} · ${data.roomNameAtCell(cell)}').join('\n')),
                        trailing: Icon(seat ? Icons.check_circle_outline : Icons.block, color: seat ? const Color(0xFF24684C) : _softInk, semanticLabel: seat ? 'Ocupable' : 'Obstáculo'),
                      );
                    },
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('✓ Ocupable · ⊘ Obstáculo', style: TextStyle(color: _softInk, fontSize: 12)),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar')),
                ),
              ],
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _paused = false);
    }
  }

  Future<void> _showRules() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _panel,
        title: const Text('Cómo jugar'),
        scrollable: true,
        content: const Text(
          '1. Coloca primero a todos los sospechosos; la víctima se coloca hasta el final.\n\n'
          '2. Solo puede haber una persona por fila y por columna. Al colocar a alguien, su fila y su columna quedan bloqueadas.\n\n'
          '3. La víctima aparece al colocar a todos los sospechosos. Estuvo a solas con su asesino: exactamente dos personas en esa zona.\n\n'
          '4. Usa Notas para poner letras pequeñas de sospechosos posibles y Colocar para fijar la ficha grande.\n\n'
          '5. Junto a significa una casilla arriba, abajo, izquierda o derecha, dentro de la misma zona. Las paredes impiden la proximidad.\n\n'
          '6. Puedes ocupar sillas, bancos, sillones, sofás y camas. Los demás muebles bloquean su casilla. El distintivo verde identifica muebles ocupables. Mantén pulsada cualquier casilla para consultar su habitación y mobiliario.\n\n7. Si alguien era la única persona en una habitación, nadie más puede estar allí. Si era la única persona sobre un tipo de mueble, nadie más puede ocupar otro mueble de ese tipo en todo el mapa.\n\n8. El tablero se comprueba automáticamente al colocar la última ficha. El botón Objetos del nivel muestra el mobiliario y sus ubicaciones.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  Future<void> _chooseCase() async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      backgroundColor: _panel,
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * .76,
          child: ListView.builder(
            itemCount: coartadaCases.length + 1,
            itemBuilder: (_, i) {
              if (i == 0) {
                final currentInfinite =
                    _caseIndex >= coartadaInfiniteStartIndex;
                final infiniteNumber = currentInfinite
                    ? (_caseIndex - coartadaInfiniteStartIndex + 1)
                    : 1;
                final c = coartadaInfiniteCase(infiniteNumber);
                return ListTile(
                  enabled: true,
                  leading: const Icon(Icons.all_inclusive_rounded),
                  title: const Text('Modo infinito'),
                  subtitle: Text(
                    '${c.size}×${c.size} · ${c.names.length} personajes · expediente sin fin',
                  ),
                  trailing: currentInfinite
                      ? const Icon(Icons.chevron_left)
                      : null,
                  onTap: () => Navigator.pop(
                    ctx,
                    currentInfinite ? _caseIndex : coartadaInfiniteStartIndex,
                  ),
                );
              }
              final j = i - 1;
              final index = j < coartadaCases.length - coartadaClassicCount
                  ? coartadaClassicCount + j
                  : j - (coartadaCases.length - coartadaClassicCount);
              final special = index >= coartadaClassicCount;
              final unlocked = special || index <= _completed;
              final done = special
                  ? _specialCompleted.contains(index)
                  : index < _completed;
              final c = coartadaCases[index];
              return ListTile(
                enabled: unlocked,
                leading: Icon(
                  done
                      ? Icons.check_circle
                      : (unlocked ? Icons.folder_open : Icons.lock),
                ),
                title: Text(
                  special
                      ? 'Especial · ${c.title}'
                      : '${index + 1}. ${c.title}',
                ),
                subtitle: Text(
                  '${c.size}×${c.size} · ${c.names.length} personajes',
                ),
                trailing: index == _caseIndex
                    ? const Icon(Icons.chevron_left)
                    : null,
                onTap: unlocked ? () => Navigator.pop(ctx, index) : null,
              );
            },
          ),
        ),
      ),
    );
    if (picked != null && mounted) await _open(picked);
  }

  Future<void> _resetCase() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reiniciar caso'),
        content: const Text(
          'Se borrarán todas las fichas y las marcas del caso actual.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reiniciar'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    if (!_resolved) _pushUndo();
    setState(() {
      if (_resolved) _undo.clear();
      _resolved = false;
      _positions = List<int>.filled(_case.size, -1);
      _marks.clear();
      _notes.clear();
      _selected = _defaultSelected(List<int>.filled(_case.size, -1));
      _tool = _ToolMode.place;
      _elapsedSeconds = 0;
    });
    _startTimer();
    _save();
  }

  Future<void> _showHint() async {
    if (_busy || _resolved) return;
    final preview = _case.nextHint(_positions);
    if (preview == null) {
      _toast('La reconstrucción ya es correcta.');
      return;
    }
    final ads = RewardedAds.instance;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ayuda'),
        content: Text(
          ads.isPremium
              ? 'Muestra la siguiente deducción lógica y explica cómo obtenerla.'
              : 'Mira un anuncio voluntario para ver la siguiente deducción lógica y su explicación.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ads.isPremium ? 'Revelar' : 'Ver anuncio'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => _busy = true);
    var earned = false;
    try {
      earned = await ads.showRewarded();
    } catch (_) {
      earned = false;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (!earned) {
      _toast('No se pudo obtener la ayuda.');
      return;
    }
    final hint = _case.nextHint(_positions);
    if (hint == null) {
      _toast('La reconstrucción ya es correcta.');
      return;
    }
    final apply = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _panel,
        icon: const Icon(
          Icons.lightbulb_rounded,
          color: _accentLight,
          size: 34,
        ),
        title: Text('Siguiente deducción · ${_case.names[hint.person]}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _case.coordinateOf(hint.cell),
              style: const TextStyle(
                color: _accent,
                fontSize: 30,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              hint.explanation,
              style: const TextStyle(fontSize: 16, height: 1.4),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Lo haré yo'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.auto_fix_high_rounded),
            label: const Text('Aplicar deducción'),
          ),
        ],
      ),
    );
    if (apply != true || !mounted) return;
    _pushUndo();
    setState(() {
      final cell = hint.cell;
      for (var i = 0; i < _positions.length; i++) {
        if (i != hint.person &&
            _positions[i] >= 0 &&
            _case.sameLine(_positions[i], cell))
          _positions[i] = -1;
      }
      _positions[hint.person] = cell;
      _marks.remove(cell);
      _notes.remove(cell);
      _selected = hint.person;
      _normalizeAfterMutation();
    });
    _save();
    if (_canSubmit) unawaited(_submit());
  }

  Future<void> _submit() async {
    if (!_canSubmit || _busy) return;
    if (!_case.isSolved(_positions)) {
      _toast('Algo está mal colocado. Revisa las declaraciones y la habitación de la víctima.');
      return;
    }

    final finiteSpecial =
        _caseIndex >= coartadaClassicCount &&
        _caseIndex < coartadaInfiniteStartIndex;
    final isNew = _caseIndex >= coartadaInfiniteStartIndex
        ? false
        : (finiteSpecial
              ? !_specialCompleted.contains(_caseIndex)
              : _caseIndex == _completed);
    setState(() => _busy = true);
    try {
      await _writes;
      await CoartadaProgress.finish(_caseIndex);
      await RewardedAds.instance.showInterstitialAfterCompletion('coartada');
      final completed = await CoartadaProgress.completed();
      final specials = await CoartadaProgress.specialCompleted();
      if (!mounted) return;
      setState(() {
        _completed = completed;
        _specialCompleted = specials;
        _resolved = true;
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      _toast('No se pudo guardar el resultado.');
      return;
    }

    _timer?.cancel();
    final next = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _panel,
        title: const Text('Caso resuelto'),
        content: Text(
          isNew
              ? 'Todas las personas están correctamente colocadas. Ganaste 25 monedas para tu habitación.'
              : 'Todas las personas están correctamente colocadas.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cerrar'),
          ),
          if (_caseIndex >= coartadaInfiniteStartIndex ||
              _caseIndex + 1 <
                  (finiteSpecial ? coartadaCases.length : coartadaClassicCount))
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                _caseIndex >= coartadaInfiniteStartIndex
                    ? 'Siguiente expediente'
                    : 'Siguiente caso',
              ),
            ),
        ],
      ),
    );
    if (!mounted || next != true) return;
    if (_caseIndex >= coartadaInfiniteStartIndex) {
      await _open(_caseIndex + 1);
    } else if (_caseIndex + 1 <
        (finiteSpecial ? coartadaCases.length : coartadaClassicCount)) {
      await _open(_caseIndex + 1);
    }
  }

  String _clueFor(int person) =>
      person == 0 ? _case.victimStatement : _case.clues[person];

  void _toggleZoom() {
    setState(() {
      _zoomed = !_zoomed;
      _zoom.value = _zoomed
          ? (Matrix4.identity()
              ..setEntry(0, 0, 1.8)
              ..setEntry(1, 1, 1.8))
          : Matrix4.identity();
    });
  }

  Future<void> _pause() async {
    setState(() => _paused = true);
    final reset = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Investigación en pausa'),
        content: const Text('Tu progreso está guardado.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reiniciar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    setState(() => _paused = false);
    if (reset == true) await _resetCase();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: _bg,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final clue = _clueFor(_selected);
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        elevation: 0,
        foregroundColor: _ink,
        automaticallyImplyLeading: false,
        title: Text(
          _case.title,
          maxLines: 2,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
              child: Column(
                children: [
                  _TopControls(
                    timerLabel: _timerLabel(),
                    onHelp: _showRules,
                    onObjects: _busy ? null : _showObjects,
                    onUndo: _undoMove,
                    onCases: _busy ? null : _chooseCase,
                    onReset: _busy ? null : _pause,
                    onZoom: _toggleZoom,
                    zoomed: _zoomed,
                    canUndo: _undo.isNotEmpty && !_resolved && !_busy,
                  ),
                  const SizedBox(height: 12),
                  if (_case.story.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.folder_open_outlined,
                            size: 17,
                            color: _softInk,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              _case.story,
                              style: const TextStyle(
                                color: _softInk,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  SizedBox(
                    width: math.min(constraints.maxWidth - 24, 680.0),
                    height: math.min(constraints.maxWidth - 24, 680.0),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: InteractiveViewer(
                        transformationController: _zoom,
                        minScale: 1,
                        maxScale: 3,
                        child: _CoordinateBoard(
                          size: _case.size,
                          child: _MapBoard(
                            caseData: _case,
                            positions: _positions,
                            marks: _marks,
                            notes: _notes,
                            autoMarks: _autoMarks(),
                            selected: _selected,
                            onCellTap: _onCellTap,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    '✓ Verde: mueble ocupable · Los demás muebles son obstáculos',
                    style: TextStyle(fontSize: 10, color: _softInk),
                  ),
                  const SizedBox(height: 8),
                  _BottomTools(
                    tool: _tool,
                    onToolChange: (tool) {
                      setState(() => _tool = tool);
                    },
                    onHint: _showHint,
                  ),
                  const SizedBox(height: 12),
                  _CharacterRail(
                    caseData: _case,
                    selected: _selected,
                    positions: _positions,
                    victimUnlocked: _victimUnlocked,
                    order: _railOrder,
                    controller: _railScroll,
                    onSelect: _selectPerson,
                  ),
                  const SizedBox(height: 10),
                  _ClueCard(
                    name: _case.names[_selected],
                    clue: clue,
                    isVictim: _selected == 0,
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _canSubmit && !_busy ? _submit : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      child: Text(
                        _resolved ? 'Caso resuelto' : 'Comprobar solución',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TopControls extends StatelessWidget {
  const _TopControls({
    required this.timerLabel,
    required this.onHelp,
    required this.onObjects,
    required this.onUndo,
    required this.onCases,
    required this.onReset,
    required this.canUndo,
    required this.onZoom,
    required this.zoomed,
  });
  final String timerLabel;
  final VoidCallback onHelp, onUndo, onZoom;
  final VoidCallback? onObjects, onCases, onReset;
  final bool canUndo, zoomed;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final iconWidth = ((constraints.maxWidth - 80) / 7).clamp(22.0, 34.0).toDouble();
      return Row(
      children: [
        _TopIcon(
          width: iconWidth,
          icon: Icons.arrow_back_ios_new,
          label: 'Salir',
          onTap: () => Navigator.of(context).maybePop(),
        ),
        const SizedBox(width: 4),
        _TopIcon(width: iconWidth, icon: Icons.help_outline, label: 'Reglas', onTap: onHelp),
        const SizedBox(width: 4),
        Expanded(
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
                decoration: BoxDecoration(
                  color: _accent,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.circle, color: _accentLight, size: 8),
                    const SizedBox(width: 5),
                    Text(
                      timerLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        _TopIcon(
          width: iconWidth,
          icon: Icons.chair_outlined,
          label: 'Objetos del nivel',
          onTap: onObjects,
        ),
        const SizedBox(width: 4),
        _TopIcon(
          width: iconWidth,
          icon: Icons.undo_rounded,
          label: 'Deshacer',
          onTap: canUndo ? onUndo : null,
        ),
        const SizedBox(width: 4),
        _TopIcon(
          width: iconWidth,
          icon: zoomed ? Icons.zoom_out : Icons.zoom_in,
          label: 'Ampliar mapa',
          onTap: onZoom,
        ),
        const SizedBox(width: 4),
        _TopIcon(
          width: iconWidth,
          icon: Icons.folder_open_outlined,
          label: 'Casos',
          onTap: onCases,
        ),
        const SizedBox(width: 4),
        _TopIcon(width: iconWidth, icon: Icons.pause_rounded, label: 'Pausa', onTap: onReset),
      ],
      );
    });
  }
}

class _TopIcon extends StatelessWidget {
  const _TopIcon({required this.icon, required this.label, required this.width, this.onTap});
  final double width;
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Material(
      color: onTap == null ? const Color(0xFFF1ECE5) : _panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: _line),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: width,
          height: 42,
          child: Icon(
            icon,
            size: 21,
            color: onTap == null ? const Color(0xFFB2ABA0) : _ink,
          ),
        ),
      ),
    ),
  );
}

class _CoordinateBoard extends StatelessWidget {
  const _CoordinateBoard({required this.size, required this.child});
  final int size;
  final Widget child;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const gutter = 17.0;
      final tile = (box.maxWidth - gutter) / size;
      const style = TextStyle(
        fontSize: 10,
        color: _softInk,
        fontWeight: FontWeight.w800,
      );
      return Stack(
        children: [
          for (var i = 0; i < size; i++) ...[
            Positioned(
              left: gutter + i * tile,
              top: 0,
              width: tile,
              height: gutter,
              child: Center(
                child: Text(String.fromCharCode(65 + i), style: style),
              ),
            ),
            Positioned(
              left: 0,
              top: gutter + i * tile,
              width: gutter,
              height: tile,
              child: Center(child: Text('${i + 1}', style: style)),
            ),
          ],
          Positioned(
            left: gutter,
            top: gutter,
            width: box.maxWidth - gutter,
            height: box.maxWidth - gutter,
            child: child,
          ),
        ],
      );
    },
  );
}

class _MapBoard extends StatelessWidget {
  const _MapBoard({
    required this.caseData,
    required this.positions,
    required this.marks,
    required this.notes,
    required this.autoMarks,
    required this.selected,
    required this.onCellTap,
  });
  final CoartadaCase caseData;
  final List<int> positions;
  final Set<int> marks;
  final Map<int, Set<int>> notes;
  final Set<int> autoMarks;
  final int selected;
  final ValueChanged<int> onCellTap;

  int _labelCell(int room) {
    final cells = List<int>.generate(
      caseData.rooms.length,
      (i) => i,
    ).where((i) => caseData.rooms[i] == room).toList();
    final n = caseData.size;
    cells.sort((a, b) {
      int score(int cell) {
        final col = cell % n, row = cell ~/ n;
        return (!positions.contains(cell) && !notes.containsKey(cell) ? 100 : 0) +
            (!marks.contains(cell) && !autoMarks.contains(cell) ? 50 : 0) +
            (row == n - 1 || caseData.rooms[cell + n] != room ? 30 : 0) +
            (!caseData.objectCells.contains(cell) ? 20 : 0) +
            (col > 0 && caseData.rooms[cell - 1] == room ? 4 : 0) +
            (col < n - 1 && caseData.rooms[cell + 1] == room ? 4 : 0) +
            row;
      }

      return score(b).compareTo(score(a));
    });
    return cells.first;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final n = caseData.size;
      final tile = box.maxWidth / n;
      final objectMap = <int, int>{
        for (var i = 0; i < caseData.objectCells.length; i++)
          caseData.objectCells[i]: i,
      };
      final labels = <int, String>{
        for (var room = 0; room < caseData.roomNames.length; room++)
          _labelCell(room): caseData.roomNames[room],
      };
      return Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          for (var cell = 0; cell < n * n; cell++)
            Positioned(
              left: (cell % n) * tile,
              top: (cell ~/ n) * tile,
              width: tile,
              height: tile,
              child: GestureDetector(
                key: ValueKey('coartada-cell-$cell'),
                behavior: HitTestBehavior.opaque,
                onLongPress: () {
                  final object = caseData.objectAt(cell);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      duration: const Duration(seconds: 2),
                      content: Text(
                        '${caseData.roomNameAtCell(cell)} · ${object ?? 'Suelo libre'} · ${caseData.canOccupy(cell) ? 'Se puede ocupar' : 'No se puede ocupar'}',
                      ),
                    ),
                  );
                },
                onTap: () {
                  if (!caseData.canOccupy(cell) &&
                      objectMap.containsKey(cell)) {
                    final i = objectMap[cell]!;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        duration: const Duration(seconds: 1),
                        content: Text(
                          '${caseData.objects[i]} · ${caseData.roomNameAtCell(cell)} · No se puede ocupar',
                        ),
                      ),
                    );
                  } else {
                    onCellTap(cell);
                  }
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      '$_art'
                      'floor_${_floorFor(caseData.roomNameAtCell(cell), caseData.rooms[cell])}.png',
                      fit: BoxFit.fill,
                      filterQuality: FilterQuality.medium,
                    ),
                    if (objectMap.containsKey(cell))
                      _ObjectToken(
                        label: caseData.objects[objectMap[cell]!],
                        index: objectMap[cell]!,
                        size: tile,
                        seat: caseData.isSeat(cell),
                      ),
                    if (labels.containsKey(cell))
                      Positioned(
                        left: 2,
                        right: 2,
                        bottom: 2,
                        height: math.min(11.0, tile * .24),
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: const Color(0xDDF9F0D9),
                              borderRadius: BorderRadius.circular(2),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 1),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(labels[cell]!, maxLines: 1, style: TextStyle(
                                  fontSize: math.min(9.0, tile * .21),
                                  height: 1,
                                  color: _ink,
                                  fontWeight: FontWeight.w700,
                                )),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (notes.containsKey(cell) && notes[cell]!.isNotEmpty)
                      Positioned.fill(
                        child: _CellNotes(
                          key: ValueKey('coartada-notes-$cell'),
                          persons: notes[cell]!.toList()..sort(),
                          caseData: caseData,
                          size: tile,
                        ),
                      ),
                    if (marks.contains(cell) || autoMarks.contains(cell))
                      Center(
                        key: ValueKey('coartada-cross-$cell'),
                        child: _BoardCross(
                          size: tile * .74,
                          faded: autoMarks.contains(cell),
                        ),
                      ),
                    if (positions.contains(cell))
                      Align(
                        alignment: caseData.isSeat(cell)
                            ? Alignment.bottomRight
                            : Alignment.center,
                        child: _PlacedToken(
                          name: caseData.names[positions.indexOf(cell)],
                          index: positions.indexOf(cell),
                          size: tile * (caseData.isSeat(cell) ? .68 : .86),
                          selected: positions.indexOf(cell) == selected,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _WallsPainter(caseData)),
            ),
          ),
        ],
      );
    },
  );
}

class _BoardCross extends StatelessWidget {
  const _BoardCross({required this.size, required this.faded});
  final double size;
  final bool faded;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _BoardCrossPainter(faded: faded),
  );
}

class _BoardCrossPainter extends CustomPainter {
  const _BoardCrossPainter({required this.faded});
  final bool faded;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = faded ? const Color(0x70D64545) : const Color(0xFFD62828)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.shortestSide * .16).clamp(5.0, 10.0).toDouble()
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(size.width * .18, size.height * .18),
      Offset(size.width * .82, size.height * .82),
      paint,
    );
    canvas.drawLine(
      Offset(size.width * .82, size.height * .18),
      Offset(size.width * .18, size.height * .82),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _BoardCrossPainter oldDelegate) =>
      oldDelegate.faded != faded;
}

class _WallsPainter extends CustomPainter {
  const _WallsPainter(this.data);
  final CoartadaCase data;
  @override
  void paint(Canvas canvas, Size size) {
    final n = data.size, t = size.width / data.size;
    final grid = Paint()
      ..color = const Color(0x55564C3E)
      ..strokeWidth = .65;
    final shadow = Paint()
      ..color = const Color(0x50362920)
      ..strokeWidth = 4.8;
    final wall = Paint()
      ..color = const Color(0xFF43372E)
      ..strokeWidth = 3.1
      ..strokeCap = StrokeCap.square;
    final light = Paint()
      ..color = const Color(0xFFE4C9A0)
      ..strokeWidth = .75;
    void edge(Offset a, Offset b) {
      canvas.drawLine(a, b, shadow);
      canvas.drawLine(a, b, wall);
      canvas.drawLine(a, b, light);
    }

    for (var i = 1; i < n; i++) {
      canvas.drawLine(Offset(i * t, 0), Offset(i * t, size.height), grid);
      canvas.drawLine(Offset(0, i * t), Offset(size.width, i * t), grid);
    }
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        final cell = r * n + c;
        if (c > 0 && data.rooms[cell] != data.rooms[cell - 1])
          edge(Offset(c * t, r * t), Offset(c * t, (r + 1) * t));
        if (r > 0 && data.rooms[cell] != data.rooms[cell - n])
          edge(Offset(c * t, r * t), Offset((c + 1) * t, r * t));
      }
    }
    canvas.drawRect(
      Rect.fromLTWH(1.5, 1.5, size.width - 3, size.height - 3),
      Paint()
        ..color = const Color(0xFF43372E)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(covariant _WallsPainter oldDelegate) =>
      oldDelegate.data != data;
}

class _ObjectToken extends StatelessWidget {
  const _ObjectToken({
    required this.label,
    required this.index,
    required this.size,
    required this.seat,
  });
  final String label;
  final int index;
  final double size;
  final bool seat;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.all(size * .055),
    child: Stack(
      children: [
        Positioned(
          left: size * .12,
          right: size * .12,
          bottom: size * .10,
          height: size * .17,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0x30000000),
              borderRadius: BorderRadius.circular(30),
            ),
          ),
        ),
        Positioned.fill(
          child: Image.asset(
            _objectAsset(label),
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          ),
        ),
        if (seat)
          Positioned(
            top: 1,
            left: 1,
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: size * .07,
                vertical: size * .03,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF24684C),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '✓',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: math.max(7.0, math.min(10.0, size * .16)),
                  height: 1,
                  color: Colors.white,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _AvatarToken extends StatelessWidget {
  const _AvatarToken({
    required this.name,
    required this.index,
    required this.size,
    required this.selected,
    required this.isVictim,
  });
  final String name;
  final int index;
  final double size;
  final bool selected, isVictim;
  @override
  Widget build(BuildContext context) => Semantics(
    label: name,
    child: Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * .04),
      decoration: BoxDecoration(
        color: _avatarColors[index % _avatarColors.length],
        borderRadius: BorderRadius.circular(size * .19),
        border: Border.all(
          color: selected ? _accentLight : const Color(0xFFF7F0DF),
          width: selected ? 2.5 : 1.3,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x38000000),
            offset: Offset(0, 2),
            blurRadius: 3,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * .12),
        child: _PortraitSprite(index: index),
      ),
    ),
  );
}

class _PortraitSprite extends StatelessWidget {
  const _PortraitSprite({required this.index});
  final int index;

  @override
  Widget build(BuildContext context) => Image.asset(
    '${_art}person_${index.clamp(0, 10)}.png',
    fit: BoxFit.contain,
    filterQuality: FilterQuality.high,
  );
}

class _PlacedToken extends StatelessWidget {
  const _PlacedToken({
    required this.name,
    required this.index,
    required this.size,
    required this.selected,
  });
  final String name;
  final int index;
  final double size;
  final bool selected;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        _AvatarToken(
          name: name,
          index: index,
          size: size,
          selected: selected,
          isVictim: index == 0,
        ),
        Positioned(
          bottom: 0,
          left: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: _accent,
              borderRadius: BorderRadius.circular(3),
            ),
            child: Text(
              name.substring(0, 1).toUpperCase(),
              style: TextStyle(
                fontSize: size * .35,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                height: 1.15,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _CellNotes extends StatelessWidget {
  const _CellNotes({
    super.key,
    required this.persons,
    required this.caseData,
    required this.size,
  });

  final List<int> persons;
  final CoartadaCase caseData;
  final double size;

  @override
  Widget build(BuildContext context) {
    final labels = persons
        .map((i) => caseData.names[i].trim().substring(0, 1).toUpperCase())
        .toList();
    return Padding(
      padding: EdgeInsets.all(size * .06),
      child: Align(
        alignment: Alignment.topLeft,
        child: Wrap(
          spacing: size * .03,
          runSpacing: size * .02,
          children: [
            for (final label in labels)
              Container(
                width: size * .22,
                height: size * .22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xEAF9F0D9),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: const Color(0x665A483C)),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: size * .12,
                    fontWeight: FontWeight.w900,
                    color: _softInk,
                    height: 1,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BottomTools extends StatelessWidget {
  const _BottomTools({
    required this.tool,
    required this.onToolChange,
    required this.onHint,
  });

  final _ToolMode tool;
  final ValueChanged<_ToolMode> onToolChange;
  final VoidCallback onHint;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _ToolButton(
            label: 'Notas',
            icon: Icons.edit_outlined,
            active: tool == _ToolMode.note,
            onTap: () => onToolChange(_ToolMode.note),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _ToolButton(
            label: 'Cruces',
            icon: Icons.close_rounded,
            active: tool == _ToolMode.cross,
            onTap: () => onToolChange(_ToolMode.cross),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _ToolButton(
            label: 'Colocar',
            icon: Icons.check_rounded,
            active: tool == _ToolMode.place,
            onTap: () => onToolChange(_ToolMode.place),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _ToolButton(
            label: 'Borrar',
            icon: Icons.cleaning_services_outlined,
            active: tool == _ToolMode.erase,
            onTap: () => onToolChange(_ToolMode.erase),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _ToolButton(
            label: 'Ayuda',
            icon: Icons.lightbulb_outline,
            active: false,
            onTap: onHint,
            badge: true,
          ),
        ),
      ],
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
    this.badge = false,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;
  final bool badge;

  @override
  Widget build(BuildContext context) {
    final bgColor = active ? _accent : _panel;
    final fgColor = active ? Colors.white : _ink;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Ink(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: active ? _accent : _line),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: fgColor, size: 23),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: TextStyle(
                      color: fgColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (badge)
          Positioned(
            right: -4,
            top: -4,
            child: Container(
              width: 18,
              height: 18,
              decoration: const BoxDecoration(
                color: Color(0xFFFF7A1A),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.card_giftcard,
                color: Colors.white,
                size: 11,
              ),
            ),
          ),
      ],
    );
  }
}

class _CharacterRail extends StatelessWidget {
  const _CharacterRail({
    required this.caseData,
    required this.selected,
    required this.positions,
    required this.victimUnlocked,
    required this.order,
    required this.controller,
    required this.onSelect,
  });

  final CoartadaCase caseData;
  final int selected;
  final List<int> positions;
  final bool victimUnlocked;
  final List<int> order;
  final ScrollController controller;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _line),
      ),
      child: SizedBox(
        height: 122,
        child: ListView.separated(
          controller: controller,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          scrollDirection: Axis.horizontal,
          itemCount: order.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (_, listIndex) {
            final i = order[listIndex];
            final placed = positions[i] >= 0;
            final locked = i == 0 && !victimUnlocked;
            return InkWell(
              onTap: locked ? null : () => onSelect(i),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                width: 82,
                padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
                decoration: BoxDecoration(
                  color: locked
                      ? const Color(0xFFF1EEE8)
                      : (i == selected
                            ? const Color(0xFFFFF4E8)
                            : Colors.white),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: i == selected ? const Color(0xFFE08A2D) : _line,
                    width: i == selected ? 2 : 1,
                  ),
                ),
                child: Column(
                  children: [
                    Stack(
                      children: [
                        _AvatarToken(
                          name: caseData.names[i],
                          index: i,
                          size: 52,
                          selected: i == selected,
                          isVictim: i == 0,
                        ),
                        if (locked)
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                color: const Color(0x99FFFFFF),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Center(
                                child: Icon(
                                  Icons.lock_outline,
                                  size: 18,
                                  color: _softInk,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      caseData.names[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      locked ? 'Final' : (placed ? 'Colocado' : 'Pendiente'),
                      style: TextStyle(
                        fontSize: 10,
                        color: placed ? const Color(0xFF2A9D8F) : _softInk,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ClueCard extends StatelessWidget {
  const _ClueCard({
    required this.name,
    required this.clue,
    required this.isVictim,
  });

  final String name;
  final String clue;
  final bool isVictim;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isVictim ? 'Declaración de la víctima' : 'Pista de $name',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: isVictim ? const Color(0xFFC8553D) : _softInk,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            clue,
            style: const TextStyle(fontSize: 16, height: 1.35, color: _ink),
          ),
        ],
      ),
    );
  }
}
