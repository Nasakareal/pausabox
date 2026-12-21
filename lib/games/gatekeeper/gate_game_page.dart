import 'dart:async';
import '../../services/daily_play.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/music_service.dart';
import '../../services/rewarded_ads.dart';
import '../../services/product_analytics.dart';
import 'gate_ad_state.dart';
import 'gate_interstitial.dart';
import 'gate_model.dart';
import 'gate_portrait.dart';
import 'gate_progress.dart';
import 'gate_sound.dart';
import 'gate_visual_guide.dart';

const _navy = Color(0xFF111D34);
const _cream = Color(0xFFFFF8E9);
const _paper = Color(0xFFF5F6FA);
const _teal = Color(0xFF00BFA5);
const _coral = Color(0xFFE86B75);
const _muted = Color(0xFF77869A);

class GateGamePage extends StatefulWidget {
  const GateGamePage({super.key});

  @override
  State<GateGamePage> createState() => _GateGamePageState();
}

class _GateGamePageState extends State<GateGamePage> {
  final GateSound _sound = GateSound();
  final ScrollController _scrollController = ScrollController();
  GateProgress? _progress;
  GateCase? _visitor;
  bool _registryOpen = false;
  bool _bulletinShowing = false;
  bool _saving = false;
  bool _dayReport = false;
  _GateResult? _result;
  GateAdState? _adState;
  bool _adBusy = false;
  String? _visitorHint;
  String? _securityAdvice;
  bool _usedQuestion = false;
  bool _usedSecurity = false;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  @override
  void dispose() {
    unawaited(_sound.dispose());
    GateInterstitial.instance.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _restore() async {
    final progress = await GateProgress.load();
    final adState = await GateAdState.load(
      progress.day,
      progress.todayMistakes,
    );
    if (!mounted) return;
    final rules = GateGenerator.rulesFor(progress.day);
    final completed =
        progress.caseIndex >= rules.visitors && adState.hearts > 0;
    setState(() {
      _progress = progress;
      _adState = adState;
      _usedSecurity = adState.reportUsed;
      _dayReport = completed;
      _visitor = completed
          ? null
          : GateGenerator.generate(
              progress.day,
              progress.caseIndex >= rules.visitors
                  ? rules.visitors - 1
                  : progress.caseIndex,
            );
    });
    await adState.save();
    if (completed && adState.canShowInterstitial(DateTime.now())) {
      unawaited(GateInterstitial.instance.preload());
    }
    if (!completed && adState.hearts > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await GateVisualGuide.showOnFirstVisit(context, hospital: false);
        if (mounted) await _showBulletin();
      });
    }
  }

  Future<void> _music() async {
    final success = await MusicService.instance.toggle();
    if (!success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Agrega track_01.mp3 y track_02.mp3 a assets/audio/ para activar la música.',
          ),
        ),
      );
    }
  }

  Future<void> _showBulletin() async {
    if (!mounted || _bulletinShowing || _progress == null || _dayReport) return;
    _bulletinShowing = true;
    final rules = GateGenerator.rulesFor(_progress!.day);
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar boletín',
      barrierColor: const Color(0xCC060B13),
      transitionDuration: const Duration(milliseconds: 380),
      pageBuilder: (dialogContext, _, __) =>
          _bulletinDialog(dialogContext, rules),
      transitionBuilder: (_, animation, __, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutBack,
        );
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween(begin: .88, end: 1.0).animate(curved),
            alignment: Alignment.topCenter,
            child: child,
          ),
        );
      },
    );
    _bulletinShowing = false;
  }

  Future<void> _decide(bool permit) async {
    if (_saving || _adBusy || _result != null || _dayReport) return;
    final visitor = _visitor;
    final old = _progress;
    final state = _adState;
    if (visitor == null || old == null || state == null || state.hearts <= 0) {
      return;
    }
    unawaited(DailyPlay.record());
    final correct = permit == visitor.shouldAllow;
    final next = old.decide(correct: correct, admitted: permit);
    final nextState = correct ? state : state.mistake();
    unawaited(HapticFeedback.selectionClick());
    unawaited(_sound.play(permit));
    setState(() {
      _saving = true;
      _progress = next;
      _adState = nextState;
      _result = _GateResult(
        correct: correct,
        permit: permit,
        message:
            visitor.rejectionReason ??
            'Credencial y datos verificados. Acceso autorizado.',
      );
    });
    try {
      await next.save();
      await nextState.save();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo guardar el progreso. Revisa el almacenamiento del dispositivo.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _reviveWithAd() async {
    final state = _adState;
    if (_saving ||
        _adBusy ||
        state == null ||
        state.hearts > 0 ||
        state.reviveUsed) {
      return;
    }
    setState(() => _adBusy = true);
    final earned = await RewardedAds.instance.showRewarded();
    if (!mounted) return;
    if (earned) {
      final nextState = state.revive();
      setState(() => _adState = nextState);
      await nextState.save();
      if (!mounted) return;
      setState(() {
        _result = null;
        _adBusy = false;
      });
      _continue();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No se completó el anuncio. Puedes volver a intentarlo o reiniciar gratis.',
          ),
        ),
      );
    }
    if (mounted) setState(() => _adBusy = false);
  }

  Future<void> _askSecurityWithAd() async {
    final visitor = _visitor;
    final state = _adState;
    if (_saving ||
        _adBusy ||
        _result != null ||
        visitor == null ||
        state == null ||
        state.reportUsed ||
        state.hearts <= 0) {
      return;
    }
    setState(() => _adBusy = true);
    final earned = await RewardedAds.instance.showRewarded();
    if (!mounted) return;
    if (earned) {
      final next = state.claimReport();
      setState(() {
        _adState = next;
        _usedSecurity = true;
        _securityAdvice = _securityLineFor(visitor);
      });
      await next.save();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'El anuncio no se completó. La ayuda sigue disponible.',
          ),
        ),
      );
    }
    if (mounted) setState(() => _adBusy = false);
  }

  Future<void> _restartShift() async {
    final current = _progress;
    final state = _adState;
    if (_saving || _adBusy || current == null || state == null) return;
    final restarted = current.restartDay();
    final fresh = state.restartDay();
    setState(() {
      _saving = true;
      _progress = restarted;
      _adState = fresh;
      _visitor = GateGenerator.generate(restarted.day, 0);
      _dayReport = false;
      _result = null;
      _registryOpen = false;
      _visitorHint = null;
      _securityAdvice = null;
      _usedQuestion = false;
      _usedSecurity = fresh.reportUsed;
    });
    try {
      await restarted.save();
      await fresh.save();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (mounted) {
      _scrollToTop();
      unawaited(_showBulletin());
    }
  }

  void _askVisitor() {
    final visitor = _visitor;
    if (_saving ||
        _adBusy ||
        _result != null ||
        visitor == null ||
        _usedQuestion) {
      return;
    }
    unawaited(HapticFeedback.lightImpact());
    setState(() {
      _usedQuestion = true;
      _visitorHint = _hintFor(visitor);
    });
  }

  String _hintFor(GateCase entry) {
    final mainIssue = entry.issues.isEmpty
        ? GateIssue.none
        : entry.issues.first;
    switch (mainIssue) {
      case GateIssue.none:
        return 'Responde con seguridad y no se contradice. A simple vista, todo parece estar en orden.';
      case GateIssue.noBadge:
        return 'Dice que olvidó su credencial y que esperaba pasar solo con su nombre.';
      case GateIssue.notRegistered:
        return 'Al preguntarle su folio, duda y no lo recuerda con precisión.';
      case GateIssue.nameMismatch:
        return 'Al repetirle el nombre del gafete, tarda demasiado en confirmarlo.';
      case GateIssue.expiredBadge:
        return 'Reconoce que su credencial es del periodo pasado y aún no la renueva.';
      case GateIssue.wrongGroup:
        return 'Menciona un grupo distinto al que aparece en la credencial.';
      case GateIssue.suspended:
        return 'Se pone nervioso cuando le dices que revisarás su situación en el registro.';
      case GateIssue.photoMismatch:
        return 'Evita que compares demasiado tiempo la foto con su cara.';
      case GateIssue.alternateEntrance:
        return 'Comenta que normalmente su grupo entra por otra puerta del plantel.';
      case GateIssue.wrongRole:
        return 'Su explicación sobre el puesto o categoría que trae el gafete no coincide del todo.';
      case GateIssue.dailyClearance:
        return 'Asegura que hoy sí le dieron acceso, pero no trae otra constancia.';
      case GateIssue.missingVisitorPass:
        return 'Dice que venía con prisa y no pasó primero por recepción.';
      case GateIssue.guardianLink:
        return 'Da el nombre de un alumno distinto al que está ligado en el control familiar.';
      case GateIssue.deliveryOrder:
        return 'La entrega que menciona no coincide con la orden que aparece registrada.';
      case GateIssue.appointmentMismatch:
        return 'Trae un pase válido, pero su cita parece programada para otra jornada.';
      case GateIssue.accessArea:
        return 'El motivo que menciona no coincide con el área autorizada en su pase.';
      case GateIssue.authorizationCode:
        return 'Cuando le pides el código de control, lo dice diferente al del documento.';
      case GateIssue.expiredPass:
        return 'Su pase de visita ya no está vigente para el día de hoy.';
    }
  }

  String _securityLineFor(GateCase entry) {
    if (entry.shouldAllow) {
      return 'Seguridad revisó el caso y no detectó incidencias adicionales. Si tus documentos coinciden, puedes permitir el acceso.';
    }
    final mainIssue = entry.issues.isEmpty ? entry.issue : entry.issues.first;
    switch (mainIssue) {
      case GateIssue.noBadge:
        return 'Seguridad recomienda negar el acceso: sin identificación no puede ingresar.';
      case GateIssue.notRegistered:
        return 'Seguridad no encontró el folio en el padrón. Recomienda negar el acceso y canalizar a administración.';
      case GateIssue.nameMismatch:
      case GateIssue.photoMismatch:
        return 'Seguridad detecta inconsistencias de identidad. Recomienda negar el acceso.';
      case GateIssue.expiredBadge:
      case GateIssue.expiredPass:
        return 'Seguridad confirma que el documento está vencido. Recomienda negar el acceso.';
      case GateIssue.suspended:
      case GateIssue.dailyClearance:
        return 'Seguridad confirma restricción en el sistema del día. Recomienda negar el acceso.';
      case GateIssue.alternateEntrance:
        return 'Seguridad indica que debe ingresar por otro punto de acceso, no por esta portería.';
      default:
        return 'Seguridad ve una irregularidad suficiente para detener el acceso hasta aclarar el registro.';
    }
  }

  void _continue() {
    final progress = _progress;
    if (_saving ||
        _adBusy ||
        progress == null ||
        (_adState?.hearts ?? 0) == 0) {
      return;
    }
    final rules = GateGenerator.rulesFor(progress.day);
    setState(() {
      _result = null;
      _registryOpen = false;
      _visitorHint = null;
      _securityAdvice = null;
      _usedQuestion = false;
      _usedSecurity = _adState?.reportUsed ?? false;
      if (progress.caseIndex >= rules.visitors) {
        _dayReport = true;
        _visitor = null;
      } else {
        _visitor = GateGenerator.generate(progress.day, progress.caseIndex);
      }
    });
    if (_dayReport && _adState?.canShowInterstitial(DateTime.now()) == true) {
      unawaited(GateInterstitial.instance.preload());
    }
    _scrollToTop();
  }

  Future<void> _nextDay() async {
    final current = _progress;
    final state = _adState;
    if (_saving || _adBusy || current == null || state == null) return;
    setState(() => _saving = true);
    unawaited(
      ProductAnalytics.instance.track('game_complete', game: 'porteria'),
    );
    RewardedAds.instance.recordOrganicCompletion();
    var updatedState = state;
    if (state.canShowInterstitial(DateTime.now()) && RewardedAds.instance.canShowOrganicInterstitial) {
      final shown = await GateInterstitial.instance.showIfReady();
      unawaited(
        ProductAnalytics.instance.track(
          shown ? 'interstitial_shown' : 'interstitial_unavailable',
          game: 'porteria',
        ),
      );
      if (shown) {
        RewardedAds.instance.recordExternalInterstitialShown();
        updatedState = state.markInterstitial(DateTime.now());
        await updatedState.save();
      }
    }
    if (!mounted) return;
    final next = current.nextDay();
    final nextAdState = updatedState.nextDay(next.day);
    setState(() {
      _progress = next;
      _adState = nextAdState;
      _dayReport = false;
      _result = null;
      _registryOpen = false;
      _visitorHint = null;
      _securityAdvice = null;
      _usedQuestion = false;
      _usedSecurity = false;
      _visitor = GateGenerator.generate(next.day, 0);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _showBulletin());
    _scrollToTop();
    try {
      await next.save();
      await nextAdState.save();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('El nuevo día no se pudo guardar.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _scrollToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress;
    return Scaffold(
      backgroundColor: const Color(0xFF0B1426),
      body: SafeArea(
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.25),
          ),
          child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: progress == null
                ? const Center(child: CircularProgressIndicator(color: _teal))
                : SingleChildScrollView(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(18, 13, 18, 40),
                    child: Column(
                      children: [
                        _topBar(),
                        const SizedBox(height: 22),
                        _heading(progress),
                        const SizedBox(height: 12),
                        _heartBar(),
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton.icon(
                            key: const Key('school-guide-button'),
                            onPressed: () =>
                                GateVisualGuide.open(context, hospital: false),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFFFD47A),
                              side: const BorderSide(color: Color(0xFF837353)),
                            ),
                            icon: const Icon(Icons.menu_book_rounded, size: 18),
                            label: const Text(
                              'GUÍA VISUAL Y EJEMPLOS',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (_dayReport)
                          _summary(progress)
                        else ...[
                          if (progress.day == 1 && progress.caseIndex < 3) ...[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFF16433F),
                                border: Border.all(
                                  color: const Color(0xFF41D6B6),
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'TUTORIAL RÁPIDO',
                                    style: TextStyle(
                                      color: Color(0xFFFFDB85),
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    '1. Foto y nombre.  2. Credencial y fechas.  '
                                    '3. Padrón escolar.  4. Permisos.  5. Permitir o negar.',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: () => GateVisualGuide.open(
                                      context,
                                      hospital: false,
                                    ),
                                    icon: const Icon(
                                      Icons.help_outline_rounded,
                                    ),
                                    label: const Text('VER GUÍA VISUAL'),
                                    style: TextButton.styleFrom(
                                      foregroundColor: const Color(0xFFFFDB85),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          _documentTray(GateGenerator.rulesFor(progress.day)),
                          const SizedBox(height: 14),
                          if (_visitor != null) ...[
                            _person(_visitor!),
                            const SizedBox(height: 14),
                            _badge(_visitor!),
                            if (_visitor!.visitor.role == GateRole.guardian ||
                                _visitor!.visitor.role == GateRole.vendor) ...[
                              const SizedBox(height: 14),
                              _visitorPass(_visitor!),
                            ],
                            const SizedBox(height: 14),
                            _registry(_visitor!),
                            const SizedBox(height: 16),
                            if (_result != null)
                              _resultCard(_result!, _visitor!)
                            else if ((_adState?.hearts ?? 3) == 0)
                              _defeatCard()
                            else
                              _actions(),
                          ],
                        ],
                        const SizedBox(height: 22),
                      ],
                    ),
                  ),
          ),
          ),
        ),
      ),
    );
  }

  Widget _heartBar() {
    final state = _adState;
    if (state == null || _dayReport) return const SizedBox.shrink();
    return Container(
      key: const Key('school-hearts'),
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
      decoration: BoxDecoration(
        color: const Color(0xFF172538),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF344257)),
      ),
      child: Row(
        children: [
          const Text(
            'Oportunidades',
            style: TextStyle(
              color: Color(0xFFE3E8EF),
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          const Spacer(),
          for (var i = 0; i < 3; i++) ...[
            Icon(
              i < state.hearts
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              size: 24,
              color: i < state.hearts
                  ? const Color(0xFFF17386)
                  : const Color(0xFF6B7583),
            ),
            const SizedBox(width: 5),
          ],
        ],
      ),
    );
  }

  Widget _defeatCard() => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: const Color(0xFF382436),
      border: Border.all(color: const Color(0xFFB56A7A)),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      children: [
        const Icon(
          Icons.favorite_border_rounded,
          color: Color(0xFFFF9DAB),
          size: 42,
        ),
        const SizedBox(height: 10),
        const Text(
          'Se acabaron las oportunidades',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          RewardedAds.instance.isSupported && _adState?.reviveUsed == false
              ? 'Puedes recuperar un corazón con un anuncio o volver a empezar el turno sin pagar.'
              : 'Puedes volver a empezar el turno gratis, sin tiempo de espera.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFFE5C7D1), fontSize: 12),
        ),
        const SizedBox(height: 16),
        if (_adState?.reviveUsed == false &&
            RewardedAds.instance.isSupported) ...[
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const Key('school-revive-ad'),
              onPressed: _adBusy || _saving ? null : _reviveWithAd,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFFDB96),
                foregroundColor: _navy,
              ),
              icon: const Icon(Icons.ondemand_video_rounded),
              label: Text(
                _adBusy ? 'Cargando anuncio...' : 'VER ANUNCIO · +1 CORAZÓN',
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        TextButton.icon(
          key: const Key('school-restart-shift'),
          onPressed: _saving || _adBusy ? null : _restartShift,
          icon: const Icon(Icons.replay_rounded),
          label: const Text('REINICIAR TURNO GRATIS'),
          style: TextButton.styleFrom(foregroundColor: Colors.white),
        ),
      ],
    ),
  );

  Widget _topBar() => Row(
    children: [
      IconButton.filledTonal(
        onPressed: () => Navigator.of(context).pop(),
        style: IconButton.styleFrom(
          backgroundColor: const Color(0xFF22324B),
          foregroundColor: Colors.white,
        ),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      const SizedBox(width: 10),
      const Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '¿QUIÉN PASA?',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                letterSpacing: 0.35,
              ),
            ),
            Text(
              'ESCUELA · PORTERÍA',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: Color(0xFF90A1BD),
                letterSpacing: 1.8,
              ),
            ),
          ],
        ),
      ),
      IconButton.filledTonal(
        key: const Key('school-visual-guide'),
        tooltip: 'GUÍA VISUAL · Ejemplos paso a paso',
        onPressed: () => GateVisualGuide.open(context, hospital: false),
        style: IconButton.styleFrom(
          backgroundColor: const Color(0xFF136C65),
          foregroundColor: Colors.white,
        ),
        icon: const Icon(Icons.help_outline_rounded),
      ),
      const SizedBox(width: 4),
      IconButton.filledTonal(
        tooltip: 'Abrir boletín del día',
        onPressed: _showBulletin,
        style: IconButton.styleFrom(
          backgroundColor: const Color(0xFF3A3429),
          foregroundColor: const Color(0xFFFFDDA4),
        ),
        icon: const Icon(Icons.menu_book_rounded),
      ),
      const SizedBox(width: 7),
      ValueListenableBuilder<bool>(
        valueListenable: MusicService.instance.enabled,
        builder: (_, playing, __) => IconButton.filledTonal(
          tooltip: playing ? 'Pausar música' : 'Activar música',
          onPressed: _music,
          style: IconButton.styleFrom(
            backgroundColor: const Color(0xFF22324B),
            foregroundColor: Colors.white,
          ),
          icon: Icon(
            playing ? Icons.music_note_rounded : Icons.music_off_rounded,
          ),
        ),
      ),
    ],
  );

  Widget _heading(GateProgress progress) {
    final total = GateGenerator.rulesFor(progress.day).visitors;
    final done = progress.caseIndex.clamp(0, total);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: _teal.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'DÍA ${progress.day}',
                style: const TextStyle(
                  color: Color(0xFF61E7D4),
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                  letterSpacing: 0.9,
                ),
              ),
            ),
            const Spacer(),
            const Icon(Icons.stars_rounded, size: 19, color: Color(0xFFF7CB79)),
            const SizedBox(width: 5),
            Text(
              '${progress.points} pts',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 13),
        Text(
          _dayReport ? 'Turno completado' : '¿Le das acceso?',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 29,
            height: 1.06,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'ETAPA ${GateGenerator.rulesFor(progress.day).chapterNumber}  ·  ${GateGenerator.rulesFor(progress.day).chapter}',
          style: const TextStyle(
            color: Color(0xFFF2C67C),
            fontSize: 10,
            fontWeight: FontWeight.w900,
            letterSpacing: .8,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          _dayReport
              ? 'La jornada terminó. Revisa tu reporte antes de abrir mañana.'
              : 'Lee las reglas, inspecciona la credencial y decide.',
          style: const TextStyle(color: Color(0xFFB3C0D3), fontSize: 13),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(30),
                child: LinearProgressIndicator(
                  minHeight: 7,
                  value: total == 0 ? 0 : done / total,
                  color: _teal,
                  backgroundColor: const Color(0xFF25344C),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '$done / $total',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _documentTray(GateRules rules) => Material(
    color: const Color(0xFF151F2D),
    borderRadius: BorderRadius.circular(13),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: _showBulletin,
      child: Container(
        padding: const EdgeInsets.fromLTRB(13, 10, 12, 10),
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFF34465B)),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 42,
              decoration: BoxDecoration(
                color: _cream,
                border: Border.all(color: const Color(0xFFC9B891)),
                boxShadow: const [
                  BoxShadow(color: Color(0x55000000), offset: Offset(2, 3)),
                ],
              ),
              child: const Icon(
                Icons.description_rounded,
                color: Color(0xFF8E4C42),
                size: 21,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'BANDEJA DE DOCUMENTOS',
                    style: TextStyle(
                      color: Color(0xFF8495A9),
                      fontSize: 9,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Boletín del día ${rules.day} · Etapa ${rules.chapterNumber}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            const Text(
              'ABRIR',
              style: TextStyle(
                color: Color(0xFFF2C67C),
                fontSize: 10,
                letterSpacing: .8,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(width: 5),
            const Icon(
              Icons.open_in_new_rounded,
              color: Color(0xFFF2C67C),
              size: 17,
            ),
          ],
        ),
      ),
    ),
  );

  Widget _bulletinDialog(
    BuildContext dialogContext,
    GateRules rules,
  ) => SafeArea(
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Material(
            color: _cream,
            elevation: 24,
            shadowColor: Colors.black,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(painter: _BulletinPaperPainter()),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(24, 22, 24, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 45,
                                  height: 45,
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: const Color(0xFF8E4C42),
                                      width: 2,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.school_rounded,
                                    color: Color(0xFF8E4C42),
                                    size: 28,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'INSTITUTO NUEVA AURORA',
                                        style: TextStyle(
                                          color: _navy,
                                          fontSize: 11,
                                          letterSpacing: 1.4,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      const Text(
                                        'BOLETÍN DE PORTERÍA',
                                        style: TextStyle(
                                          color: Color(0xFF8E4C42),
                                          fontSize: 16,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      Text(
                                        'ORDEN VIGENTE · DÍA ${rules.day} · ${rules.chapter}',
                                        style: const TextStyle(
                                          color: Color(0xFF777064),
                                          fontSize: 9,
                                          letterSpacing: 1,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 17),
                            const Divider(
                              color: Color(0xFFB7A985),
                              thickness: 1.2,
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'ORDEN DEL DÍA',
                              style: TextStyle(
                                color: _navy,
                                fontSize: 12,
                                letterSpacing: 1.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 10),
                            for (var i = 0; i < rules.instructions.length; i++)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 22,
                                      height: 22,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        border: Border.all(
                                          color: const Color(0xFF8E4C42),
                                        ),
                                      ),
                                      child: Text(
                                        '${i + 1}',
                                        style: const TextStyle(
                                          color: Color(0xFF8E4C42),
                                          fontSize: 10,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        rules.instructions[i],
                                        style: const TextStyle(
                                          color: Color(0xFF34332F),
                                          height: 1.35,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Transform.rotate(
                                  angle: -.08,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: const Color(0xFF9B5148),
                                        width: 2,
                                      ),
                                    ),
                                    child: const Text(
                                      'LECTURA OBLIGATORIA',
                                      style: TextStyle(
                                        color: Color(0xFF9B5148),
                                        fontSize: 9,
                                        letterSpacing: 1,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '${rules.visitors} VISITAS',
                                  style: const TextStyle(
                                    color: Color(0xFF777064),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: () =>
                                  Navigator.of(dialogContext).pop(),
                              style: FilledButton.styleFrom(
                                backgroundColor: _navy,
                                foregroundColor: Colors.white,
                                shape: const RoundedRectangleBorder(),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 15,
                                ),
                              ),
                              icon: const Icon(Icons.check_rounded),
                              label: const Text(
                                'INICIAR INSPECCIÓN',
                                style: TextStyle(
                                  letterSpacing: .8,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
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

  Widget _person(GateCase visitor) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2D4B5E), Color(0xFF172D43)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF42647A)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/illustrations/gate_school_bg.png',
              fit: BoxFit.cover,
            ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xD819293C),
                    Color(0xCC0E2031),
                    Color(0xC10C1725),
                  ],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
              ),
            ),
          ),
          Positioned.fill(child: CustomPaint(painter: _GateWindowPainter())),
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 8, 15, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                SizedBox(
                  width: 110,
                  height: 134,
                  child: GatePortrait(
                    key: ValueKey('visitor-${visitor.day}-${visitor.index}'),
                    face: visitor.visitor.face,
                    animated: true,
                    rejected: _result?.permit == false,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          visitor.visitor.role == GateRole.student
                              ? 'UN ESTUDIANTE EN LA ENTRADA'
                              : 'PERSONA SOLICITANDO ACCESO',
                          style: TextStyle(
                            color: Color(0xFF9CCBDD),
                            fontSize: 10,
                            letterSpacing: 1.6,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          visitor.visitor.spokenName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          _visitorSpeech(visitor),
                          style: const TextStyle(
                            color: Color(0xFFD3E1EC),
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 9,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xFF101A25),
                    Color(0xFF4D6170),
                    Color(0xFF101A25),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _badge(GateCase visitor) {
    final v = visitor.visitor;
    if (!v.hasBadge) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 25, horizontal: 18),
        decoration: BoxDecoration(
          color: const Color(0xFF24334A),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFF475875)),
        ),
        child: const Column(
          children: [
            Icon(Icons.badge_outlined, size: 41, color: Color(0xFFB9C5D9)),
            SizedBox(height: 8),
            Text(
              'NO PRESENTÓ CREDENCIAL',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                letterSpacing: 1,
                fontSize: 12,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Dice haber olvidado su gafete.',
              style: TextStyle(color: Color(0xFFBEC9D8), fontSize: 12),
            ),
          ],
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF4F5F8),
        borderRadius: BorderRadius.circular(21),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 15,
            offset: Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF397E9E), Color(0xFF245675)],
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.school_rounded, size: 22, color: Colors.white),
                const SizedBox(width: 9),
                const Expanded(
                  child: Text(
                    'INSTITUTO NUEVA AURORA',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.45,
                    ),
                  ),
                ),
                Text(
                  v.badgeRole.label,
                  style: const TextStyle(
                    color: Color(0xFFCAEBF4),
                    fontWeight: FontWeight.w800,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(15),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 93,
                  height: 111,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDFE9F0),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFCBD9E4)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: GatePortrait(face: v.badgeFace, compact: true),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _dataRow('NOMBRE', v.badgeName),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(child: _dataRow('FOLIO', v.badgeId)),
                          _dataRow(
                            v.role == GateRole.student ? 'GRUPO' : 'TIPO',
                            v.role == GateRole.student
                                ? v.badgeGroup
                                : v.badgeRole.label,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _dataRow('VIGENTE HASTA', 'DÍA ${v.validThrough}'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _visitorSpeech(GateCase entry) {
    final phrases = switch (entry.visitor.role) {
      GateRole.student => [
        '«Buenos días, vengo a clases».',
        '«Ya empezó la primera hora».',
        '«¿Puedo entrar? Mi grupo me espera».',
        '«Traigo mis útiles. ¿Todo en orden?».',
        '«No quiero llegar tarde otra vez».',
      ],
      GateRole.staff => [
        '«Tengo turno en mi departamento».',
        '«Vengo a cubrir una clase».',
        '«Hoy me corresponde la guardia».',
        '«Me esperan en administración».',
      ],
      GateRole.guardian => [
        '«Vengo por un alumno; tengo autorización».',
        '«Me citaron en la escuela».',
        '«¿Puede verificar mis documentos?».',
        '«Necesito pasar a hablar con dirección».',
      ],
      GateRole.vendor => [
        '«Traigo una entrega solicitada».',
        '«Vengo de parte del distribuidor».',
        '«La orden de compra está en mi pase».',
        '«¿A dónde dejo el material?».',
      ],
    };
    return phrases[(entry.day * 3 + entry.index) % phrases.length];
  }

  Widget _visitorPass(GateCase entry) {
    final v = entry.visitor;
    final isGuardian = v.role == GateRole.guardian;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1CF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD8AE69), width: 2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 8,
            offset: Offset(2, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isGuardian
                    ? Icons.family_restroom_rounded
                    : Icons.local_shipping_rounded,
                color: const Color(0xFF895C30),
                size: 24,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  isGuardian
                      ? 'PASE DE VISITA FAMILIAR'
                      : 'ORDEN DE ENTREGA Y ACCESO',
                  style: const TextStyle(
                    color: Color(0xFF513F2D),
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                ),
              ),
              const Icon(
                Icons.verified_outlined,
                color: Color(0xFFAB7746),
                size: 20,
              ),
            ],
          ),
          const Divider(height: 22, color: Color(0xFFCBA97A)),
          if (!v.hasPass)
            const Text(
              'NO PRESENTÓ PASE DE VISITA',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: Color(0xFFAD4848),
              ),
            )
          else ...[
            Text(
              isGuardian
                  ? 'PERSONA: ${v.badgeName}'
                  : 'EMPRESA: ${v.passCompany}',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: Color(0xFF483827),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 9),
            Wrap(
              spacing: 16,
              runSpacing: 10,
              children: [
                _passDatum(
                  isGuardian ? 'ALUMNO A CARGO' : 'ORDEN DE COMPRA',
                  isGuardian ? v.passHostId : v.passDeliveryCode,
                ),
                _passDatum('CITA', 'DÍA ${v.passAppointmentDay}'),
                _passDatum('ÁREA AUTORIZADA', v.passArea),
                _passDatum('CÓDIGO DE CONTROL', v.passCode),
                _passDatum('VIGENCIA', 'DÍA ${v.passValidThrough}'),
              ],
            ),
          ],
          const SizedBox(height: 11),
          const Text(
            'DOCUMENTO DE CONTROL · VALIDAR CONTRA EL REGISTRO',
            style: TextStyle(
              color: Color(0xFF8D795D),
              fontSize: 9,
              letterSpacing: 0.6,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _passDatum(String label, String value) => SizedBox(
    width: 146,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF997950),
            fontWeight: FontWeight.w900,
            fontSize: 9,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Color(0xFF4F3D2B),
            fontWeight: FontWeight.w900,
            fontSize: 12,
          ),
        ),
      ],
    ),
  );

  Widget _dataRow(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(
          color: _muted,
          fontSize: 9,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.15,
        ),
      ),
      const SizedBox(height: 2),
      Text(
        value,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: _navy,
          fontSize: 13.5,
          fontWeight: FontWeight.w900,
        ),
      ),
    ],
  );

  Widget _registry(GateCase visitor) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _paper,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: const Color(0xFFE7E9F1)),
      ),
      child: Column(
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => setState(() => _registryOpen = !_registryOpen),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
                child: Row(
                  children: [
                    const Icon(
                      Icons.menu_book_rounded,
                      color: Color(0xFF385D8F),
                      size: 23,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            visitor.visitor.role == GateRole.student
                                ? 'Padrón oficial de alumnos'
                                : 'Registro autorizado de accesos',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              color: _navy,
                              fontSize: 13,
                            ),
                          ),
                          const Text(
                            'Identidades y permisos del día',
                            style: TextStyle(color: _muted, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      _registryOpen ? Icons.expand_less : Icons.expand_more,
                      color: const Color(0xFF385D8F),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_registryOpen) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              child: Column(
                children: [
                  for (final record in visitor.registry)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: _rosterRow(record, visitor),
                    ),
                  if (visitor.day <= 2 &&
                      visitor.visitor.hasBadge &&
                      visitor.student == null)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 7),
                      child: Row(
                        children: [
                          Icon(
                            Icons.search_off_rounded,
                            size: 18,
                            color: _coral,
                          ),
                          SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              'Matrícula consultada: SIN RESULTADOS',
                              style: TextStyle(
                                color: Color(0xFFC75566),
                                fontWeight: FontWeight.w800,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _rosterRow(GateStudent record, GateCase entry) {
    final matches =
        record.id == entry.visitor.badgeId &&
        entry.visitor.hasBadge &&
        entry.day <= 2;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: matches ? const Color(0xFFE2F6F0) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: matches ? const Color(0xFFA0DBC7) : const Color(0xFFE4E8EF),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _navy,
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${record.id}  ·  ${record.role.label}  ·  ${record.group}',
                  style: const TextStyle(
                    color: Color(0xFF5F7283),
                    fontSize: 10.5,
                  ),
                ),
                if (entry.rules.checkDailyClearance) ...[
                  const SizedBox(height: 3),
                  Text(
                    record.clearedToday
                        ? 'LISTA DIARIA: HABILITADO'
                        : 'LISTA DIARIA: NO HABILITADO',
                    style: TextStyle(
                      color: record.clearedToday
                          ? const Color(0xFF21856C)
                          : const Color(0xFFC34E52),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
                if (record.role == GateRole.guardian ||
                    record.role == GateRole.vendor) ...[
                  const SizedBox(height: 3),
                  Text(
                    record.role == GateRole.guardian
                        ? 'ALUMNO VINCULADO: ${record.hostId}'
                        : 'EMPRESA: ${record.company}',
                    style: const TextStyle(
                      color: Color(0xFF5F7283),
                      fontSize: 10,
                    ),
                  ),
                  Text(
                    'ÁREA: ${record.area}  ·  CÓDIGO: ${record.referenceCode}',
                    style: const TextStyle(
                      color: Color(0xFF5F7283),
                      fontSize: 10,
                    ),
                  ),
                  if (record.role == GateRole.vendor)
                    Text(
                      'ORDEN: ${record.deliveryCode}',
                      style: const TextStyle(
                        color: Color(0xFF5F7283),
                        fontSize: 10,
                      ),
                    ),
                ],
              ],
            ),
          ),
          if (entry.rules.checkStatus)
            Text(
              record.active ? 'ACTIVO' : 'SUSPENDIDO',
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w900,
                color: record.active
                    ? const Color(0xFF20896D)
                    : const Color(0xFFD54A5B),
              ),
            ),
        ],
      ),
    );
  }

  Widget _actions() => Container(
    padding: const EdgeInsets.fromLTRB(12, 11, 12, 13),
    decoration: BoxDecoration(
      color: const Color(0xFF101821),
      border: Border.all(color: const Color(0xFF3A4652)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x66000000),
          blurRadius: 12,
          offset: Offset(0, 7),
        ),
      ],
    ),
    child: Column(
      children: [
        const Row(
          children: [
            Icon(Icons.gavel_rounded, color: Color(0xFF8394A5), size: 15),
            SizedBox(width: 7),
            Text(
              'MESA DE SELLOS',
              style: TextStyle(
                color: Color(0xFF8394A5),
                fontSize: 9,
                letterSpacing: 1.4,
                fontWeight: FontWeight.w900,
              ),
            ),
            Spacer(),
            Text(
              'DECISIÓN FINAL',
              style: TextStyle(
                color: Color(0xFF59697B),
                fontSize: 8,
                letterSpacing: 1,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_progress?.day == 1) ...[
          const Text(
            'Compara la credencial con el padrón antes de decidir.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFFB8C6D8), fontSize: 11),
          ),
          const SizedBox(height: 11),
        ],
        Row(
          children: [
            Expanded(
              child: _supportButton(
                label: _usedQuestion ? 'Ya preguntaste' : 'Preguntar',
                icon: Icons.question_answer_rounded,
                accent: const Color(0xFF8AD3FF),
                enabled: !_usedQuestion,
                onPressed: _askVisitor,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _supportButton(
                label: _usedSecurity
                    ? 'Informe utilizado'
                    : 'Informe · ver anuncio',
                icon: Icons.support_agent_rounded,
                accent: const Color(0xFFFFC978),
                enabled:
                    !_usedSecurity &&
                    !_adBusy &&
                    RewardedAds.instance.isSupported,
                onPressed: _askSecurityWithAd,
              ),
            ),
          ],
        ),
        if (_visitorHint != null) ...[
          const SizedBox(height: 10),
          _insightCard(
            icon: Icons.question_answer_rounded,
            title: 'Lo que te respondió',
            body: _visitorHint!,
            accent: const Color(0xFF8AD3FF),
          ),
        ],
        if (_securityAdvice != null) ...[
          const SizedBox(height: 10),
          _insightCard(
            icon: Icons.support_agent_rounded,
            title: 'Reporte de seguridad',
            body: _securityAdvice!,
            accent: const Color(0xFFFFC978),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _choiceButton(
                label: 'NEGAR',
                stamp: 'DENEGADO',
                icon: Icons.block_rounded,
                color: _coral,
                onPressed: () => _decide(false),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: _choiceButton(
                label: 'DEJAR PASAR',
                stamp: 'APROBADO',
                icon: Icons.how_to_reg_rounded,
                color: _teal,
                onPressed: () => _decide(true),
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _supportButton({
    required String label,
    required IconData icon,
    required Color accent,
    required bool enabled,
    required VoidCallback onPressed,
  }) => Opacity(
    opacity: enabled ? 1 : 0.72,
    child: Material(
      color: const Color(0xFF172432),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: enabled && !_saving ? onPressed : null,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: enabled
                  ? accent.withValues(alpha: .65)
                  : const Color(0xFF48586A),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: accent),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: enabled ? Colors.white : const Color(0xFF9AA7B6),
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _insightCard({
    required IconData icon,
    required String title,
    required String body,
    required Color accent,
  }) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFF182432),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: accent.withValues(alpha: .55)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: .16),
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Icon(icon, color: accent, size: 18),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                body,
                style: const TextStyle(
                  color: Color(0xFFC4D0DE),
                  fontSize: 11.5,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _choiceButton({
    required String label,
    required String stamp,
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
  }) => Material(
    color: _saving ? const Color(0xFF66717A) : color,
    elevation: _saving ? 0 : 5,
    shadowColor: color,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: _saving ? null : onPressed,
      child: SizedBox(
        height: 72,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: _navy),
                const SizedBox(width: 6),
                Text(
                  stamp,
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 12,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              label,
              style: TextStyle(
                color: _navy.withValues(alpha: .70),
                fontSize: 8,
                letterSpacing: .8,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _resultCard(_GateResult result, GateCase visitor) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: result.correct ? const Color(0xFF163F3D) : const Color(0xFF4B293B),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: result.correct
            ? const Color(0xFF2F9585)
            : const Color(0xFFE47887),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              result.correct
                  ? Icons.verified_rounded
                  : Icons.error_outline_rounded,
              color: result.correct
                  ? const Color(0xFF79EFCE)
                  : const Color(0xFFFFAAB3),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                result.correct ? '¡DECISIÓN CORRECTA!' : 'REVISIÓN INCORRECTA',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            Text(
              result.correct ? '+100' : '−30',
              style: TextStyle(
                color: result.correct
                    ? const Color(0xFF79EFCE)
                    : const Color(0xFFFFB1B9),
                fontSize: 15,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        Text(
          result.message,
          style: const TextStyle(
            fontSize: 13,
            color: Color(0xFFE6EDF2),
            height: 1.35,
          ),
        ),
        if (!result.correct) ...[
          const SizedBox(height: 6),
          Text(
            'La decisión correcta era ${visitor.shouldAllow ? "DEJAR PASAR" : "NEGAR"}.',
            style: const TextStyle(
              color: Color(0xFFFFC8CC),
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
        const SizedBox(height: 16),
        if ((_adState?.hearts ?? 3) <= 0)
          _defeatCard()
        else
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _saving ? null : _continue,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: _navy,
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
              icon: const Icon(Icons.arrow_forward_rounded),
              label: Text(
                _progress!.caseIndex >=
                        GateGenerator.rulesFor(_progress!.day).visitors
                    ? 'VER REPORTE DEL TURNO'
                    : 'SIGUIENTE ESTUDIANTE',
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 12,
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _summary(GateProgress progress) {
    final total = GateGenerator.rulesFor(progress.day).visitors;
    final accuracy = total == 0
        ? 0
        : (progress.todayCorrect * 100 / total).round();
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(25),
      ),
      padding: const EdgeInsets.all(23),
      child: Column(
        children: [
          Container(
            width: 83,
            height: 83,
            decoration: BoxDecoration(
              color: const Color(0xFFE4F8F1),
              borderRadius: BorderRadius.circular(25),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.assignment_turned_in_rounded,
              size: 49,
              color: Color(0xFF208E81),
            ),
          ),
          const SizedBox(height: 15),
          Text(
            '¡Terminaste el día ${progress.day}!',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _navy,
              fontWeight: FontWeight.w900,
              fontSize: 22,
            ),
          ),
          const SizedBox(height: 7),
          const Text(
            'La escuela cerró su turno de acceso.',
            style: TextStyle(color: _muted, fontSize: 13),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: _stat('${progress.todayCorrect}/$total', 'ACERTADAS'),
              ),
              const SizedBox(width: 8),
              Expanded(child: _stat('$accuracy%', 'PRECISIÓN')),
              const SizedBox(width: 8),
              Expanded(child: _stat('${progress.todayMistakes}', 'ERRORES')),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Puntuación total: ${progress.points} pts',
            style: const TextStyle(color: _navy, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 23),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _saving ? null : _nextDay,
              icon: const Icon(Icons.wb_sunny_rounded),
              label: Text(
                'ABRIR EL DÍA ${progress.day + 1}',
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF208E81),
                padding: const EdgeInsets.symmetric(vertical: 17),
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Los días se generan automáticamente. No hay un último nivel.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _muted, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _stat(String value, String label) => Container(
    padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 2),
    decoration: BoxDecoration(
      color: const Color(0xFFF1F5F8),
      borderRadius: BorderRadius.circular(13),
    ),
    child: Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: _navy,
            fontSize: 19,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: const TextStyle(
            color: _muted,
            fontSize: 9,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );
}

class _GateResult {
  const _GateResult({
    required this.correct,
    required this.permit,
    required this.message,
  });

  final bool correct;
  final bool permit;
  final String message;
}

class _GateWindowPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = const Color(0x1628D8C0)
      ..strokeWidth = 1;
    for (var x = 18.0; x < size.width; x += 34) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 18.0; y < size.height; y += 30) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final glow = Paint()
      ..shader =
          const RadialGradient(
            colors: [Color(0x2A72E7D5), Color(0x0072E7D5)],
          ).createShader(
            Rect.fromCircle(
              center: Offset(size.width * .25, size.height * .40),
              radius: size.width * .45,
            ),
          );
    canvas.drawRect(Offset.zero & size, glow);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BulletinPaperPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = const Color(0x105B554A)
      ..strokeWidth = 1;
    for (var y = 16.0; y < size.height; y += 18) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    final fold = Paint()
      ..shader = const LinearGradient(
        colors: [
          Color(0x00FFFFFF),
          Color(0x20FFFFFF),
          Color(0x12000000),
          Color(0x00FFFFFF),
        ],
        stops: [0, .46, .51, 1],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, fold);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
