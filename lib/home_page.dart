import 'dart:async';

import 'games/ocean/ocean_game_page.dart';
import 'games/ocean/ocean_progress.dart';
import 'games/coartada/coartada_game_page.dart';
import 'games/coartada/coartada_progress.dart';
import 'games/resin_workshop/resin_game_page.dart';
import 'games/resin_workshop/resin_progress.dart';
import 'games/crowd_runner/crowd_game_page.dart';
import 'games/crowd_runner/crowd_progress.dart';
import 'package:flutter/material.dart';
import 'games/cat_logic/cat_game_page.dart';
import 'games/paint_buckets/paint_game_page.dart';
import 'games/paint_buckets/paint_progress.dart';
import 'games/marbles/marbles_game_page.dart';
import 'games/marbles/marbles_progress.dart';
import 'games/cat_logic/cat_level.dart';
import 'games/cat_logic/cat_progress.dart';
import 'games/water_sort/bottle_game_page.dart';
import 'games/gatekeeper/gate_game_page.dart';
import 'games/gatekeeper/gate_progress.dart';
import 'games/gatekeeper/hospital_game_page.dart';
import 'games/gatekeeper/hospital_progress.dart';
import 'games/water_sort/bottle_progress.dart';
import 'games/water_sort/bottle_puzzle.dart';
import 'services/music_service.dart';
import 'services/product_analytics.dart';
import 'pausa_theme.dart';
import 'room/room_page.dart';
import 'room/room_state.dart';
import 'room/room_store.dart';
import 'room/streak_banner.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.terminal = false});

  final bool terminal;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  RoomState? _streakRoom;
  Map<CatDifficulty, int> _progress = {};
  int _bottleCompleted = 0;
  int _gateDays = 0;
  int _hospitalDays = 0;
  int _marbleLevel = 1;
  int _paintLevel = 1;
  int _crowdLevel = 1;
  int _resinLevel = 1;
  int _oceanLevel = 1;
  int _coartadaCompleted = 0;
  Map<BottleDifficulty, int> _bottleProgress = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result = <CatDifficulty, int>{};
    for (final mode in CatDifficulty.values) {
      result[mode] = await CatProgress.unlocked(mode);
    }
    final bottleLevels = <BottleDifficulty, int>{};
    for (final mode in BottleDifficulty.values) {
      bottleLevels[mode] = (await BottleProgress.currentLevel(mode)) - 1;
    }
    final gate = await GateProgress.load();
    final hospital = await HospitalProgress.load();
    final marbleLevel = await MarblesProgress.unlockedLevel();
    final paintLevel = await PaintProgress.level();
    final crowdLevel = await CrowdProgress.level();
    final resinLevel = await ResinProgress.level();
    final oceanLevel = await OceanProgress.level();
    final coartadaCompleted = await CoartadaProgress.totalCompleted();
    RoomState? streakRoom;
    try {
      streakRoom = await RoomStore().load();
    } catch (_) {
      streakRoom = _streakRoom;
    }
    if (mounted) {
      final previousDay = _streakRoom?.streakDay;
      final rewardGranted = _streakRoom != null && streakRoom != null &&
          streakRoom.streakDay != null && streakRoom.streakDay != previousDay;
      setState(() {
        _streakRoom = streakRoom;
        _gateDays = gate.day - 1;
        _hospitalDays = hospital.day - 1;
        _marbleLevel = marbleLevel;
        _paintLevel = paintLevel;
        _crowdLevel = crowdLevel;
        _resinLevel = resinLevel;
        _oceanLevel = oceanLevel;
        _coartadaCompleted = coartadaCompleted;
        _progress = result;
        _bottleProgress = bottleLevels;
        _bottleCompleted = bottleLevels.values.fold<int>(0, (a, b) => a + b);
      });
      if (rewardGranted) {
        final reward = RoomState.streakReward(streakRoom.streakCount);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('¡Racha de ${streakRoom.streakCount} días! Regalo: ${reward.name} (o su valor si tu inventario está lleno).'),
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  Future<void> _music() async {
    final success = await MusicService.instance.toggle();
    if (!success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Para activar la música, agrega tus MP3 a assets/audio/ como track_01.mp3 y track_02.mp3, y reinicia la aplicación.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _chooseDifficulty() async {
    final selection = await showModalBottomSheet<CatDifficulty>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: const Color(0xFFFAFAFD),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'GATOS EN SU LUGAR',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2,
                      color: PausaColors.purple,
                    ),
                  ),
                  const SizedBox(height: 7),
                  const Text(
                    '¿Qué tan difícil lo quieres?',
                    style: TextStyle(
                      fontSize: 27,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.7,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Cada modo crece de tamaño conforme avanzas.',
                    style: TextStyle(color: PausaColors.muted, fontSize: 13),
                  ),
                  const SizedBox(height: 18),
                  for (final mode in CatDifficulty.values) ...[
                    _DifficultyOption(
                      difficulty: mode,
                      finished: _progress[mode] ?? 0,
                      onTap: () => Navigator.of(sheetContext).pop(mode),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (!mounted || selection == null) return;
    unawaited(ProductAnalytics.instance.track('game_open', game: 'gatos'));
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CatGamePage(difficulty: selection),
      ),
    );
    await _load();
  }

  Future<void> _openBottles() async {
    final selected = await showModalBottomSheet<BottleDifficulty>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: const Color(0xFFFAFAFD),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'GOTA A GOTA',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2,
                      color: Color(0xFF208AB8),
                    ),
                  ),
                  const SizedBox(height: 7),
                  const Text(
                    '¿Qué tan grande es tu reto?',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.7,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Hasta 30 botellas y desafíos con una botella MEGA.',
                    style: TextStyle(color: PausaColors.muted, fontSize: 13),
                  ),
                  const SizedBox(height: 18),
                  for (final mode in BottleDifficulty.values) ...[
                    Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => Navigator.of(sheetContext).pop(mode),
                        child: Container(
                          padding: const EdgeInsets.all(15),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: PausaColors.border),
                          ),
                          child: Row(
                            children: [
                              Text(
                                mode.emoji,
                                style: const TextStyle(fontSize: 27),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      mode.title,
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    Text(
                                      mode.subtitle,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: PausaColors.muted,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${_bottleProgress[mode] ?? 0} niveles superados',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF218DB3),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: Color(0xFF218DB3),
                              ),
                            ],
                          ),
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
      ),
    );
    if (!mounted || selected == null) return;
    unawaited(
      ProductAnalytics.instance.track('game_open', game: 'gota_a_gota'),
    );
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BottleGamePage(difficulty: selected),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _openGate() async {
    final selected = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: const Color(0xFFFAFAFD),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 8, 22, 26),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    '¿QUIÉN PASA?',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.8,
                      color: Color(0xFF208E81),
                    ),
                  ),
                  const SizedBox(height: 7),
                  const Text(
                    'Elige tu puesto',
                    style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Inspecciona documentos, aplica reglas y decide quién entra.',
                    style: TextStyle(color: PausaColors.muted, fontSize: 13),
                  ),
                  const SizedBox(height: 18),
                  Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => Navigator.of(sheetContext).pop(1),
                      child: Container(
                        padding: const EdgeInsets.all(17),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: const Color(0xFF77C5B3),
                            width: 1.4,
                          ),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.asset(
                                'assets/illustrations/gate_cover.png',
                                width: 76,
                                height: 79,
                                fit: BoxFit.cover,
                              ),
                            ),
                            const SizedBox(width: 13),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Portería escolar',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 17,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  const Text(
                                    'Dificultad 1 · Fácil',
                                    style: TextStyle(
                                      color: Color(0xFF247E72),
                                      fontWeight: FontWeight.w900,
                                      fontSize: 11,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  const Text(
                                    'Alumnos, personal, familiares, proveedores y control diario.',
                                    style: TextStyle(
                                      color: PausaColors.muted,
                                      fontSize: 11,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    'Turno ${_gateDays + 1} · Nuevos sprites de escuela',
                                    style: const TextStyle(
                                      color: Color(0xFF247E72),
                                      fontWeight: FontWeight.w900,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 7),
                            const Icon(
                              Icons.play_circle_fill_rounded,
                              size: 29,
                              color: Color(0xFF208E81),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Material(
                    color: const Color(0xFFEAF8FF),
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => Navigator.of(sheetContext).pop(2),
                      child: Container(
                        padding: const EdgeInsets.all(15),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: const Color(0xFF279EB7),
                            width: 2,
                          ),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.asset(
                                'assets/illustrations/hospital_cover.png',
                                width: 76,
                                height: 79,
                                fit: BoxFit.cover,
                              ),
                            ),
                            const SizedBox(width: 13),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Hospital General',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 17,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  const Text(
                                    'Dificultad 2 · Intermedia',
                                    style: TextStyle(
                                      color: Color(0xFF287E9B),
                                      fontWeight: FontWeight.w900,
                                      fontSize: 11,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  const Text(
                                    'Personal médico, pacientes, familiares, proveedores y áreas restringidas.',
                                    style: TextStyle(
                                      color: PausaColors.muted,
                                      fontSize: 11,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    'Turno ${_hospitalDays + 1} · Partida independiente',
                                    style: const TextStyle(
                                      color: Color(0xFF287E9B),
                                      fontWeight: FontWeight.w900,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 7),
                            const Icon(
                              Icons.play_circle_fill_rounded,
                              size: 29,
                              color: Color(0xFF208EAA),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (var level = 3; level <= 4; level++) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 15,
                        vertical: 15,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F1F5),
                        borderRadius: BorderRadius.circular(17),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.lock_outline_rounded,
                            color: Color(0xFF7B8494),
                            size: 28,
                          ),
                          const SizedBox(width: 15),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Dificultad $level',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 15,
                                  ),
                                ),
                                const Text(
                                  'Escenario por definir · Próximamente',
                                  style: TextStyle(
                                    color: PausaColors.muted,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 9),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (!mounted || selected == null) return;
    unawaited(
      ProductAnalytics.instance.track(
        'game_open',
        game: selected == 2 ? 'hospital' : 'porteria',
      ),
    );
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            selected == 2 ? const HospitalGamePage() : const GateGamePage(),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _openMarbles() async {
    unawaited(ProductAnalytics.instance.track('game_open', game: 'canicas'));
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const MarblesGamePage()));
    if (mounted) await _load();
  }

  Future<void> _openPaint() async {
    unawaited(
      ProductAnalytics.instance.track('game_open', game: 'pintura_pop'),
    );
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const PaintGamePage()));
    if (mounted) await _load();
  }

  Future<void> _openCrowd() async {
    unawaited(
      ProductAnalytics.instance.track('game_open', game: 'legion_rush'),
    );
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const CrowdGamePage()));
    if (mounted) await _load();
  }

  Future<void> _openResin() async {
    unawaited(
      ProductAnalytics.instance.track('game_open', game: 'taller_resina'),
    );
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ResinGamePage()));
    if (mounted) await _load();
  }

  Future<void> _openOcean() async {
    unawaited(
      ProductAnalytics.instance.track('game_open', game: 'oceano_voraz'),
    );
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const OceanGamePage()));
    if (mounted) await _load();
  }

  Future<void> _openCoartada() async {
    unawaited(ProductAnalytics.instance.track('game_open', game: 'coartada'));
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const CoartadaGamePage()));
    if (mounted) await _load();
  }

  void _comingSoon(String title) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$title estará disponible en una actualización.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalCompleted =
        _progress.values.fold<int>(0, (sum, value) => sum + value) +
        _bottleCompleted +
        _gateDays +
        _hospitalDays +
        _marbleLevel +
        _paintLevel +
        _crowdLevel +
        _resinLevel +
        _oceanLevel +
        _coartadaCompleted -
        6;

    final availableGames = <_GameData>[
      _GameData(
        title: 'Océano voraz',
        subtitle: 'Come peces, crece y domina el océano',
        detail: 'Nivel actual $_oceanLevel',
        asset: 'ocean_cover.png',
        accent: const Color(0xFF168F9F),
      ),
      _GameData(
        title: 'Taller de Resina',
        subtitle: 'Crea piezas de colección con pigmentos',
        detail: 'Encargo actual $_resinLevel',
        asset: 'resin_cover.png',
        accent: const Color(0xFF178B86),
      ),
      _GameData(
        title: 'Legión Rush',
        subtitle: 'Recluta, dirige y domina la campaña',
        detail: 'Nivel actual $_crowdLevel',
        asset: 'crowd_cover.png',
        accent: const Color(0xFF168DB7),
      ),
      _GameData(
        title: 'Pintura Pop',
        subtitle: 'Recoge pintura con cubetas',
        detail: 'Nivel actual $_paintLevel',
        asset: 'paint_cover.png',
        accent: const Color(0xFFDE786D),
      ),
      _GameData(
        title: 'Canicas',
        subtitle: 'Arcade tipo Zuma',
        detail: 'Nivel actual $_marbleLevel',
        asset: 'marbles_cover.png',
        accent: const Color(0xFF7E68E8),
      ),
      _GameData(
        title: '¿Quién pasa?',
        subtitle: 'Inspección y decisiones',
        detail: 'Escuela ${_gateDays + 1} · Hospital ${_hospitalDays + 1}',
        asset: 'gate_cover.png',
        accent: const Color(0xFF1A9A89),
      ),
      _GameData(
        title: 'Gatos en su lugar',
        subtitle: 'Lógica tranquila',
        detail:
            '${_progress.values.fold<int>(0, (a, b) => a + b)} niveles superados',
        asset: 'cats_cover.png',
        accent: const Color(0xFF6F61D8),
      ),
      _GameData(
        title: 'Coartada',
        subtitle: 'Detectives, sospechosos y crimen lógico',
        detail: 'Casos resueltos $_coartadaCompleted',
        asset: 'coartada_cover.png',
        accent: const Color(0xFF9C6A35),
      ),
      _GameData(
        title: 'Gota a gota',
        subtitle: 'Ordena colores',
        detail: '$_bottleCompleted niveles superados',
        asset: 'water_cover.png',
        accent: const Color(0xFF2C92BB),
      ),
    ];

    final upcomingGames = <_GameData>[
      _GameData(
        title: 'Solitario',
        subtitle: 'Cartas clásicas',
        detail: 'En preparación',
        asset: 'solitaire_cover.png',
        accent: const Color(0xFF8E7CE8),
      ),
      _GameData(
        title: 'Sudoku',
        subtitle: 'Números y estrategia',
        detail: 'En preparación',
        asset: 'sudoku_cover.png',
        accent: const Color(0xFF3B9E8D),
      ),
      _GameData(
        title: 'Quita tornillos',
        subtitle: 'Puzle casual',
        detail: 'En preparación',
        asset: 'screws_cover.png',
        accent: const Color(0xFFC37A48),
      ),
    ];

    VoidCallback actionFor(String title) => switch (title) {
      'Canicas' => _openMarbles,
      'Océano voraz' => _openOcean,
      'Legión Rush' => _openCrowd,
      'Coartada' => _openCoartada,
      'Taller de Resina' => _openResin,
      'Pintura Pop' => _openPaint,
      '¿Quién pasa?' => _openGate,
      'Gota a gota' => _openBottles,
      'Gatos en su lugar' => _chooseDifficulty,
      _ => () => _comingSoon(title),
    };

    if (widget.terminal) {
      return Scaffold(
        backgroundColor: const Color(0xff20282d),
        appBar: AppBar(
          backgroundColor: const Color(0xff303b3d),
          foregroundColor: const Color(0xffd9e8cd),
          title: const Text(
            'PausaOS / Juegos',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontFamily: 'monospace',
            ),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xff172421),
                      border: Border.all(color: const Color(0xff59796a)),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PAUSABOX SYSTEM 1.0',
                          style: TextStyle(
                            color: Color(0xffb8d9b3),
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.5,
                          ),
                        ),
                        SizedBox(height: 9),
                        Text(
                          'Biblioteca de juegos',
                          style: TextStyle(
                            color: Color(0xfff1e8d0),
                            fontSize: 25,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 5),
                        Text(
                          'Gana 25 monedas por cada nivel nuevo o jornada superada. Vuelve a tu habitación para gastarlas.',
                          style: TextStyle(
                            color: Color(0xffa6c0ae),
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_streakRoom != null) ...[
                    StreakBanner(room: _streakRoom!, dark: true),
                    const SizedBox(height: 10),
                  ],
                  for (final game in availableGames)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Material(
                        color: const Color(0xff344347),
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: actionFor(game.title),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.asset(
                                    'assets/illustrations/${game.asset}',
                                    width: 48,
                                    height: 48,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        game.title,
                                        style: const TextStyle(
                                          color: Color(0xfff1e8d0),
                                          fontSize: 17,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        game.subtitle,
                                        style: const TextStyle(
                                          color: Color(0xffa6c0ae),
                                          fontSize: 12,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        game.detail,
                                        style: const TextStyle(
                                          color: Color(0xffd5bb83),
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.play_arrow_rounded,
                                  color: Color(0xffb8d9b3),
                                  size: 32,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  const Text(
                    'EN PREPARACIÓN',
                    style: TextStyle(
                      color: Color(0xffa6c0ae),
                      fontSize: 11,
                      fontFamily: 'monospace',
                      letterSpacing: 1.2,
                    ),
                  ),
                  for (final game in upcomingGames)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.lock_outline,
                        color: Color(0xff829590),
                      ),
                      title: Text(
                        game.title,
                        style: const TextStyle(color: Color(0xffa6c0ae)),
                      ),
                      subtitle: Text(
                        game.subtitle,
                        style: const TextStyle(color: Color(0xff829590)),
                      ),
                      onTap: () => _comingSoon(game.title),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF4F1EA),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x14000000),
                              blurRadius: 18,
                              offset: Offset(0, 8),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.all(9),
                        child: Image.asset('assets/illustrations/app_icon.png'),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'PausaBox',
                              style: TextStyle(
                                color: PausaColors.ink,
                                fontSize: 28,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -1,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Tu colección de minijuegos, sin complicarse.',
                              style: TextStyle(
                                color: Color(0xFF647087),
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton.filledTonal(
                        tooltip: 'Mi habitación',
                        onPressed: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute<void>(builder: (_) => const RoomPage()),
                          );
                          if (mounted) await _load();
                        },
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF4B5570),
                          minimumSize: const Size(46, 46),
                        ),
                        icon: const Icon(Icons.cottage_outlined),
                      ),
                      const SizedBox(width: 5),
                      ValueListenableBuilder<bool>(
                        valueListenable: MusicService.instance.enabled,
                        builder: (_, playing, __) => IconButton.filledTonal(
                          onPressed: _music,
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: const Color(0xFF4B5570),
                            minimumSize: const Size(46, 46),
                          ),
                          tooltip: playing ? 'Pausar música' : 'Activar música',
                          icon: Icon(
                            playing
                                ? Icons.music_note_rounded
                                : Icons.music_off_rounded,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_streakRoom != null) ...[
                    StreakBanner(room: _streakRoom!),
                    const SizedBox(height: 12),
                  ],
                  Text(
                    '${totalCompleted < 0 ? 0 : totalCompleted} niveles superados · ${availableGames.length} minijuegos',
                    style: const TextStyle(color: PausaColors.muted, fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 14),
                  _SectionHeader(
                    title: 'Tus juegos',
                    subtitle: 'Elige y continúa tu partida.',
                    trailing: '${availableGames.length} disponibles',
                  ),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, c) {
                      final width = c.maxWidth;
                      final columns = width >= 880 ? 4 : width >= 600 ? 3 : width >= 260 ? 2 : 1;
                      const spacing = 8.0;
                      final tileWidth =
                          (width - (columns - 1) * spacing) / columns;
                      return Wrap(
                        spacing: spacing,
                        runSpacing: spacing,
                        children: [
                          for (final game in availableGames)
                            SizedBox(
                              width: tileWidth,
                              child: _GameCover(
                                data: game,
                                onTap: actionFor(game.title),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text('Próximamente (${upcomingGames.length})', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    children: [
                      for (final game in upcomingGames)
                        ListTile(
                          dense: true,
                          leading: Icon(Icons.lock_outline, color: game.accent),
                          title: Text(game.title),
                          subtitle: Text(game.subtitle),
                          onTap: () => _comingSoon(game.title),
                        ),
                    ],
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

class _GameData {
  const _GameData({
    required this.title,
    required this.subtitle,
    required this.detail,
    required this.asset,
    required this.accent,
  });

  final String title;
  final String subtitle;
  final String detail;
  final String asset;
  final Color accent;
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.subtitle,
    required this.trailing,
  });

  final String title;
  final String subtitle;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: PausaColors.ink,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(color: Color(0xFF707B90), fontSize: 13),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: const Color(0xFFE5E0D6)),
          ),
          child: Text(
            trailing,
            style: const TextStyle(
              color: Color(0xFF5C6375),
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class _GameCover extends StatelessWidget {
  const _GameCover({required this.data, required this.onTap});

  final _GameData data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFEAE4D9)),
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: Image.asset('assets/illustrations/${data.asset}', width: 50, height: 56, fit: BoxFit.cover),
              ),
              const SizedBox(width: 7),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(data.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: PausaColors.ink, fontWeight: FontWeight.w900, fontSize: 12, height: 1.15)),
                  const SizedBox(height: 4),
                  Text(data.detail, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: data.accent, fontSize: 10, fontWeight: FontWeight.w700, height: 1.15)),
                ],
              )),
            ],
          ),
        ),
      ),
    );
  }
}

class _DifficultyOption extends StatelessWidget {
  const _DifficultyOption({
    required this.difficulty,
    required this.finished,
    required this.onTap,
  });

  final CatDifficulty difficulty;
  final int finished;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final iconColor = switch (difficulty) {
      CatDifficulty.easy => const Color(0xFF1D825B),
      CatDifficulty.medium => const Color(0xFF6553BD),
      CatDifficulty.hard => const Color(0xFFBE6444),
    };
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(19),
      child: InkWell(
        borderRadius: BorderRadius.circular(19),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: PausaColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 49,
                height: 49,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(15),
                ),
                alignment: Alignment.center,
                child: Text(
                  difficulty.emoji,
                  style: const TextStyle(fontSize: 24),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      difficulty.label,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      difficulty.rangeLabel,
                      style: const TextStyle(
                        fontSize: 11,
                        color: PausaColors.muted,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$finished niveles completados',
                      style: TextStyle(
                        fontSize: 11,
                        color: iconColor,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: iconColor, size: 26),
            ],
          ),
        ),
      ),
    );
  }
}
