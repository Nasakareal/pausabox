import 'dart:async';
import '../../services/daily_play.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cat_level.dart';
import 'cat_progress.dart';
import 'cat_lives.dart';
import '../../services/rewarded_ads.dart';
import '../../pausa_theme.dart';
import '../../services/music_service.dart';
import '../../services/x_mark_sound.dart';
import '../../services/cat_place_sound.dart';
import '../../widgets/drawn_x.dart';

class CatGamePage extends StatefulWidget {
  const CatGamePage({super.key, required this.difficulty, this.rewardedAd});
  final CatDifficulty difficulty;
  final Future<bool> Function()? rewardedAd;

  @override
  State<CatGamePage> createState() => _CatGamePageState();
}

class _CatGamePageState extends State<CatGamePage> {
  static const _colors = <Color>[
    Color(0xFFFACDD6),
    Color(0xFFCAEAF7),
    Color(0xFFD0EDD0),
    Color(0xFFFFE5B2),
    Color(0xFFE1D9F9),
    Color(0xFFFFDBC9),
    Color(0xFFC4EAE4),
    Color(0xFFFFD7E9),
    Color(0xFFE4E8AE),
    Color(0xFFD6E1FB),
    Color(0xFFF3D4B9),
    Color(0xFFD4E6DA),
  ];

  late CatLevel _level;
  late List<int> _board;
  final List<List<int>> _history = [];
  int _index = 0;
  int _unlocked = 0;
  bool _loading = true;
  bool _won = false;
  int _hearts = CatLives.maximum;
  bool _rewardBusy = false;
  bool _gameOverShown = false;
  final XMarkSound _xMarkSound = XMarkSound();
  final CatPlaceSound _catPlaceSound = CatPlaceSound();
  Timer? _pendingXSound;

  void _playXAfterTap() {
    _pendingXSound?.cancel();
    _pendingXSound = Timer(const Duration(milliseconds: 370), () {
      if (mounted) unawaited(_xMarkSound.play());
    });
  }

  static const tutorialKey = 'pb_meowdoku_tutorial_v1_done';
  int _tutorialStep = -1;
  int? _guidePointer;
  int? _guideDownCell;
  int? _guideLastCell;
  DateTime? _guideFirstTap;
  bool _guideDragged = false;
  bool _guideSaving = false;
  final Set<int> _guideTrail = {};
  bool get _guiding => _tutorialStep >= 0;
  static const _guideTargets = <List<int>>[
    [0],
    [7],
    [4, 5, 6],
    [8],
    [14],
    [],
  ];
  static const _guideTitles = [
    'Una X descarta una casilla',
    'Un gato por fila, columna y color',
    'Descarta varias casillas de un trazo',
    'Los gatos no pueden tocarse',
    'Completa el tablero',
    '¡Ya sabes jugar!',
  ];
  static const _guideInstructions = [
    'El gato fijo ya ocupa esta fila. Toca una vez la casilla iluminada para marcarla con X.',
    'Cada región de color, fila y columna necesita exactamente un gato. Toca dos veces seguidas la casilla iluminada para colocar otro gato.',
    'La segunda fila ya tiene su gato. Desliza el dedo sobre las tres casillas iluminadas, de izquierda a derecha, sin levantarlo.',
    'Los gatos tampoco pueden ser vecinos en diagonal. Coloca un gato con doble toque en la casilla iluminada.',
    'Coloca el último gato con doble toque. No necesitas llenar todas las demás casillas con X para ganar.',
    'En los niveles reales tienes tres corazones. Colocar un gato incorrecto cuesta una vida; las X no. Las pistas y recuperar vidas son opcionales con anuncios.',
  ];

  void _beginTutorial() {
    _pendingXSound?.cancel();
    setState(() {
      _tutorialStep = 0;
      _guidePointer = null;
      _guideDownCell = null;
      _guideLastCell = null;
      _guideFirstTap = null;
      _guideTrail.clear();
      _guideDragged = false;
      _activePointer = null;
      _previousTapCell = null;
      _previousTapTime = null;
      _boardTouchActive = false;
      _level = const CatLevel(
        regions: [
          [0, 0, 0, 1],
          [2, 0, 1, 1],
          [2, 2, 1, 1],
          [2, 2, 3, 1],
        ],
        solution: [1, 3, 0, 2],
        fixedRows: {0},
      );
      _board = _fresh(_level);
      _history.clear();
      _won = false;
      _loading = false;
    });
  }

  void _guideAdvance() {
    _guideFirstTap = null;
    _guideTrail.clear();
    _guideDragged = false;
    _tutorialStep++;
  }

  void _guideDown(PointerDownEvent event, double side) {
    if (_guidePointer != null || _tutorialStep >= 5) return;
    final cell = _cellAt(event.localPosition, side);
    if (cell == null || !_guideTargets[_tutorialStep].contains(cell)) return;
    _guidePointer = event.pointer;
    _guideDownCell = cell;
    _guideLastCell = cell;
    _guideDragged = false;
    setState(() {
      _boardTouchActive = true;
      if (_tutorialStep == 2) _guideTrail.add(cell);
    });
  }

  void _guideMove(PointerMoveEvent event, double side) {
    if (_guidePointer != event.pointer) return;
    final cell = _cellAt(event.localPosition, side);
    if (cell != _guideDownCell) _guideDragged = true;
    if (_tutorialStep == 2 && cell != null && _guideTargets[2].contains(cell)) {
      final previous = _guideLastCell;
      setState(() {
        if (previous != null && _guideTargets[2].contains(previous)) {
          for (var i = min(previous, cell); i <= max(previous, cell); i++) {
            _guideTrail.add(i);
          }
        } else {
          _guideTrail.add(cell);
        }
      });
    }
    _guideLastCell = cell;
  }

  void _guideFinish(int pointer, {bool cancelled = false}) {
    if (_guidePointer != pointer) return;
    final cell = _guideDownCell;
    _guidePointer = null;
    _guideDownCell = null;
    _guideLastCell = null;
    setState(() {
      _boardTouchActive = false;
      if (cancelled || cell == null) {
        _guideTrail.clear();
        _guideFirstTap = null;
        return;
      }
      if (_tutorialStep == 2) {
        if (_guideDragged && _guideTrail.containsAll(_guideTargets[2])) {
          for (final target in _guideTargets[2]) {
            _board[target] = 1;
          }
          unawaited(_xMarkSound.play());
          _guideAdvance();
        } else {
          _guideTrail.clear();
        }
      } else if (!_guideDragged && _tutorialStep == 0) {
        _board[cell] = 1;
        unawaited(_xMarkSound.play());
        _guideAdvance();
      } else if (!_guideDragged && _tutorialStep < 5) {
        final now = DateTime.now();
        if (_guideFirstTap != null &&
            now.difference(_guideFirstTap!).inMilliseconds <= 350) {
          _board[cell] = 2;
          unawaited(_catPlaceSound.play());
          _guideAdvance();
        } else {
          _guideFirstTap = now;
        }
      }
    });
  }

  void _guideAccessible(int cell, int type) {
    if (!_guiding ||
        _tutorialStep >= 5 ||
        !_guideTargets[_tutorialStep].contains(cell)) {
      return;
    }
    if ((_tutorialStep == 0 || _tutorialStep == 2) && type == 1) {
      setState(() {
        _board[cell] = 1;
        if (_guideTargets[_tutorialStep].every((c) => _board[c] == 1)) {
          _guideAdvance();
        }
      });
    } else if (_tutorialStep != 0 && _tutorialStep != 2 && type == 2) {
      setState(() {
        _board[cell] = 2;
        _guideAdvance();
      });
    }
  }

  Future<void> _finishTutorial() async {
    if (_guideSaving || _tutorialStep != 5) return;
    setState(() => _guideSaving = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setBool(tutorialKey, true)) {
        throw StateError('No se guardó');
      }
      if (!mounted) return;
      final index = _index;
      setState(() {
        _tutorialStep = -1;
        _guideSaving = false;
      });
      await _switchLevel(index);
    } catch (_) {
      if (mounted) {
        setState(() => _guideSaving = false);
        _message('No se pudo guardar el tutorial. Inténtalo de nuevo.');
      }
    }
  }

  int? _activePointer;
  int? _firstCell;
  int _firstValue = 0;
  Offset? _touchStart;
  Offset? _lastTouch;
  bool _touchEdited = false;
  bool _didDrag = false;
  bool _boardTouchActive = false;
  int? _previousTapCell;
  DateTime? _previousTapTime;
  int _previousTapOriginal = 0;

  @override
  void dispose() {
    _pendingXSound?.cancel();
    unawaited(_xMarkSound.dispose());
    unawaited(_catPlaceSound.dispose());
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _restore();
  }

  List<int> _fresh(CatLevel level) {
    final board = List<int>.filled(level.size * level.size, 0);
    for (final cell in level.fixedPositions) {
      board[cell] = 2;
    }
    return board;
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    final showGuide = prefs.getBool(tutorialKey) != true;
    final unlocked = await CatProgress.unlocked(widget.difficulty);
    final level = await CatProgress.levelFor(widget.difficulty, unlocked);
    final restored = await CatProgress.load(
      widget.difficulty,
      unlocked,
      level.size * level.size,
    );
    final savedHearts = await CatProgress.loadHearts(
      widget.difficulty,
      unlocked,
    );
    if (!mounted) return;
    final board = restored ?? _fresh(level);
    for (var i = 0; i < board.length; i++) {
      if (CatLives.isMistake(level, i, board[i])) board[i] = 0;
    }
    for (final cell in level.fixedPositions) {
      board[cell] = 2;
    }
    setState(() {
      _index = unlocked;
      _unlocked = unlocked;
      _level = level;
      _board = board;
      _loading = false;
      _hearts = savedHearts;
    });
    if (showGuide) {
      _beginTutorial();
    } else if (_hearts == 0) {
      _showOutOfHearts();
    }
  }

  Set<int> get _cats => {
    for (var i = 0; i < _board.length; i++)
      if (_board[i] == 2) i,
  };

  void _mark(int cell, int type) {
    if (_loading ||
        _won ||
        _hearts == 0 ||
        _level.fixedPositions.contains(cell)) {
      return;
    }
    unawaited(DailyPlay.record());
    final next = _board[cell] == type ? 0 : type;
    if (CatLives.isMistake(_level, cell, next)) {
      _loseHeart();
      return;
    }
    setState(() {
      _history.add(List<int>.from(_board));
      if (_history.length > 80) _history.removeAt(0);
      _board[cell] = next;
    });
    _save();
    if (next == 1) unawaited(_xMarkSound.play());
    if (next == 2) {
      unawaited(_catPlaceSound.play());
      _checkWin();
    }
  }

  void _loseHeart() {
    if (!mounted || _hearts == 0 || _won) return;
    setState(() => _hearts = CatLives.afterMistake(_hearts));
    CatProgress.saveHearts(widget.difficulty, _index, _hearts);
    if (_hearts == 0) {
      _showOutOfHearts();
    } else {
      _message('¡Uy! Perdiste un corazón. Te quedan $_hearts.');
    }
  }

  Future<bool> _reward({required bool lives}) async {
    if (_rewardBusy || _won || (!lives && _hearts == 0)) return false;
    if (widget.rewardedAd == null && !RewardedAds.instance.isSupported) {
      _message('Los anuncios recompensados se prueban en Android o iPhone.');
      return false;
    }
    setState(() => _rewardBusy = true);
    bool earned = false;
    try {
      earned =
          await (widget.rewardedAd?.call() ??
              RewardedAds.instance.showRewarded());
    } catch (_) {
      earned = false;
    }
    if (!mounted) return false;
    setState(() => _rewardBusy = false);
    if (!earned) {
      _message('No se completó el anuncio o no hay anuncios disponibles.');
      return false;
    }
    if (lives) {
      setState(() => _hearts = CatLives.maximum);
      await CatProgress.saveHearts(widget.difficulty, _index, _hearts);
      if (mounted) _message('¡Recuperaste tus tres corazones!');
    } else {
      _giveHint();
    }
    return true;
  }

  void _showOutOfHearts() {
    if (_gameOverShown || !mounted || _won) return;
    _gameOverShown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || _won || _hearts > 0) {
        _gameOverShown = false;
        return;
      }
      final wantsReward = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(25),
          ),
          title: const Text('💔 Sin corazones', textAlign: TextAlign.center),
          content: const Text(
            'Puedes conservar tu avance viendo un anuncio, o '
            'reiniciar el nivel con tres corazones.',
            textAlign: TextAlign.center,
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
                _restart();
              },
              child: const Text('Reiniciar nivel'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              icon: const Icon(Icons.ondemand_video_rounded),
              label: const Text('Anuncio: +3 ❤️'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
                Navigator.of(context).pop();
              },
              child: const Text('Salir'),
            ),
          ],
        ),
      );
      _gameOverShown = false;
      if (!mounted || wantsReward != true) return;
      final earned = await _reward(lives: true);
      if (mounted && !earned && _hearts == 0) _showOutOfHearts();
    });
  }

  int? _cellAt(Offset position, double side) {
    const padding = 4.0;
    final inside = side - padding * 2;
    if (position.dx < padding ||
        position.dy < padding ||
        position.dx >= side - padding ||
        position.dy >= side - padding) {
      return null;
    }
    final col = ((position.dx - padding) * _level.size / inside).floor();
    final row = ((position.dy - padding) * _level.size / inside).floor();
    return row * _level.size + col;
  }

  void _assignDuringTouch(int cell, int value) {
    if (_loading ||
        _won ||
        _hearts == 0 ||
        _level.fixedPositions.contains(cell)) {
      return;
    }
    if (_board[cell] == value) return;
    unawaited(DailyPlay.record());
    if (value == 2 && CatLives.isMistake(_level, cell, value)) {
      _loseHeart();
      return;
    }
    if (!_touchEdited) {
      _history.add(List<int>.from(_board));
      if (_history.length > 80) _history.removeAt(0);
      _touchEdited = true;
    }
    setState(() => _board[cell] = value);
    if (value == 1) {
      if (_didDrag) {
        _pendingXSound?.cancel();
        unawaited(_xMarkSound.play());
      } else {
        _playXAfterTap();
      }
    } else if (value == 2) {
      _pendingXSound?.cancel();
      unawaited(_catPlaceSound.play());
    }
  }

  void _paintBetween(Offset from, Offset to, double side) {
    if (_loading || _won || _hearts == 0) return;
    final first = _cellAt(from, side);
    final last = _cellAt(to, side);
    if (last == null) return;
    final a = first ?? last;
    final r0 = a ~/ _level.size, c0 = a % _level.size;
    final r1 = last ~/ _level.size, c1 = last % _level.size;
    final steps = max((r1 - r0).abs(), (c1 - c0).abs());
    final changes = <int>[];
    for (var k = 0; k <= steps; k++) {
      final t = steps == 0 ? 0.0 : k / steps;
      final row = (r0 + (r1 - r0) * t).round();
      final col = (c0 + (c1 - c0) * t).round();
      final cell = row * _level.size + col;
      if (_board[cell] == 0 &&
          !_level.fixedPositions.contains(cell) &&
          !changes.contains(cell)) {
        changes.add(cell);
      }
    }
    if (changes.isEmpty) return;
    unawaited(DailyPlay.record());
    if (!_touchEdited) {
      _history.add(List<int>.from(_board));
      if (_history.length > 80) _history.removeAt(0);
      _touchEdited = true;
    }
    setState(() {
      for (final cell in changes) {
        _board[cell] = 1;
      }
    });
    _pendingXSound?.cancel();
    unawaited(_xMarkSound.play());
  }

  void _pointerDown(PointerDownEvent event, double side) {
    if (_guiding) {
      _guideDown(event, side);
      return;
    }
    if (_activePointer != null || _loading || _won || _hearts == 0) return;
    final cell = _cellAt(event.localPosition, side);
    if (cell == null) return;
    _activePointer = event.pointer;
    _firstCell = cell;
    _firstValue = _board[cell];
    _touchStart = event.localPosition;
    _lastTouch = event.localPosition;
    _touchEdited = false;
    _didDrag = false;
    setState(() => _boardTouchActive = true);

    final now = DateTime.now();
    final isDouble =
        _previousTapCell == cell &&
        _previousTapTime != null &&
        now.difference(_previousTapTime!).inMilliseconds <= 350;
    final rightClick = (event.buttons & kSecondaryMouseButton) != 0;
    if (_hearts == 0) return;
    if (isDouble || rightClick) {
      _pendingXSound?.cancel();
      final value = isDouble && _previousTapOriginal == 2 ? 0 : 2;
      _previousTapCell = null;
      _previousTapTime = null;
      _assignDuringTouch(cell, value);
      if (value == 2) _checkWin();
    } else {
      _previousTapCell = cell;
      _previousTapTime = now;
      _previousTapOriginal = _firstValue;
      _assignDuringTouch(cell, _firstValue == 1 ? 0 : 1);
    }
  }

  void _pointerMove(PointerMoveEvent event, double side) {
    if (_guiding) {
      _guideMove(event, side);
      return;
    }
    if (_won || _activePointer != event.pointer || _lastTouch == null) return;
    if (!_didDrag &&
        _touchStart != null &&
        (event.localPosition - _touchStart!).distance > 7) {
      _didDrag = true;
      _previousTapCell = null;
      _previousTapTime = null;
      if (_firstCell != null && _firstValue == 1) {
        _assignDuringTouch(_firstCell!, 1);
      } else if (_firstCell != null && _firstValue == 2) {
        _assignDuringTouch(_firstCell!, 2);
      }
    }
    if (_didDrag) {
      _paintBetween(_lastTouch!, event.localPosition, side);
    }
    _lastTouch = event.localPosition;
  }

  void _pointerFinish(int pointer, {bool cancelled = false}) {
    if (_guiding) {
      _guideFinish(pointer, cancelled: cancelled);
      return;
    }
    if (_activePointer != pointer) return;
    _activePointer = null;
    _firstCell = null;
    _touchStart = null;
    _lastTouch = null;
    if (_didDrag) {
      _previousTapCell = null;
      _previousTapTime = null;
    }
    if (_touchEdited && !_won) _save();
    _touchEdited = false;
    setState(() => _boardTouchActive = false);
  }

  void _save() {
    CatProgress.save(widget.difficulty, _index, _board);
  }

  void _undo() {
    if (_history.isEmpty || _won || _hearts == 0) return;
    setState(() => _board = _history.removeLast());
    _save();
  }

  void _restart() {
    if (_loading || _won) return;
    setState(() {
      _hearts = CatLives.maximum;
      _board = _fresh(_level);
      _history.clear();
    });
    _save();
    CatProgress.saveHearts(widget.difficulty, _index, _hearts);
  }

  Future<void> _switchLevel(int index) async {
    if (_loading || index < 0 || index > _unlocked) return;
    setState(() => _loading = true);
    final level = await CatProgress.levelFor(widget.difficulty, index);
    final restored = await CatProgress.load(
      widget.difficulty,
      index,
      level.size * level.size,
    );
    final savedHearts = await CatProgress.loadHearts(widget.difficulty, index);
    if (!mounted) return;
    final board = restored ?? _fresh(level);
    for (var i = 0; i < board.length; i++) {
      if (CatLives.isMistake(level, i, board[i])) board[i] = 0;
    }
    for (final cell in level.fixedPositions) {
      board[cell] = 2;
    }
    setState(() {
      _level = level;
      _index = index;
      _board = board;
      _history.clear();
      _won = false;
      _loading = false;
      _hearts = savedHearts;
    });
    if (_hearts == 0) _showOutOfHearts();
  }

  void _giveHint() {
    if (_won || _hearts == 0) return;
    for (final position in _level.solutionPositions) {
      if (_board[position] != 2) {
        _mark(position, 2);
        return;
      }
    }
    _message('Ya encontraste todos los gatos.');
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _checkWin() async {
    if (_won ||
        _hearts == 0 ||
        !_level.isComplete(_cats) ||
        !_cats.containsAll(_level.solutionPositions)) {
      return;
    }
    setState(() => _won = true);
    final finishedLevel = _index;
    await CatProgress.complete(widget.difficulty, finishedLevel);
    await RewardedAds.instance.showInterstitialAfterCompletion('gatos');
    if (!mounted || finishedLevel != _index) return;
    setState(
      () => _unlocked = _unlocked < finishedLevel + 1
          ? finishedLevel + 1
          : _unlocked,
    );
    final advance = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: const Column(
          children: [
            Text('🎉', style: TextStyle(fontSize: 58)),
            SizedBox(height: 8),
            Text(
              '¡Nivel completado!',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
          ],
        ),
        content: Text(
          '¡Rescataste a todos los gatos!\nNivel ${finishedLevel + 1} · ${_level.size} × ${_level.size}',
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.spaceEvenly,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Biblioteca'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Siguiente →'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (advance == true) {
      await _switchLevel(finishedLevel + 1);
    } else {
      Navigator.of(context).pop();
    }
  }

  void _levels() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(23, 5, 23, 30),
          child: SizedBox(
            height: 360,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tus niveles',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 23),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Vuelve a los retos anteriores cuando quieras.',
                  style: TextStyle(color: PausaColors.muted),
                ),
                const SizedBox(height: 17),
                Expanded(
                  child: GridView.builder(
                    itemCount: _unlocked + 1,
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 73,
                          crossAxisSpacing: 9,
                          mainAxisSpacing: 9,
                        ),
                    itemBuilder: (_, index) => InkWell(
                      onTap: () {
                        Navigator.pop(sheetContext);
                        _switchLevel(index);
                      },
                      borderRadius: BorderRadius.circular(13),
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: index == _index
                              ? PausaColors.purple
                              : index < _unlocked
                              ? PausaColors.mint
                              : PausaColors.lavender,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${index + 1}',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                color: index == _index
                                    ? Colors.white
                                    : PausaColors.ink,
                              ),
                            ),
                            if (index < _unlocked)
                              const Icon(
                                Icons.check_rounded,
                                size: 14,
                                color: Color(0xFF2B875B),
                              ),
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

  Widget _boardWidget() {
    final n = _level.size;
    return LayoutBuilder(
      builder: (context, box) {
        final side = box.maxWidth > 520 ? 520.0 : box.maxWidth;
        final unit = side / n;
        return Center(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragUpdate: (_) {},
            onHorizontalDragUpdate: (_) {},
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (event) => _pointerDown(event, side),
              onPointerMove: (event) => _pointerMove(event, side),
              onPointerUp: (event) => _pointerFinish(event.pointer),
              onPointerCancel: (event) =>
                  _pointerFinish(event.pointer, cancelled: true),
              child: Container(
                width: side,
                height: side,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1E16253C),
                      blurRadius: 22,
                      offset: Offset(0, 10),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  child: GridView.builder(
                    padding: EdgeInsets.zero,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: n * n,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: n,
                    ),
                    itemBuilder: (context, cell) {
                      final r = cell ~/ n, c = cell % n;
                      final region = _level.regionAt(cell);
                      final mark = _board[cell];
                      final fixed = _level.fixedPositions.contains(cell);
                      final target =
                          _guiding &&
                          _guideTargets[_tutorialStep].contains(cell);
                      final interactive = !fixed && (!_guiding || target);
                      final thick = BorderSide(
                        color: Colors.white,
                        width: n >= 10 ? 2.0 : 2.7,
                      );
                      final thin = const BorderSide(
                        color: Color(0x36FFFFFF),
                        width: 0.6,
                      );
                      return Semantics(
                        label:
                            'Fila ${r + 1}, columna ${c + 1}${fixed
                                ? ', gato fijo'
                                : mark == 1
                                ? ', marcada con X'
                                : mark == 2
                                ? ', gato'
                                : ''}',
                        button: interactive,
                        onTap: interactive
                            ? () {
                                if (_guiding) {
                                  _guideAccessible(cell, 1);
                                } else {
                                  _mark(cell, 1);
                                }
                              }
                            : null,
                        onLongPress: interactive
                            ? () {
                                if (_guiding) {
                                  _guideAccessible(cell, 2);
                                } else {
                                  _mark(cell, 2);
                                }
                              }
                            : null,
                        child: Container(
                          decoration: BoxDecoration(
                            color: _colors[region % _colors.length],
                            border: Border(
                              left:
                                  c == 0 || _level.regionAt(cell - 1) != region
                                  ? thick
                                  : thin,
                              right:
                                  c == n - 1 ||
                                      _level.regionAt(cell + 1) != region
                                  ? thick
                                  : thin,
                              top: r == 0 || _level.regionAt(cell - n) != region
                                  ? thick
                                  : thin,
                              bottom:
                                  r == n - 1 ||
                                      _level.regionAt(cell + n) != region
                                  ? thick
                                  : thin,
                            ),
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              if (mark == 1)
                                DrawnX(
                                  key: ValueKey('x-cell-$cell'),
                                  size: unit * 0.64,
                                ),
                              if (mark == 2)
                                Image.asset(
                                  'assets/illustrations/cat_token.png',
                                  width: unit * 0.77,
                                  height: unit * 0.77,
                                  fit: BoxFit.contain,
                                ),
                              if (_guiding && _tutorialStep < 5 && !target)
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: ColoredBox(
                                      color: Colors.black.withValues(
                                        alpha: .29,
                                      ),
                                    ),
                                  ),
                                ),
                              if (target)
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: Container(
                                      key: ValueKey('guide-target-$cell'),
                                      decoration: BoxDecoration(
                                        color: _guideTrail.contains(cell)
                                            ? const Color(0x553DBA80)
                                            : Colors.transparent,
                                        border: Border.all(
                                          color: const Color(0xFF5545CA),
                                          width: 3,
                                        ),
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                    ),
                                  ),
                                ),
                              if (fixed)
                                Positioned(
                                  right: 1,
                                  bottom: 1,
                                  child: Icon(
                                    Icons.lock_rounded,
                                    color: PausaColors.purple,
                                    size: n >= 10 ? 9 : 12,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tutorialScreen() {
    return Scaffold(
      backgroundColor: PausaColors.background,
      appBar: AppBar(title: const Text('Meowdoku · Aprende jugando')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 570),
            child: ListView(
              physics: _boardTouchActive
                  ? const NeverScrollableScrollPhysics()
                  : const ClampingScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                LinearProgressIndicator(
                  value: (_tutorialStep + 1) / 6,
                  borderRadius: BorderRadius.circular(8),
                ),
                const SizedBox(height: 12),
                Text(
                  'PRÁCTICA ${_tutorialStep + 1} / 6',
                  style: const TextStyle(
                    color: PausaColors.purple,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _guideTitles[_tutorialStep],
                  style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                    color: PausaColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _guideInstructions[_tutorialStep],
                  style: const TextStyle(fontSize: 15, height: 1.35),
                ),
                const SizedBox(height: 18),
                _boardWidget(),
                const SizedBox(height: 18),
                if (_tutorialStep == 5)
                  FilledButton.icon(
                    key: const ValueKey('guide-finish'),
                    onPressed: _guideSaving ? null : _finishTutorial,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Empezar a jugar'),
                  )
                else
                  const Text(
                    'Sigue las casillas iluminadas. Esta práctica no consume vidas ni cambia tu progreso.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: PausaColors.muted),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _action(IconData icon, String label, VoidCallback? callback) {
    return OutlinedButton.icon(
      onPressed: callback,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: PausaColors.ink,
        backgroundColor: Colors.white,
        side: const BorderSide(color: PausaColors.border),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_guiding) return _tutorialScreen();
    final cats = _cats.length;
    return Scaffold(
      backgroundColor: PausaColors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Gatos en su lugar',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
            ),
            Text(
              '${widget.difficulty.label}  ·  Nivel ${_index + 1}',
              style: const TextStyle(color: PausaColors.muted, fontSize: 12),
            ),
          ],
        ),
        actions: [
          ValueListenableBuilder<bool>(
            valueListenable: MusicService.instance.enabled,
            builder: (_, playing, __) => IconButton(
              tooltip: playing ? 'Pausar música' : 'Activar música',
              icon: Icon(
                playing ? Icons.music_note_rounded : Icons.music_off_rounded,
              ),
              onPressed: () async {
                final success = await MusicService.instance.toggle();
                if (!success) {
                  _message(
                    'Agrega tus MP3 en assets/audio/ para activar la música.',
                  );
                }
              },
            ),
          ),
          IconButton(
            tooltip: 'Cómo jugar',
            onPressed: _won || _rewardBusy || _hearts == 0
                ? null
                : _beginTutorial,
            icon: const Icon(Icons.help_outline_rounded),
          ),
          IconButton(
            icon: const Icon(Icons.apps_rounded),
            tooltip: 'Niveles',
            onPressed: _levels,
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 660),
            child: ListView(
              physics: _boardTouchActive
                  ? const NeverScrollableScrollPhysics()
                  : const ClampingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 11, 16, 32),
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
                  decoration: PausaStyle.panel(),
                  child: Row(
                    children: [
                      Container(
                        width: 43,
                        height: 43,
                        decoration: BoxDecoration(
                          color: PausaColors.lavender,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.pets_rounded,
                          color: PausaColors.purple,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_level.size} × ${_level.size}  ·  ${_level.fixedPositions.isEmpty ? 'Sin gatos precolocados' : 'Reto con gato fijo'}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 3),
                            const Text(
                              'Uno por fila, columna y color, sin tocarse.',
                              style: TextStyle(
                                color: PausaColors.muted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '$cats/${_level.size}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          color: PausaColors.purple,
                          fontSize: 24,
                          letterSpacing: -1,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.fromLTRB(13, 9, 12, 9),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: PausaColors.border),
                  ),
                  child: Row(
                    children: [
                      for (var i = 0; i < CatLives.maximum; i++)
                        Padding(
                          padding: const EdgeInsets.only(right: 5),
                          child: Icon(
                            i < _hearts
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            color: i < _hearts
                                ? const Color(0xFFEF617F)
                                : const Color(0xFFC7C7CE),
                            size: 27,
                          ),
                        ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          '$_hearts / 3 vidas',
                          style: const TextStyle(
                            color: PausaColors.ink,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _rewardBusy || _hearts == CatLives.maximum
                            ? null
                            : () => _reward(lives: true),
                        icon: const Icon(
                          Icons.ondemand_video_rounded,
                          size: 18,
                        ),
                        label: const Text('Anuncio · +3'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _boardWidget(),
                const SizedBox(height: 9),
                const Center(
                  child: Text(
                    'Toca: ×  ·  Doble toque: gato  ·  Arrastra: varias ×',
                    style: TextStyle(color: PausaColors.muted, fontSize: 11),
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 9,
                  runSpacing: 9,
                  children: [
                    _action(
                      Icons.undo_rounded,
                      'Deshacer',
                      _history.isEmpty || _won ? null : _undo,
                    ),
                    _action(
                      Icons.ondemand_video_rounded,
                      'Pista (anuncio)',
                      _won || _hearts == 0 || _rewardBusy
                          ? null
                          : () => _reward(lives: false),
                    ),
                    _action(
                      Icons.restart_alt_rounded,
                      'Reiniciar',
                      _won ? null : _restart,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Center(
                  child: Text(
                    'Tu progreso se guarda automáticamente · Offline',
                    style: TextStyle(color: PausaColors.muted, fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
