import 'dart:async';
import '../../services/daily_play.dart';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../../services/rewarded_ads.dart';
import 'ocean_art.dart';
import 'ocean_model.dart';
import 'ocean_progress.dart';
import 'ocean_sound.dart';

class OceanGamePage extends StatefulWidget {
  const OceanGamePage({super.key});
  @override
  State<OceanGamePage> createState() => _OceanGamePageState();
}

class _OceanGamePageState extends State<OceanGamePage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker _ticker;
  final _paint = ValueNotifier<int>(0);
  final _sound = OceanSound();
  ui.Image? _fishAtlas;
  OceanEngine _game = OceanEngine(1);
  Duration? _last;
  bool _loading = true,
      _ready = false,
      _paused = false,
      _saving = false,
      _adBusy = false;
  bool _saved = false;
  int _frontier = 1, _best = 0;
  String? _error;
  double _hudClock = 0;
  static const _gold = Color(0xffffd37c);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker(_tick);
    _sound.warmUp();
    unawaited(_load());
    unawaited(_loadFishAtlas());
    unawaited(RewardedAds.instance.preload());
  }

  Future<void> _loadFishAtlas() async {
    try {
      final data = await rootBundle.load(
        'assets/games/ocean/ocean_fish_v2_atlas.png',
      );
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      codec.dispose();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() => _fishAtlas = frame.image);
    } catch (error) {
      debugPrint('OCEAN ART: no se cargo el atlas: $error');
    }
  }

  Future<void> _load() async {
    try {
      final level = await OceanProgress.level();
      final best = await OceanProgress.best();
      if (!mounted) return;
      setState(() {
        _frontier = level;
        _best = best;
        _game = OceanEngine(level);
        _loading = false;
      });
    } catch (_) {
      if (mounted)
        setState(() {
          _loading = false;
          _error = 'No se pudo cargar tu progreso.';
        });
    }
  }

  void _tick(Duration now) {
    final previous = _last;
    _last = now;
    if (previous == null ||
        !_ready ||
        _paused ||
        _loading ||
        _game.status != OceanStatus.playing)
      return;
    final dt = (now - previous).inMicroseconds / 1000000;
    final before = _game.eaten, hearts = _game.hearts;
    final shield = _game.shield;
    _game.step(dt);
    _paint.value++;
    if (_game.hearts < hearts || (shield && !_game.shield)) {
      unawaited(HapticFeedback.mediumImpact());
      unawaited(_sound.play('hit'));
    }
    if (_game.eaten > before) {
      unawaited(DailyPlay.record());
      unawaited(_sound.play('eat'));
    }
    if (!shield && _game.shield) unawaited(_sound.play('pearl'));
    if (_game.status == OceanStatus.won)
      unawaited(_sound.play('win', volume: .5));
    if (_game.eaten > before && _game.combo % 5 == 0)
      unawaited(HapticFeedback.selectionClick());
    _hudClock += dt;
    if (_game.status != OceanStatus.playing ||
        _hudClock >= .10 ||
        before != _game.eaten ||
        hearts != _game.hearts) {
      _hudClock = 0;
      if (mounted) setState(() {});
    }
    if (_game.status != OceanStatus.playing) {
      unawaited(DailyPlay.record());
      _syncTicker();
    }
    if (_game.status == OceanStatus.won && !_saving && !_saved)
      unawaited(_save());
  }

  void _syncTicker() {
    final running =
        _ready && !_paused && !_loading && _game.status == OceanStatus.playing;
    if (running && !_ticker.isActive) {
      _last = null;
      _ticker.start();
    } else if (!running && _ticker.isActive) {
      _ticker.stop();
      _last = null;
    }
  }

  void _pause(bool paused) {
    if (paused) _game.release();
    setState(() => _paused = paused);
    _syncTicker();
  }

  void _begin() {
    setState(() {
      _ready = true;
      _error = null;
    });
    _syncTicker();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await OceanProgress.finish(_game.level, _game.score);
      await RewardedAds.instance.showInterstitialAfterCompletion(
        'oceano_voraz',
      );
      final frontier = await OceanProgress.level();
      final best = await OceanProgress.best();
      if (!mounted) return;
      setState(() {
        _frontier = frontier;
        _best = best;
        _saved = true;
        _saving = false;
      });
    } catch (_) {
      if (mounted)
        setState(() {
          _saving = false;
          _error = 'No se pudo guardar. Intenta de nuevo.';
        });
    }
  }

  void _start(int level, {bool immediate = false}) {
    setState(() {
      _game = OceanEngine(level);
      _ready = immediate;
      _paused = false;
      _saved = false;
      _error = null;
      _hudClock = 0;
    });
    _syncTicker();
  }

  Future<void> _revive() async {
    if (_adBusy) return;
    setState(() {
      _adBusy = true;
      _error = null;
    });
    var rewarded = false;
    try {
      rewarded = await RewardedAds.instance.showRewarded();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _adBusy = false;
      if (rewarded) {
        _game.revive();
        _paused = false;
      } else {
        _error = 'No hay anuncio disponible. Puedes reiniciar gratis.';
      }
    });
    _syncTicker();
    unawaited(RewardedAds.instance.preload());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed &&
        _ready &&
        _game.status == OceanStatus.playing &&
        !_paused &&
        mounted) {
      _pause(true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _paint.dispose();
    _sound.dispose();
    _fishAtlas?.dispose();
    super.dispose();
  }

  Widget _chip(IconData icon, String value, Color color) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 17, color: color),
      const SizedBox(width: 4),
      Text(
        value,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: 13,
        ),
      ),
    ],
  );

  Widget _button(
    String title,
    VoidCallback? action, {
    IconData? icon,
    bool primary = false,
  }) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: primary ? _gold : const Color(0xff28576e),
          foregroundColor: primary ? const Color(0xff142e40) : Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 13),
        ),
        onPressed: action,
        icon: Icon(icon ?? Icons.play_arrow_rounded),
        label: Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
    );
  }

  Widget _overlay(String title, String subtitle, List<Widget> children) =>
      Positioned.fill(
        child: ColoredBox(
          color: const Color(0xB4082438),
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 390),
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: const Color(0xff10394f),
                  borderRadius: BorderRadius.circular(25),
                  border: Border.all(color: const Color(0xff48899b)),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black38,
                      blurRadius: 24,
                      offset: Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _gold,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xffd3e7e9),
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xffffb1a9)),
                        ),
                      ),
                    for (final child in children)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: child,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final game = _game;
    final running =
        _ready && !_paused && game.status == OceanStatus.playing && !_loading;
    return Scaffold(
      backgroundColor: const Color(0xff092f44),
      appBar: AppBar(
        backgroundColor: const Color(0xff092f44),
        foregroundColor: Colors.white,
        title: const Text(
          'Océano voraz',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          IconButton(
            tooltip: 'Pausa',
            onPressed: running ? () => _pause(true) : null,
            icon: const Icon(Icons.pause_circle_outline_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 2, 14, 11),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'NIVEL ${game.level}  /  ${game.region.toUpperCase()}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xffa8e4e4),
                            fontSize: 12,
                            letterSpacing: 1.1,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 9),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _chip(
                              Icons.favorite_rounded,
                              '${game.hearts}/3',
                              const Color(0xffff827b),
                            ),
                            _chip(
                              Icons.set_meal_rounded,
                              '${game.eaten}/${game.goal}',
                              _gold,
                            ),
                            _chip(Icons.stars_rounded, '${game.score}', _gold),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _chip(
                              Icons.bolt_rounded,
                              'Racha x${game.combo}',
                              const Color(0xff8cf6d6),
                            ),
                            _chip(
                              Icons.shield_rounded,
                              game.shield ? 'Protegido' : 'Sin escudo',
                              game.shield
                                  ? const Color(0xff8cf6d6)
                                  : Colors.white38,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: game.progress,
                            minHeight: 8,
                            color: _gold,
                            backgroundColor: const Color(0xff315a70),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          game.growthStage < 3
                              ? 'Zona ${game.growthStage + 1}/4 · ${game.nextMilestone - game.eaten} peces para expandir el mapa'
                              : 'Zona 4/4 · ${game.goal - game.eaten} peces para completar el nivel',
                          style: const TextStyle(
                            color: Color(0xffa8e4e4),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        game.resize(
                          Size(constraints.maxWidth, constraints.maxHeight),
                        );
                        return Stack(
                          fit: StackFit.expand,
                          children: [
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapDown: running
                                  ? (e) => game.hold(e.localPosition)
                                  : null,
                              onTapUp: running ? (_) => game.release() : null,
                              onTapCancel: running ? game.release : null,
                              onPanStart: running
                                  ? (e) => game.hold(e.localPosition)
                                  : null,
                              onPanUpdate: running
                                  ? (e) => game.hold(e.localPosition)
                                  : null,
                              onPanEnd: running ? (_) => game.release() : null,
                              onPanCancel: running ? game.release : null,
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  painter: OceanPainter(
                                    game,
                                    _paint,
                                    atlas: _fishAtlas,
                                  ),
                                  size: Size.infinite,
                                ),
                              ),
                            ),
                            if (!_ready)
                              _overlay(
                                game.level == 1
                                    ? 'Come. Crece. Sobrevive.'
                                    : game.biome.title,
                                'Mantén y arrastra para dirigir; al soltar, el pez frena. Encadena 5 presas para entrar en FRENESÍ. Usa Impulso para romper depredadores apenas más grandes. A los 10, 24 y 42 peces se abre más océano.',
                                [
                                  _button(
                                    'Entrar al agua',
                                    _begin,
                                    primary: true,
                                  ),
                                  if (_frontier > 1)
                                    _button(
                                      'Repetir un nivel',
                                      _chooseLevel,
                                      icon: Icons.map_outlined,
                                    ),
                                  Text(
                                    'Récord: $_best puntos',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                    ),
                                  ),
                                ],
                              )
                            else if (game.status == OceanStatus.won)
                              _overlay(
                                '¡Misión superada!',
                                '${game.score} puntos · Mejor racha x${game.bestCombo}\n${game.level == _frontier - 1 ? 'Nivel completado' : 'Misión superada'}',
                                [
                                  if (_saving)
                                    const Center(
                                      child: CircularProgressIndicator(),
                                    )
                                  else if (_saved) ...[
                                    _button(
                                      'Siguiente nivel',
                                      () => _start(game.level + 1),
                                      primary: true,
                                    ),
                                    _button(
                                      'Repetir nivel',
                                      () => _start(game.level, immediate: true),
                                      icon: Icons.replay,
                                    ),
                                  ] else
                                    _button(
                                      'Guardar de nuevo',
                                      () => unawaited(_save()),
                                      primary: true,
                                    ),
                                  _button(
                                    'Volver a PausaBox',
                                    _saving
                                        ? null
                                        : () => Navigator.of(context).pop(),
                                    icon: Icons.home_outlined,
                                  ),
                                ],
                              )
                            else if (game.status == OceanStatus.lost)
                              _overlay(
                                'El océano gana esta vez',
                                'Comiste ${game.eaten} de ${game.goal} peces. Nada cerca de las presas pequeñas y esquiva a los depredadores.',
                                [
                                  _button(
                                    'Intentar de nuevo',
                                    _adBusy
                                        ? null
                                        : () => _start(
                                            game.level,
                                            immediate: true,
                                          ),
                                    primary: true,
                                    icon: Icons.replay,
                                  ),
                                  if (!game.revived &&
                                      RewardedAds.instance.isSupported)
                                    _button(
                                      _adBusy
                                          ? 'Cargando anuncio…'
                                          : 'Continuar con 2 vidas · anuncio',
                                      _adBusy ? null : _revive,
                                      icon: Icons.ondemand_video,
                                    ),
                                  _button(
                                    'Salir',
                                    _adBusy
                                        ? null
                                        : () => Navigator.of(context).pop(),
                                    icon: Icons.home_outlined,
                                  ),
                                ],
                              )
                            else if (_paused)
                              _overlay(
                                'En pausa',
                                'Tu partida está detenida.',
                                [
                                  _button(
                                    'Continuar',
                                    () => _pause(false),
                                    primary: true,
                                  ),
                                  _button(
                                    'Reiniciar nivel',
                                    () => _start(game.level, immediate: true),
                                    icon: Icons.replay,
                                  ),
                                  _button(
                                    'Salir',
                                    () => Navigator.of(context).pop(),
                                    icon: Icons.home_outlined,
                                  ),
                                ],
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            game.frenzyTime > 0
                                ? '¡FRENESÍ ${game.frenzyTime.ceil()} s! Más velocidad y presas'
                                : 'Mantén para nadar · Impulso rompe rivales medianos',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        FilledButton.icon(
                          onPressed: running && game.boost <= 0
                              ? () => setState(game.dash)
                              : null,
                          style: FilledButton.styleFrom(
                            backgroundColor: _gold,
                            foregroundColor: const Color(0xff17364a),
                            disabledBackgroundColor: const Color(0xff244c60),
                            disabledForegroundColor: Colors.white54,
                          ),
                          icon: const Icon(Icons.bolt_rounded),
                          label: Text(
                            game.boost > 0
                                ? '${game.boost.ceil()} s'
                                : 'Impulso',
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

  Future<void> _chooseLevel() async {
    final selected = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: const Color(0xff10394f),
      builder: (context) => SafeArea(
        child: ListView.builder(
          itemCount: _frontier,
          itemBuilder: (context, index) => ListTile(
            leading: const Icon(Icons.set_meal, color: _gold),
            title: Text(
              'Nivel ${index + 1} · ${OceanBiome.forLevel(index + 1).title}',
              style: const TextStyle(color: Colors.white),
            ),
            onTap: () => Navigator.pop(context, index + 1),
          ),
        ),
      ),
    );
    if (selected != null && mounted) _start(selected);
  }
}
