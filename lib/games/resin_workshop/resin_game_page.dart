import 'dart:async';
import '../../services/daily_play.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/game_audio_context.dart';
import '../../services/rewarded_ads.dart';
import 'resin_art.dart';
import 'resin_model.dart';
import 'resin_progress.dart';
import 'resin_finishing_page.dart';

const _ink = Color(0xff171a24);
const _panel = Color(0xff272b38);
const _mint = Color(0xffffd591);
const _muted = Color(0xffb9bfcc);

class ResinGamePage extends StatefulWidget {
  const ResinGamePage({super.key, this.rewardedAd});
  final Future<bool> Function()? rewardedAd;

  @override
  State<ResinGamePage> createState() => _ResinGamePageState();
}

class _ResinGamePageState extends State<ResinGamePage>
    with SingleTickerProviderStateMixin {
  ResinBoard? _board;
  late final AnimationController _animation;
  final AudioPlayer _audio = AudioPlayer();
  ResinMove? _pouring;
  int _selected = 0, _hintsUsed = 0, _errors = 0;
  bool get _adsSupported =>
      widget.rewardedAd != null || RewardedAds.instance.isSupported;
  Future<bool> _ad() =>
      (widget.rewardedAd ?? RewardedAds.instance.showRewarded)();
  ResinPalette get _paletteColors => resinPalette(_board?.design.level ?? 1);
  int? _highlight;
  bool _busy = false, _loadFailed = false, _sound = true, _showQuickPlan = true;
  String? _status;

  @override
  void initState() {
    super.initState();
    _animation = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
    );
    unawaited(_initializeAudio());
    unawaited(_load());
    unawaited(RewardedAds.instance.preload());
  }

  Future<void> _initializeAudio() async {
    try {
      await _audio.setAudioContext(GameAudioContext.effects);
    } catch (_) {}
  }

  Future<void> _play(String file) async {
    if (!_sound || !mounted) {
      return;
    }
    try {
      await _audio.play(AssetSource('audio/$file.wav'), volume: .42);
    } catch (_) {}
  }

  Future<void> _load() async {
    try {
      final board = await ResinProgress.load();
      await ResinTextures.load();
      final hints = await ResinProgress.hintsUsed();
      final errors = await ResinProgress.errors();
      if (!mounted) {
        return;
      }
      setState(() {
        _board = board;
        _hintsUsed = hints;
        _errors = errors;
        _showQuickPlan = board.design.level <= 4;
        _loadFailed = false;
        final i = board.remaining.indexWhere((n) => n > 0);
        _selected = i < 0 ? 0 : i;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _loadFailed = true);
      }
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    unawaited(_audio.dispose());
    super.dispose();
  }

  void _message(String text) {
    if (mounted) {
      setState(() => _status = text);
    }
  }

  Future<void> _pour(int chamber, {int? pigmentOverride}) async {
    final board = _board;
    if (board == null || _busy) {
      return;
    }
    final pigment = pigmentOverride ?? _selected;
    if (chamber < 0 || chamber >= board.design.chambers) {
      return;
    }
    if (!board.canPour(chamber, pigment)) {
      _message(
        board.contents(chamber).length >= board.design.capacity
            ? 'Esa cámara ya está llena.'
            : 'Elige un pigmento con dosis disponibles.',
      );
      unawaited(_play('paint_blocked'));
      return;
    }
    final next = board.pour(chamber, pigment);
    unawaited(DailyPlay.record());
    setState(() {
      _busy = true;
      _selected = pigment;
      _highlight = null;
      _pouring = ResinMove(chamber, pigment);
      _status = null;
    });
    unawaited(_play('resin_pour'));
    try {
      await _animation.forward(from: 0).orCancel;
      final l = (next.contents(chamber).length - 1) ~/ board.design.doses;
      final wrong = !next.layerCompatible(chamber, l);
      final newError = wrong && board.layerCompatible(chamber, l);
      await ResinProgress.save(next, error: newError);
      if (!mounted) {
        return;
      }
      final layerFull = next.layer(chamber, l).length == board.design.doses;
      setState(() {
        _board = next;
        _pouring = null;
        if (newError) {
          _errors++;
        }
        _status = next.full
            ? '¡Molde lleno! Revisa la receta antes del acabado.'
            : wrong && (_showQuickPlan || board.design.level <= 4)
            ? 'El sector ${chamber + 1} no coincide. Puedes deshacer el vertido.'
            : null;
        if (next.remaining[_selected] == 0) {
          final available = next.remaining.indexWhere((n) => n > 0);
          if (available >= 0) {
            _selected = available;
          }
        }
      });
      if (layerFull &&
          next.layerCorrect(chamber, l) &&
          (_showQuickPlan || board.design.level <= 4)) {
        unawaited(HapticFeedback.selectionClick());
      }
    } catch (_) {
      _message('No se pudo guardar. El vertido no se aplicó.');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _pouring = null;
        });
      }
    }
  }

  Future<void> _replace(
    ResinBoard next, {
    String? status,
    bool resetErrors = false,
  }) async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      await ResinProgress.save(next, resetErrors: resetErrors);
      if (mounted) {
        setState(() {
          _board = next;
          if (resetErrors) {
            _errors = 0;
          }
          _status = status;
          _highlight = null;
          if (next.remaining[_selected] == 0) {
            final i = next.remaining.indexWhere((n) => n > 0);
            if (i >= 0) {
              _selected = i;
            }
          }
        });
      }
    } catch (_) {
      _message('No se pudo guardar el cambio. Intenta otra vez.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _restart() async {
    final board = _board;
    if (board == null || _busy || board.moves.isEmpty) {
      return;
    }
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Vaciar el molde?'),
        content: const Text('Recuperarás todos los pigmentos de este encargo.'),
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
    if (yes == true && mounted) {
      await _replace(
        ResinBoard(board.design),
        status: 'Molde limpio.',
        resetErrors: true,
      );
    }
  }

  Future<void> _tools() async {
    final board = _board;
    if (_busy || board == null || !_adsSupported || board.solved) {
      return;
    }
    final auto = board.autoDose(6);
    final count = auto.moves.length - board.moves.length;
    final chamber = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: _panel,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Herramientas del taller',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Cada herramienta requiere un anuncio recompensado. Puedes resolver la pieza a mano sin usar ninguna.',
                style: TextStyle(color: _muted, fontSize: 13),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                enabled: count > 0,
                leading: const Icon(
                  Icons.precision_manufacturing_rounded,
                  color: _mint,
                ),
                title: const Text(
                  'Dosificador automático',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                subtitle: Text(
                  count > 0
                      ? 'Aplica $count dosis correctas de la receta.'
                      : 'Corrige primero los pigmentos incompatibles.',
                  style: const TextStyle(color: _muted),
                ),
                trailing: const Icon(Icons.play_circle_outline, color: _mint),
                onTap: count > 0 ? () => Navigator.pop(ctx, -1) : null,
              ),
              const Divider(color: Colors.white12),
              const Text(
                'Recuperar una zona',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Text(
                'Vacía un sector y devuelve todas sus dosis.',
                style: TextStyle(color: _muted, fontSize: 12),
              ),
              const SizedBox(height: 9),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (var c = 0; c < board.design.chambers; c++)
                    if (board.contents(c).isNotEmpty)
                      OutlinedButton(
                        onPressed: () => Navigator.pop(ctx, c),
                        style: OutlinedButton.styleFrom(foregroundColor: _mint),
                        child: Text('Zona ${c + 1}'),
                      ),
                ],
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text(
                  'Seguir sin anuncios',
                  style: TextStyle(color: _muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (chamber == null || !mounted || _busy) {
      return;
    }
    setState(() {
      _busy = true;
      _status = 'Preparando anuncio…';
    });
    try {
      if (!await _ad()) {
        _message('Anuncio no completado. Tu pieza sigue intacta.');
        return;
      }
      if (!mounted) {
        return;
      }
      final next = chamber == -1 ? auto : board.repair(chamber);
      await ResinProgress.save(next);
      if (mounted) {
        setState(() {
          _board = next;
          _highlight = null;
          _status = chamber == -1
              ? 'Dosificador: $count dosis aplicadas.'
              : 'Zona ${chamber + 1} recuperada.';
          if (next.remaining[_selected] == 0) {
            final i = next.remaining.indexWhere((n) => n > 0);
            if (i >= 0) {
              _selected = i;
            }
          }
        });
      }
      unawaited(_play('resin_release'));
    } catch (_) {
      _message('No se pudo aplicar la herramienta.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _finish() async {
    final board = _board;
    if (_busy || board == null || !board.full) {
      return;
    }
    if (!board.solved) {
      _message(
        'Hay ${board.design.chambers * board.design.layers - board.correctLayers} capas incorrectas. Revisa la receta, deshaz o recupera una zona.',
      );
      unawaited(_play('paint_blocked'));
      return;
    }
    setState(() => _busy = true);
    try {
      var stars = 3;
      var assisted = 0;
      final finished = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => ResinFinishingPage(
            board: board,
            play: _play,
            rewardedAd: _adsSupported ? _ad : null,
            onGrade: (grade, tools) {
              stars = grade;
              assisted = tools;
            },
          ),
        ),
      );
      if (!mounted || finished != true) {
        return;
      }
      stars =
          (stars -
                  (_errors >= 6
                      ? 2
                      : _errors >= 3
                      ? 1
                      : 0))
              .clamp(1, 3)
              .toInt();
      final next = await ResinProgress.complete(board, stars: stars);
      await RewardedAds.instance.showInterstitialAfterCompletion(
        'taller_resina',
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _board = next;
        _selected = 0;
        _highlight = null;
        _status = null;
        _errors = 0;
        _hintsUsed = 0;
        _showQuickPlan = next.design.level <= 4;
      });
      unawaited(_play('resin_release'));
      unawaited(HapticFeedback.mediumImpact());
      await _victory(board, stars, assisted);
    } catch (_) {
      _message('No se pudo completar la entrega. Revisa tu progreso.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _victory(ResinBoard board, int stars, int assisted) async {
    final gift = switch (board.design.level) {
      1 => 'Posavasos Aurora',
      2 => 'Corazón Coral',
      3 => 'Escultura Prisma',
      4 => 'Concha Nácar',
      _ => null,
    };
    var available =
        _adsSupported && await ResinProgress.bonusAvailable(board.design.level);
    if (!mounted) {
      return;
    }
    var claiming = false, claimed = false;
    String? notice;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => PopScope(
          canPop: !claiming,
          child: Dialog(
            backgroundColor: _panel,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    stars == 3 ? 'CALIDAD DE EXPOSICIÓN' : 'ENCARGO ENTREGADO',
                    style: const TextStyle(
                      color: _mint,
                      letterSpacing: 1.6,
                      fontWeight: FontWeight.w900,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    resinPalette(board.design.level).title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 23,
                    ),
                  ),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: .76, end: 1),
                    duration: const Duration(milliseconds: 620),
                    curve: Curves.easeOutBack,
                    builder: (_, value, child) =>
                        Transform.scale(scale: value, child: child),
                    child: AspectRatio(
                      aspectRatio: 1.15,
                      child: CustomPaint(
                        painter: ResinArt(board: board, polished: true),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < 3; i++)
                        Icon(
                          i < stars
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          color: _mint,
                          size: 34,
                        ),
                    ],
                  ),
                  Text(
                    assisted > 0
                        ? 'Acabado con $assisted herramienta(s)'
                        : 'Acabado artesanal',
                    style: const TextStyle(color: _muted, fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    claimed
                        ? '+50 monedas para tu habitación'
                        : '+25 monedas para tu habitación',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (gift != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        'Nueva decoración: $gift',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: _mint),
                      ),
                    ),
                  const SizedBox(height: 14),
                  if (available)
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: claiming
                            ? null
                            : () async {
                                update(() {
                                  claiming = true;
                                  notice = null;
                                });
                                try {
                                  final earned = await _ad();
                                  if (!earned) {
                                    if (ctx.mounted) {
                                      update(
                                        () => notice =
                                            'Anuncio no completado. Conservas tus 25 monedas.',
                                      );
                                    }
                                    return;
                                  }
                                  final granted =
                                      await ResinProgress.claimBonus(
                                        board.design.level,
                                      );
                                  if (ctx.mounted) {
                                    update(() {
                                      available = false;
                                      claimed = granted;
                                      notice = granted
                                          ? 'Bono guardado. Se sumará al entrar a tu habitación.'
                                          : 'El bono ya no está disponible.';
                                    });
                                  }
                                } catch (_) {
                                  if (ctx.mounted) {
                                    update(
                                      () => notice =
                                          'No se pudo guardar el bono.',
                                    );
                                  }
                                } finally {
                                  if (ctx.mounted) {
                                    update(() => claiming = false);
                                  }
                                }
                              },
                        style: FilledButton.styleFrom(
                          backgroundColor: _mint,
                          foregroundColor: _ink,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        icon: const Icon(Icons.play_circle_outline),
                        label: Text(
                          claiming
                              ? 'Preparando anuncio…'
                              : 'DUPLICAR · +25 EXTRA',
                        ),
                      ),
                    ),
                  if (notice != null)
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(
                        notice!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: _muted, fontSize: 12),
                      ),
                    ),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: claiming ? null : () => Navigator.pop(ctx),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                      ),
                      child: Text(
                        available
                            ? 'Siguiente sin anuncio'
                            : 'Siguiente encargo',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pause() async {
    if (_busy) {
      return;
    }
    final choice = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Taller en pausa'),
        content: const Text(
          'La pieza se guarda automáticamente después de cada vertido.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 1),
            child: const Text('Salir'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 2),
            child: const Text('Reiniciar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 0),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
    if (!mounted) {
      return;
    }
    if (choice == 1) {
      Navigator.of(context).pop();
    }
    if (choice == 2) {
      await _restart();
    }
  }

  void _help() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tu primer encargo'),
        content: const Text(
          '1. Observa la muestra del cliente y abre el plano para ver los pigmentos de cada sector.\n\n2. Elige un frasco y toca el sector, o arrastra el frasco hasta él. Cada vertido usa una dosis. Las capas se llenan del centro hacia el borde.\n\n3. Si una capa pide dos pigmentos, viértelos en cualquier orden. Puedes deshacer y reiniciar gratis.\n\n4. Cuando la pieza esté llena y sea correcta, elimina las burbujas, desmolda y pule la superficie.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Empezar'),
          ),
        ],
      ),
    );
  }

  String _name(ResinMold mold) => switch (mold) {
    ResinMold.circle => 'Aurora',
    ResinMold.heart => 'Coral',
    ResinMold.hexagon => 'Prisma',
    ResinMold.shell => 'Nácar',
  };

  Future<void> _hint() async {
    final board = _board;
    if (_busy || board == null || board.solved) {
      return;
    }
    if (board.design.level > 4 && _hintsUsed >= 2) {
      await _showPlan(board);
      return;
    }
    if (board.design.level > 4) {
      setState(() => _busy = true);
      try {
        if (!await ResinProgress.useHint(board.design.level)) {
          if (mounted) {
            setState(() => _hintsUsed = 2);
          }
          return;
        }
        if (!mounted) {
          return;
        }
        setState(() => _hintsUsed++);
      } catch (_) {
        _message('No se pudo abrir la pista.');
        return;
      } finally {
        if (mounted) {
          setState(() => _busy = false);
        }
      }
    }
    if (!mounted) {
      return;
    }
    final wrong = board.firstIncorrectChamber;
    if (wrong != null) {
      setState(() {
        _highlight = wrong;
        _status =
            'Revisa la zona ${wrong + 1}: contiene un pigmento que sobra.';
      });
      return;
    }
    final hint = board.nextHint;
    if (hint == null) {
      return;
    }
    setState(() {
      _selected = hint.pigment;
      _highlight = hint.chamber;
      _status =
          'Vierte ${_paletteColors.names[hint.pigment]} en la zona ${hint.chamber + 1}.';
    });
    unawaited(HapticFeedback.selectionClick());
  }

  Widget _sample(ResinBoard board) => InkWell(
    borderRadius: BorderRadius.circular(20),
    onTap: _busy ? null : () => _showPlan(board),
    child: Container(
      padding: const EdgeInsets.fromLTRB(8, 5, 12, 5),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xff45434f)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 66,
            height: 66,
            child: CustomPaint(
              painter: ResinArt(board: board, reference: true),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'MUESTRA DEL CLIENTE',
                  style: TextStyle(
                    color: _mint,
                    fontSize: 10,
                    letterSpacing: 1.3,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  resinPalette(board.design.level).title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${_name(board.design.mold)} · ${board.design.chambers} zonas · ${board.design.layers} capas',
                  style: const TextStyle(color: _muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const Column(
            children: [
              Icon(Icons.receipt_long_rounded, color: _mint, size: 23),
              SizedBox(height: 4),
              Text(
                'Ver plano',
                style: TextStyle(
                  color: _mint,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _dose(int pigment, {bool filled = false}) => Container(
    width: 25,
    height: 25,
    margin: const EdgeInsets.only(left: 3),
    decoration: BoxDecoration(
      color: _paletteColors.colors[pigment],
      shape: BoxShape.circle,
      border: Border.all(
        color: filled ? Colors.white : Colors.transparent,
        width: 2,
      ),
    ),
    child: Center(
      child: Text(
        _paletteColors.codes[pigment],
        style: const TextStyle(
          color: Color(0xff111722),
          fontWeight: FontWeight.w900,
          fontSize: 11,
        ),
      ),
    ),
  );

  Future<void> _showPlan(ResinBoard board) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _panel,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: FractionallySizedBox(
          heightFactor: .83,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              const Text(
                'Plano del encargo',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 25,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Text(
                'Las capas se llenan del centro hacia el borde.',
                style: TextStyle(color: _muted),
              ),
              Center(
                child: SizedBox(
                  width: 190,
                  height: 190,
                  child: CustomPaint(
                    painter: ResinArt(board: board, reference: true),
                  ),
                ),
              ),
              for (var c = 0; c < board.design.chambers; c++)
                Container(
                  margin: const EdgeInsets.only(bottom: 9),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _ink,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Text(
                            'Sector ${c + 1}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Spacer(),
                          Icon(
                            board.chamberCorrect(c)
                                ? Icons.check_circle_rounded
                                : Icons.circle_outlined,
                            color: board.chamberCorrect(c)
                                ? const Color(0xff9be4b8)
                                : _muted,
                            size: 20,
                          ),
                        ],
                      ),
                      for (var l = 0; l < board.design.layers; l++)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Capa ${l + 1}',
                                  style: const TextStyle(
                                    color: _muted,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              for (final p in board.design.target[c][l])
                                _dose(p, filled: board.layerCorrect(c, l)),
                              const SizedBox(width: 8),
                              Icon(
                                board.layerCorrect(c, l)
                                    ? Icons.check_rounded
                                    : !board.layerCompatible(c, l)
                                    ? Icons.error_outline_rounded
                                    : Icons.remove_rounded,
                                color: board.layerCorrect(c, l)
                                    ? const Color(0xff9be4b8)
                                    : !board.layerCompatible(c, l)
                                    ? const Color(0xffff8b8b)
                                    : _muted,
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                style: FilledButton.styleFrom(
                  backgroundColor: _mint,
                  foregroundColor: _ink,
                ),
                child: const Text('Volver a la mesa'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bottle(ResinBoard board, int i) {
    final remaining = board.remaining[i];
    final active = i == _selected;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.fromLTRB(3, 4, 3, 7),
      decoration: BoxDecoration(
        color: active ? const Color(0xff393948) : _panel,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: active ? _mint : Colors.white12,
          width: active ? 1.8 : 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            alignment: Alignment.bottomRight,
            children: [
              SizedBox(
                width: 43,
                height: 53,
                child: CustomPaint(
                  painter: PigmentArt(
                    _paletteColors.colors[i],
                    remaining / board.design.supply[i],
                    active,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: _ink,
                  border: Border.all(color: active ? _mint : Colors.white24),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  '$remaining',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _paletteColors.names[i],
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: remaining == 0 ? Colors.white38 : Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  void _select(int i) {
    if (_busy) {
      return;
    }
    setState(() {
      _selected = i;
      _highlight = null;
      _status = null;
    });
    unawaited(_play('water_select'));
    unawaited(HapticFeedback.selectionClick());
  }

  Widget _palette(ResinBoard board) => Row(
    children: [
      for (var i = 0; i < board.design.pigments; i++)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Semantics(
              label: '${_paletteColors.names[i]}, ${board.remaining[i]} dosis',
              selected: _selected == i,
              button: true,
              child: Draggable<int>(
                data: i,
                maxSimultaneousDrags: _busy || board.remaining[i] == 0 ? 0 : 1,
                dragAnchorStrategy: pointerDragAnchorStrategy,
                onDragStarted: () => _select(i),
                feedback: Material(
                  color: Colors.transparent,
                  child: Transform.translate(
                    offset: const Offset(-24, -48),
                    child: SizedBox(
                      width: 43,
                      height: 53,
                      child: CustomPaint(
                        painter: PigmentArt(_paletteColors.colors[i], 1, true),
                      ),
                    ),
                  ),
                ),
                childWhenDragging: Opacity(
                  opacity: .55,
                  child: _bottle(board, i),
                ),
                child: GestureDetector(
                  onTap: _busy || board.remaining[i] == 0
                      ? null
                      : () => _select(i),
                  child: _bottle(board, i),
                ),
              ),
            ),
          ),
        ),
    ],
  );

  Widget _tool(
    IconData icon,
    String label,
    VoidCallback? action, {
    bool premium = false,
  }) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: action,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            color: _panel,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 21,
                color: action == null
                    ? Colors.white24
                    : premium
                    ? _mint
                    : Colors.white,
              ),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: action == null ? Colors.white30 : _muted,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Future<void> _gallery() async {
    final board = _board;
    if (board == null || _busy) {
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ResinGalleryPage(completed: board.design.level - 1),
      ),
    );
  }

  Widget _quickPlan(ResinBoard board) => Row(
    children: [
      for (var c = 0; c < board.design.chambers; c++)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Builder(
              builder: (context) {
                final l = board.contents(c).length ~/ board.design.doses;
                final done = l >= board.design.layers;
                final target = done ? const <int>[] : board.design.target[c][l];
                final incorrect = List.generate(
                  board.design.layers,
                  (i) => board.layerCompatible(c, i),
                ).contains(false);
                return InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: _busy ? null : () => _showPlan(board),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 5,
                      horizontal: 2,
                    ),
                    decoration: BoxDecoration(
                      color: _panel,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: incorrect
                            ? const Color(0xffff8b8b)
                            : _highlight == c
                            ? _mint
                            : Colors.white12,
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'S${c + 1} · ${done ? '✓' : 'C${l + 1}'}',
                          style: TextStyle(
                            color: incorrect ? const Color(0xffff8b8b) : _muted,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        if (done)
                          Icon(
                            incorrect
                                ? Icons.error_outline_rounded
                                : Icons.check_circle_rounded,
                            color: incorrect
                                ? const Color(0xffff8b8b)
                                : const Color(0xff9be4b8),
                            size: 20,
                          )
                        else
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (final p in target)
                                Container(
                                  width: 18,
                                  height: 18,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _paletteColors.colors[p],
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: Text(
                                      _paletteColors.codes[p],
                                      style: const TextStyle(
                                        color: _ink,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
    ],
  );

  Widget _workbench(ResinBoard board) => LayoutBuilder(
    builder: (context, constraints) {
      final size = Size(constraints.maxWidth, constraints.maxHeight);
      return DragTarget<int>(
        onWillAcceptWithDetails: (details) =>
            !_busy &&
            details.data >= 0 &&
            details.data < board.design.pigments &&
            board.remaining[details.data] > 0,
        onAcceptWithDetails: (details) {
          final render = context.findRenderObject();
          if (render is! RenderBox) {
            return;
          }
          final c = ResinArt.hit(
            render.globalToLocal(details.offset),
            size,
            board.design,
          );
          if (c != null) {
            unawaited(_pour(c, pigmentOverride: details.data));
          }
        },
        builder: (context, candidates, rejected) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: _busy
              ? null
              : (d) {
                  final c = ResinArt.hit(d.localPosition, size, board.design);
                  if (c != null) {
                    unawaited(_pour(c));
                  }
                },
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _animation,
              builder: (_, __) => CustomPaint(
                painter: ResinArt(
                  board: board,
                  selected: _selected,
                  pouring: _pouring,
                  progress: _animation.value,
                  guide: _showQuickPlan,
                  highlight:
                      _highlight ??
                      (board.design.level == 1 && board.moves.isEmpty
                          ? board.nextHint?.chamber
                          : null),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _header(ResinBoard board) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              'ENCARGO ${board.design.level.toString().padLeft(3, '0')}',
              style: const TextStyle(
                color: _mint,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.6,
                fontSize: 11,
              ),
            ),
          ),
          Text(
            '${board.moves.length}/${board.design.total} dosis',
            style: const TextStyle(
              color: _muted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 10),
          InkWell(
            onTap: _busy ? null : _help,
            child: const Icon(
              Icons.help_outline_rounded,
              color: _muted,
              size: 21,
            ),
          ),
        ],
      ),
      const SizedBox(height: 5),
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: LinearProgressIndicator(
          minHeight: 4,
          value: board.moves.length / board.design.total,
          color: _mint,
          backgroundColor: _panel,
        ),
      ),
      const SizedBox(height: 8),
      _sample(board),
      if (board.design.level > 4)
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _busy
                ? null
                : () => setState(() => _showQuickPlan = !_showQuickPlan),
            style: TextButton.styleFrom(
              foregroundColor: _muted,
              visualDensity: VisualDensity.compact,
              minimumSize: const Size(0, 28),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: Icon(
              _showQuickPlan
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              size: 15,
            ),
            label: Text(
              _showQuickPlan ? 'Ocultar receta' : 'Receta rápida',
              style: const TextStyle(fontSize: 11),
            ),
          ),
        ),
      if (board.design.level <= 4 || _showQuickPlan)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: _quickPlan(board),
        ),
    ],
  );

  Widget _dock(ResinBoard board) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(
        height: 32,
        child: Center(
          child: Text(
            _status ??
                (board.moves.isEmpty
                    ? 'Elige un pigmento y toca o arrastra al molde.'
                    : 'Vierte del centro hacia el borde.'),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: _status == null ? _muted : _mint,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      Row(
        children: [
          const Expanded(
            child: Text(
              'PIGMENTOS',
              style: TextStyle(
                color: _mint,
                fontSize: 10,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.5,
              ),
            ),
          ),
          Text(
            '${board.remaining.fold<int>(0, (a, b) => a + b)} dosis restantes',
            style: const TextStyle(color: _muted, fontSize: 11),
          ),
        ],
      ),
      const SizedBox(height: 4),
      _palette(board),
      const SizedBox(height: 7),
      Row(
        children: [
          _tool(
            Icons.undo_rounded,
            'Deshacer',
            _busy || board.moves.isEmpty
                ? null
                : () => unawaited(_replace(board.undo())),
          ),
          _tool(
            Icons.lightbulb_outline_rounded,
            board.design.level <= 4
                ? 'Pista'
                : _hintsUsed >= 2
                ? 'Plano'
                : 'Pista ${2 - _hintsUsed}',
            _busy || board.solved ? null : () => unawaited(_hint()),
          ),
          _tool(
            Icons.restart_alt_rounded,
            'Reiniciar',
            _busy || board.moves.isEmpty ? null : () => unawaited(_restart()),
          ),
          _tool(
            Icons.precision_manufacturing_rounded,
            'Herramientas',
            _busy || board.solved || !_adsSupported
                ? null
                : () => unawaited(_tools()),
            premium: true,
          ),
        ],
      ),
      const SizedBox(height: 6),
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: _busy || !board.full ? null : _finish,
          style: FilledButton.styleFrom(
            backgroundColor: _mint,
            foregroundColor: _ink,
            disabledBackgroundColor: _panel,
            disabledForegroundColor: _muted,
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
          icon: Icon(
            board.full ? Icons.auto_awesome_rounded : Icons.water_drop_outlined,
          ),
          label: Text(
            board.full
                ? 'COMENZAR ACABADO'
                : 'VERTIDO  ${board.moves.length}/${board.design.total}',
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              letterSpacing: .7,
            ),
          ),
        ),
      ),
    ],
  );

  Widget _boardView(ResinBoard board) => LayoutBuilder(
    builder: (context, box) {
      final side = box.maxWidth < box.maxHeight ? box.maxWidth : box.maxHeight;
      return Center(
        child: SizedBox.square(
          dimension: side.clamp(0.0, 470.0).toDouble(),
          child: _workbench(board),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final board = _board;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        backgroundColor: _ink,
        appBar: AppBar(
          backgroundColor: _ink,
          foregroundColor: Colors.white,
          title: const Text(
            'Taller de Resina',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20),
          ),
          actions: [
            IconButton(
              tooltip: 'Colección',
              onPressed: _busy || board == null ? null : _gallery,
              icon: const Icon(Icons.collections_bookmark_outlined),
            ),
            IconButton(
              tooltip: _sound ? 'Silenciar' : 'Activar sonido',
              onPressed: () {
                setState(() => _sound = !_sound);
                if (!_sound) {
                  unawaited(_audio.stop());
                }
              },
              icon: Icon(
                _sound ? Icons.volume_up_rounded : Icons.volume_off_rounded,
              ),
            ),
            IconButton(
              tooltip: 'Pausa',
              onPressed: _busy || board == null ? null : _pause,
              icon: const Icon(Icons.pause_circle_outline_rounded),
            ),
          ],
        ),
        body: SafeArea(
          child: board == null
              ? Center(
                  child: _loadFailed
                      ? FilledButton(
                          onPressed: _load,
                          child: const Text('Reintentar'),
                        )
                      : const CircularProgressIndicator(color: _mint),
                )
              : LayoutBuilder(
                  builder: (context, box) {
                    if (box.maxWidth >= 690 && box.maxHeight >= 360) {
                      return Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 960),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                Expanded(child: _boardView(board)),
                                const SizedBox(width: 18),
                                SizedBox(
                                  width: 330,
                                  child: SingleChildScrollView(
                                    child: Column(
                                      children: [
                                        _header(board),
                                        const SizedBox(height: 10),
                                        _dock(board),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }
                    final requiredHeight =
                        (_showQuickPlan ? 605 : 560) +
                        (MediaQuery.textScalerOf(context).scale(12) > 15
                            ? 85
                            : 0);
                    if (box.maxHeight < requiredHeight) {
                      return Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 490),
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                            children: [
                              _header(board),
                              const SizedBox(height: 4),
                              Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 370,
                                  ),
                                  child: AspectRatio(
                                    aspectRatio: 1,
                                    child: _workbench(board),
                                  ),
                                ),
                              ),
                              _dock(board),
                            ],
                          ),
                        ),
                      );
                    }
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 490),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 3, 12, 8),
                          child: Column(
                            children: [
                              _header(board),
                              Expanded(child: _boardView(board)),
                              _dock(board),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

class ResinGalleryPage extends StatefulWidget {
  const ResinGalleryPage({super.key, required this.completed});
  final int completed;
  @override
  State<ResinGalleryPage> createState() => _ResinGalleryPageState();
}

class _ResinGalleryPageState extends State<ResinGalleryPage> {
  int _page = 0;
  Map<int, int> _grades = {};
  @override
  void initState() {
    super.initState();
    unawaited(_loadGrades());
  }

  Future<void> _loadGrades() async {
    try {
      final grades = await ResinProgress.grades();
      if (mounted) {
        setState(() => _grades = grades);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.completed;
    final start = count - _page * 12;
    final visible = start.clamp(0, 12).toInt();
    return Scaffold(
      backgroundColor: _ink,
      appBar: AppBar(
        backgroundColor: _ink,
        foregroundColor: Colors.white,
        title: const Text('Mi colección'),
      ),
      body: SafeArea(
        child: count == 0
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.diamond_outlined, size: 72, color: _mint),
                      SizedBox(height: 16),
                      Text(
                        'Tu vitrina te espera',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      SizedBox(height: 10),
                      Text(
                        'Completa tu primer encargo para exhibir una pieza artesanal.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: _muted),
                      ),
                    ],
                  ),
                ),
              )
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      '$count piezas terminadas',
                      style: const TextStyle(
                        color: _mint,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Expanded(
                    child: GridView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            childAspectRatio: .88,
                          ),
                      itemCount: visible,
                      itemBuilder: (context, i) {
                        final level = start - i;
                        final board = ResinBoard(ResinDesign.forLevel(level));
                        return InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => showDialog<void>(
                            context: context,
                            builder: (ctx) => Dialog(
                              backgroundColor: _panel,
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Pieza $level',
                                      style: const TextStyle(
                                        color: _mint,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 20,
                                      ),
                                    ),
                                    AspectRatio(
                                      aspectRatio: 1,
                                      child: CustomPaint(
                                        painter: ResinArt(
                                          board: board,
                                          reference: true,
                                        ),
                                      ),
                                    ),
                                    FilledButton(
                                      onPressed: () => Navigator.pop(ctx),
                                      child: const Text('Cerrar'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              color: _panel,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.white12),
                            ),
                            child: Column(
                              children: [
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.all(5),
                                    child: AspectRatio(
                                      aspectRatio: 1,
                                      child: CustomPaint(
                                        painter: ResinArt(
                                          board: board,
                                          reference: true,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Text(
                                  'PIEZA ${level.toString().padLeft(3, '0')}',
                                  style: const TextStyle(
                                    color: _mint,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1,
                                  ),
                                ),
                                if (_grades[level] != null)
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      for (var star = 0; star < 3; star++)
                                        Icon(
                                          star < _grades[level]!
                                              ? Icons.star_rounded
                                              : Icons.star_border_rounded,
                                          color: _mint,
                                          size: 15,
                                        ),
                                    ],
                                  ),
                                const SizedBox(height: 8),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        onPressed: _page == 0
                            ? null
                            : () => setState(() => _page--),
                        color: _mint,
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Text(
                        'Página ${_page + 1} / ${(count / 12).ceil()}',
                        style: const TextStyle(color: _muted),
                      ),
                      IconButton(
                        onPressed: start <= 12
                            ? null
                            : () => setState(() => _page++),
                        color: _mint,
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}
