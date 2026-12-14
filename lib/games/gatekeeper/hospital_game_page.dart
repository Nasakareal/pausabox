import 'dart:async';
import '../../services/daily_play.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/music_service.dart';
import '../../services/rewarded_ads.dart';
import 'gate_sound.dart';
import 'hospital_model.dart';
import 'hospital_progress.dart';
import 'gate_visual_guide.dart';

const _dark = Color(0xFF091427);
const _cyan = Color(0xFF5AD7E3);
const _warm = Color(0xFFF8EEDB);
const _ink = Color(0xFF233147);

class HospitalGamePage extends StatefulWidget {
  const HospitalGamePage({super.key});

  @override
  State<HospitalGamePage> createState() => _HospitalGamePageState();
}

class _HospitalGamePageState extends State<HospitalGamePage> {
  final GateSound _sound = GateSound();
  HospitalProgress? _progress;
  HospitalCase? _case;
  bool _registryOpen = false;
  bool _saving = false;
  bool _report = false;
  bool? _decision;
  int _document = 0;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final p = await HospitalProgress.load();
    if (!mounted) return;
    setState(() {
      _progress = p;
      _report = p.index >= HospitalGenerator.rulesFor(p.day).visitors;
      _case = _report ? null : HospitalGenerator.generate(p.day, p.index);
    });
    if (!_report) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await GateVisualGuide.showOnFirstVisit(context, hospital: true);
        if (mounted) await _rulesDialog();
      });
    }
  }

  @override
  void dispose() {
    unawaited(_sound.dispose());
    super.dispose();
  }

  Future<void> _decide(bool allow) async {
    if (_saving || _decision != null || _report) return;
    final entry = _case;
    final progress = _progress;
    if (entry == null || progress == null) return;
    unawaited(DailyPlay.record());
    final correct = allow == entry.shouldAllow;
    final next = progress.decide(correct: correct, allowed: allow);
    unawaited(HapticFeedback.selectionClick());
    unawaited(_sound.play(allow));
    setState(() {
      _progress = next;
      _decision = allow;
      _saving = true;
    });
    try {
      await next.save();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo guardar esta decisión.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _continue() {
    if (_saving || _progress == null) return;
    final progress = _progress!;
    setState(() {
      _decision = null;
      _document = 0;
      _registryOpen = false;
      _report =
          progress.index >= HospitalGenerator.rulesFor(progress.day).visitors;
      _case = _report
          ? null
          : HospitalGenerator.generate(progress.day, progress.index);
    });
  }

  Future<void> _nextDay() async {
    if (_saving || _progress == null) return;
    final next = _progress!.nextDay();
    setState(() {
      _saving = true;
      _progress = next;
      _case = HospitalGenerator.generate(next.day, 0);
      _decision = null;
      _report = false;
      _registryOpen = false;
      _document = 0;
    });
    try {
      await RewardedAds.instance.showInterstitialAfterCompletion('hospital');
      await next.save();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se guardó la siguiente jornada.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
        _rulesDialog();
      }
    }
  }

  Future<void> _rulesDialog() async {
    if (!mounted || _progress == null || _report) return;
    final rules = HospitalGenerator.rulesFor(_progress!.day);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFFFFF9EA),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'HOSPITAL GENERAL',
              style: TextStyle(
                fontSize: 13,
                color: Color(0xFF286B79),
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              'PROTOCOLO · DÍA ${rules.day}',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20),
            ),
            Text(
              rules.phase,
              style: const TextStyle(fontSize: 11, color: Color(0xFF597082)),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 420),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < rules.instructions.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${i + 1}. ',
                          style: const TextStyle(
                            color: Color(0xFF157E89),
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            rules.instructions[i],
                            style: const TextStyle(fontSize: 13, color: _ink),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF197A89),
            ),
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('INICIAR INSPECCIÓN'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress;
    return Scaffold(
      backgroundColor: _dark,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 730),
            child: progress == null
                ? const Center(child: CircularProgressIndicator(color: _cyan))
                : ListView(
                    padding: const EdgeInsets.fromLTRB(15, 12, 15, 32),
                    children: [
                      _topBar(progress),
                      const SizedBox(height: 17),
                      _dayHeader(progress),
                      const SizedBox(height: 7),
                      Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton.icon(
                          key: const Key('hospital-guide-button'),
                          onPressed: () =>
                              GateVisualGuide.open(context, hospital: true),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFFFD47A),
                            side: const BorderSide(color: Color(0xFF5A7A87)),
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
                      const SizedBox(height: 7),
                      if (_report)
                        _daySummary(progress)
                      else if (_case != null) ...[
                        if (progress.day == 1 && progress.index < 3) ...[
                          _firstStepsHint(_case!),
                          const SizedBox(height: 12),
                        ],
                        _visitorWindow(_case!),
                        const SizedBox(height: 14),
                        _documents(_case!),
                        const SizedBox(height: 14),
                        _registry(_case!),
                        const SizedBox(height: 14),
                        if (_decision == null) _actions() else _result(_case!),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _firstStepsHint(HospitalCase entry) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFF193D42),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFF53B8B5)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(
              Icons.tips_and_updates_rounded,
              color: Color(0xFFFDD07A),
              size: 20,
            ),
            SizedBox(width: 7),
            Expanded(
              child: Text(
                'TUS PRIMERAS INSPECCIONES · AYUDA',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        Text(
          '1. Compara rostro y foto.  2. Revisa todos los documentos.  '
          '3. Busca el folio ${entry.visitor.id} en SISTEMA HOSPITALARIO.  '
          '4. Comprueba turno, área, fechas y permisos.  5. Decide.',
          style: const TextStyle(
            color: Color(0xFFCCEBE8),
            fontSize: 12,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 7),
        TextButton.icon(
          key: const Key('hospital-guide-in-hint'),
          onPressed: () => GateVisualGuide.open(context, hospital: true),
          icon: const Icon(Icons.menu_book_rounded, size: 17),
          label: const Text('VER EJEMPLOS VISUALES'),
          style: TextButton.styleFrom(foregroundColor: const Color(0xFFFFD87C)),
        ),
      ],
    ),
  );

  Widget _topBar(HospitalProgress progress) => Row(
    children: [
      IconButton.filledTonal(
        onPressed: () => Navigator.of(context).pop(),
        style: IconButton.styleFrom(
          backgroundColor: const Color(0xFF21364E),
          foregroundColor: Colors.white,
        ),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      const SizedBox(width: 7),
      const Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '¿QUIÉN PASA?',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 19,
                color: Colors.white,
              ),
            ),
            Text(
              'DIFICULTAD 2 · HOSPITAL',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 10,
                letterSpacing: 1.3,
                color: _cyan,
              ),
            ),
          ],
        ),
      ),
      IconButton.filledTonal(
        key: const Key('hospital-visual-guide'),
        tooltip: 'GUÍA VISUAL · Ejemplos paso a paso',
        onPressed: () => GateVisualGuide.open(context, hospital: true),
        style: IconButton.styleFrom(
          backgroundColor: const Color(0xFF1C695E),
          foregroundColor: Colors.white,
        ),
        icon: const Icon(Icons.help_outline_rounded),
      ),
      IconButton.filledTonal(
        tooltip: 'Ver protocolo del hospital',
        onPressed: _rulesDialog,
        style: IconButton.styleFrom(
          backgroundColor: const Color(0xFF253A56),
          foregroundColor: Colors.white,
        ),
        icon: const Icon(Icons.menu_book_rounded),
      ),
      IconButton.filledTonal(
        tooltip: 'Música',
        onPressed: () async {
          await MusicService.instance.toggle();
        },
        style: IconButton.styleFrom(
          backgroundColor: const Color(0xFF253A56),
          foregroundColor: Colors.white,
        ),
        icon: const Icon(Icons.music_note_rounded),
      ),
    ],
  );

  Widget _dayHeader(HospitalProgress p) {
    final rules = HospitalGenerator.rulesFor(p.day);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _pill('TURNO ${p.day}', const Color(0xFF193C50), _cyan),
            const Spacer(),
            const Icon(Icons.stars_rounded, color: Color(0xFFFBC978), size: 19),
            const SizedBox(width: 5),
            Text(
              '${p.points} pts',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          _report ? 'Reporte de guardia' : 'Control de accesos',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 27,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          rules.phase,
          style: const TextStyle(
            color: Color(0xFF9DC5D6),
            fontSize: 11,
            letterSpacing: 1.3,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: LinearProgressIndicator(
                  minHeight: 7,
                  value: p.index.clamp(0, rules.visitors) / rules.visitors,
                  backgroundColor: const Color(0xFF22344C),
                  color: _cyan,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '${p.index} / ${rules.visitors}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _pill(String label, Color bg, Color fg) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: fg.withValues(alpha: .35)),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: fg,
        fontWeight: FontWeight.w900,
        fontSize: 11,
        letterSpacing: .5,
      ),
    ),
  );

  Widget _visitorWindow(HospitalCase entry) {
    final v = entry.visitor;
    final speeches = switch (v.role) {
      HospitalRole.medico => [
        '«Tengo guardia y debo entrar al servicio».',
        '«Vengo al cambio de turno».',
      ],
      HospitalRole.enfermeria => [
        '«Mi turno comienza ahora».',
        '«Estoy asignada al área de pacientes».',
      ],
      HospitalRole.laboratorio => [
        '«Necesito pasar a tomar muestras».',
        '«Vengo por los estudios programados».',
      ],
      HospitalRole.paciente => [
        '«Traigo mi cita y mi expediente».',
        '«Me indicaron presentarme hoy».',
      ],
      HospitalRole.familiar => [
        '«Vengo a visitar a mi familiar».',
        '«Traigo mi permiso de visita».',
      ],
      HospitalRole.proveedor => [
        '«Tengo una entrega para el hospital».',
        '«La orden de suministro está registrada».',
      ],
      HospitalRole.mantenimiento => [
        '«Vengo a reparar un equipo».',
        '«Necesito entrar al área de trabajo».',
      ],
    };
    return Container(
      height: 212,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF48677E)),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF306B80), Color(0xFF1A4257), Color(0xFF101E30)],
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(painter: _HospitalBackgroundPainter()),
          ),
          Positioned(
            left: 8,
            bottom: 0,
            width: 162,
            height: 198,
            child: _HospitalPortrait(
              face: v.face,
              key: ValueKey('hosp-${entry.day}-${entry.index}'),
            ),
          ),
          Positioned(
            left: 161,
            right: 12,
            top: 15,
            bottom: 21,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _pill(
                  'VENTANILLA DE CONTROL',
                  const Color(0xCC0F263C),
                  const Color(0xFFA7F6FF),
                ),
                const SizedBox(height: 12),
                Text(
                  v.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  v.role.title,
                  style: const TextStyle(
                    color: Color(0xFF9BEAF3),
                    fontWeight: FontWeight.w800,
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  speeches[(entry.day + entry.index) % speeches.length],
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  'Solicita: ${v.area}',
                  maxLines: 2,
                  style: const TextStyle(
                    color: Color(0xFFF4D5A0),
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          const Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: 8,
            child: ColoredBox(color: Color(0xFF526E7F)),
          ),
        ],
      ),
    );
  }

  List<_HospitalDoc> _docs(HospitalCase entry) {
    final v = entry.visitor;
    final r = entry.official;
    final docs = <_HospitalDoc>[
      _HospitalDoc(
        'IDENTIDAD',
        Icons.badge_rounded,
        const Color(0xFF2D7D93),
        v.hasIdentity,
        [
          ('NOMBRE', v.identityName),
          ('FOLIO', v.id),
          ('FOTOGRAFÍA', 'ID #${v.identityFace + 1}'),
          ('VIGENCIA', 'DÍA ${v.identityExpiry}'),
        ],
        portrait: v.identityFace,
      ),
    ];
    if (v.role.isStaff) {
      docs.add(
        _HospitalDoc(
          'GAFETE MÉDICO',
          Icons.medical_services_rounded,
          const Color(0xFF3B699B),
          v.hasBadge,
          [
            ('TITULAR', v.name),
            ('CATEGORÍA', v.badgeRole.title),
            ('ÁREA', v.badgeArea),
            ('TURNO', v.badgeShift),
            ('VIGENCIA', 'DÍA ${v.badgeExpiry}'),
          ],
          portrait: v.identityFace,
        ),
      );
      if (entry.rules.checkSpecialAuthorization &&
          (r?.area == 'UCI' || r?.area == 'QUIRÓFANOS')) {
        docs.add(
          _HospitalDoc(
            'AUTORIZACIÓN ESPECIAL',
            Icons.security_rounded,
            const Color(0xFF865E94),
            v.hasAuthorization,
            [
              ('CÓDIGO', v.authCode),
              ('ZONA', v.authArea),
              ('VIGENCIA', 'DÍA ${v.authExpiry}'),
            ],
          ),
        );
      }
    }
    if (v.role == HospitalRole.paciente) {
      docs.add(
        _HospitalDoc(
          'CITA MÉDICA',
          Icons.calendar_month_rounded,
          const Color(0xFF638F60),
          v.hasAppointment,
          [
            ('PACIENTE', v.name),
            ('SERVICIO', v.appointmentArea),
            ('CITA', 'DÍA ${v.appointmentDay}'),
            ('FOLIO', v.appointmentCode),
          ],
        ),
      );
      if (entry.rules.checkWristband) {
        docs.add(
          _HospitalDoc(
            'BRAZALETE',
            Icons.monitor_heart_rounded,
            const Color(0xFF3A99A7),
            v.hasWristband,
            [('EXPEDIENTE', v.wristbandId), ('SERVICIO', v.appointmentArea)],
          ),
        );
      }
      if (entry.rules.checkReferral) {
        docs.add(
          _HospitalDoc(
            'REFERENCIA',
            Icons.assignment_rounded,
            const Color(0xFF906CA6),
            true,
            [('FOLIO', v.referral), ('SERVICIO', v.appointmentArea)],
          ),
        );
      }
    }
    if (v.role == HospitalRole.familiar || v.role.isExternal) {
      docs.add(
        _HospitalDoc(
          v.role == HospitalRole.familiar
              ? 'PASE DE VISITANTE'
              : 'PASE DE SERVICIO',
          Icons.assignment_ind_rounded,
          const Color(0xFF9C714A),
          v.hasPass,
          [
            ('NOMBRE', v.name),
            ('ZONA', v.passArea),
            if (v.role == HospitalRole.familiar) ('PACIENTE', v.passPatientId),
            ('VIGENCIA', 'DÍA ${v.passExpiry}'),
            ('HORA DE LLEGADA', '${v.hour.toString().padLeft(2, '0')}:00'),
          ],
        ),
      );
      if (v.role.isExternal) {
        docs.add(
          _HospitalDoc(
            'ORDEN DE SERVICIO',
            Icons.inventory_2_rounded,
            const Color(0xFF836B3C),
            v.hasOrder,
            [
              ('ORDEN', v.orderId),
              ('DESTINO', v.passArea),
              ('RESPONSABLE', v.name),
            ],
          ),
        );
      }
    }
    if (v.role.isStaff) {
      docs.add(
        _HospitalDoc(
          'ROL DE GUARDIAS',
          Icons.schedule_rounded,
          const Color(0xFF45728C),
          true,
          [
            ('TRABAJADOR', v.name),
            ('TURNO ASIGNADO', r?.shift ?? v.badgeShift),
            ('SERVICIO', r?.area ?? v.badgeArea),
            ('JORNADA', 'DÍA ${entry.day}'),
          ],
        ),
      );
    }
    if (v.role == HospitalRole.paciente) {
      docs.add(
        _HospitalDoc(
          'HOJA DE ADMISIÓN',
          Icons.local_hospital_rounded,
          const Color(0xFF637D98),
          true,
          [
            ('PACIENTE', v.name),
            ('SERVICIO REGISTRADO', r?.area ?? v.appointmentArea),
            ('FOLIO PROGRAMADO', r?.appointmentCode ?? v.appointmentCode),
            ('JORNADA', 'DÍA ${entry.day}'),
          ],
        ),
      );
    }
    if (v.role == HospitalRole.familiar) {
      docs.add(
        _HospitalDoc(
          'LISTA DE VISITAS',
          Icons.groups_rounded,
          const Color(0xFF8572A2),
          true,
          [
            ('VISITANTE', v.name),
            ('PACIENTE AUTORIZADO', r?.patientId ?? v.passPatientId),
            ('ÁREA REGISTRADA', r?.area ?? v.passArea),
            ('HORARIO', '10:00 A 18:00'),
          ],
        ),
      );
    }
    if (v.role.isExternal) {
      docs.add(
        _HospitalDoc(
          'AGENDA DE SERVICIOS',
          Icons.pending_actions_rounded,
          const Color(0xFF857049),
          true,
          [
            ('RESPONSABLE', v.name),
            ('ORDEN ESPERADA', r?.orderId ?? v.orderId),
            ('ÁREA REGISTRADA', r?.area ?? v.passArea),
            ('JORNADA', 'DÍA ${entry.day}'),
          ],
        ),
      );
    }
    if (entry.rules.checkTraining &&
        (v.role.isStaff || v.role == HospitalRole.mantenimiento)) {
      docs.add(
        _HospitalDoc(
          'CAPACITACIÓN',
          Icons.workspace_premium_rounded,
          const Color(0xFF5B8391),
          true,
          [
            ('TITULAR', v.name),
            ('VIGENCIA', 'DÍA ${v.trainingExpiry}'),
            ('CONTROL', 'SEGURIDAD Y BIOPROTECCIÓN'),
          ],
        ),
      );
    }
    return docs;
  }

  Widget _documents(HospitalCase entry) {
    final docs = _docs(entry);
    final selected = _document.clamp(0, docs.length - 1);
    final doc = docs[selected];
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      decoration: BoxDecoration(
        color: const Color(0xFF182A41),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF34485D)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.folder_copy_rounded, size: 19, color: _cyan),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'DOCUMENTOS A INSPECCIONAR',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                ),
              ),
              Text(
                '${docs.length} documentos',
                style: const TextStyle(color: Color(0xFF8FB3C8), fontSize: 10),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (var i = 0; i < docs.length; i++) ...[
                  ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      docs[i].title,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        color: selected == i ? _dark : Colors.white,
                      ),
                    ),
                    selected: selected == i,
                    showCheckmark: false,
                    selectedColor: _cyan,
                    backgroundColor: const Color(0xFF293D54),
                    side: BorderSide(
                      color: selected == i ? _cyan : const Color(0xFF466077),
                    ),
                    onSelected: (_) => setState(() => _document = i),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          _documentCard(doc),
          const SizedBox(height: 8),
          const Text(
            'Desliza las pestañas para comparar todos los documentos.',
            style: TextStyle(color: Color(0xFF91ACC4), fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _documentCard(_HospitalDoc doc) => Container(
    constraints: const BoxConstraints(minHeight: 155),
    decoration: BoxDecoration(
      color: _warm,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFD1C6B5), width: 1.5),
      boxShadow: const [
        BoxShadow(
          color: Color(0x44000000),
          blurRadius: 12,
          offset: Offset(1, 5),
        ),
      ],
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          color: doc.color,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          child: Row(
            children: [
              Icon(doc.icon, color: Colors.white, size: 20),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  doc.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    fontSize: 12,
                    letterSpacing: .5,
                  ),
                ),
              ),
              const Icon(
                Icons.local_hospital_rounded,
                color: Colors.white,
                size: 17,
              ),
            ],
          ),
        ),
        if (!doc.present)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 33),
            child: Center(
              child: Text(
                'DOCUMENTO NO PRESENTADO',
                style: TextStyle(
                  color: Color(0xFFB44749),
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (doc.portrait != null) ...[
                  Container(
                    width: 77,
                    height: 100,
                    decoration: BoxDecoration(
                      color: const Color(0xFFB8D8E4),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: _HospitalPortrait(face: doc.portrait!),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final pair in doc.fields)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                pair.$1,
                                style: const TextStyle(
                                  color: Color(0xFF7A8690),
                                  fontSize: 8,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: .5,
                                ),
                              ),
                              Text(
                                pair.$2,
                                overflow: TextOverflow.ellipsis,
                                maxLines: 2,
                                style: const TextStyle(
                                  color: _ink,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          color: const Color(0xFFEBE0CB),
          child: const Row(
            children: [
              Icon(Icons.qr_code_2_rounded, color: Color(0xFF8D7964), size: 17),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'HOSPITAL GENERAL · VERIFICAR CON EXPEDIENTE',
                  style: TextStyle(
                    color: Color(0xFF837765),
                    fontWeight: FontWeight.w800,
                    fontSize: 8,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _registry(HospitalCase entry) => Container(
    decoration: BoxDecoration(
      color: const Color(0xFFEFF4F9),
      borderRadius: BorderRadius.circular(16),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => setState(() => _registryOpen = !_registryOpen),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(
                    Icons.computer_rounded,
                    color: Color(0xFF266E86),
                    size: 25,
                  ),
                  const SizedBox(width: 11),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SISTEMA HOSPITALARIO',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            color: _ink,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          'Padrón, turnos, permisos y alertas',
                          style: TextStyle(
                            color: Color(0xFF738293),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${entry.registry.length}',
                    style: const TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Icon(
                    _registryOpen
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: _ink,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_registryOpen)
          Padding(
            padding: const EdgeInsets.fromLTRB(11, 0, 11, 12),
            child: Column(
              children: [
                for (final r in entry.registry)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFDBE4EF)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.name,
                            style: const TextStyle(
                              color: _ink,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${r.id} · ${r.role.title}',
                            style: const TextStyle(
                              color: Color(0xFF536C80),
                              fontSize: 10,
                            ),
                          ),
                          Text(
                            'ÁREA: ${r.area} · TURNO: ${r.shift}',
                            style: const TextStyle(
                              color: Color(0xFF536C80),
                              fontSize: 10,
                            ),
                          ),
                          Text(
                            'ESTADO: ${r.active ? 'ACTIVO' : 'SUSPENDIDO'} · ALERTA: ${r.blocked ? 'BLOQUEO' : 'SIN ALERTAS'}',
                            style: TextStyle(
                              color: (!r.active || r.blocked)
                                  ? const Color(0xFFAD4545)
                                  : const Color(0xFF27836E),
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          if (r.role == HospitalRole.paciente)
                            Text(
                              'CITA: ${r.appointmentCode} · REFERENCIA: ${r.referral}',
                              style: const TextStyle(
                                color: Color(0xFF536C80),
                                fontSize: 10,
                              ),
                            ),
                          if (r.role == HospitalRole.familiar)
                            Text(
                              'PACIENTE AUTORIZADO: ${r.patientId}',
                              style: const TextStyle(
                                color: Color(0xFF536C80),
                                fontSize: 10,
                              ),
                            ),
                          if (r.role.isExternal)
                            Text(
                              'ORDEN: ${r.orderId}',
                              style: const TextStyle(
                                color: Color(0xFF536C80),
                                fontSize: 10,
                              ),
                            ),
                          if (r.role.isStaff)
                            Text(
                              'AUTORIZACIÓN: ${r.authorization}',
                              style: const TextStyle(
                                color: Color(0xFF536C80),
                                fontSize: 10,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    ),
  );

  Widget _actions() => Column(
    children: [
      const Text(
        '¿AUTORIZAS EL ACCESO?',
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.2,
        ),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              key: const Key('hospital-deny'),
              onPressed: _saving ? null : () => _decide(false),
              icon: const Icon(Icons.block_rounded),
              label: const Text(
                'NEGAR',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFBD4B59),
                padding: const EdgeInsets.symmetric(vertical: 18),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton.icon(
              key: const Key('hospital-allow'),
              onPressed: _saving ? null : () => _decide(true),
              icon: const Icon(Icons.check_circle_rounded),
              label: const Text(
                'DEJAR PASAR',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF187E70),
                padding: const EdgeInsets.symmetric(vertical: 18),
              ),
            ),
          ),
        ],
      ),
    ],
  );

  Widget _result(HospitalCase entry) {
    final wasCorrect = _decision == entry.shouldAllow;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: wasCorrect ? const Color(0xFFE3F7EF) : const Color(0xFFFFEBE7),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                wasCorrect ? Icons.verified_rounded : Icons.error_rounded,
                color: wasCorrect
                    ? const Color(0xFF197960)
                    : const Color(0xFFB44146),
              ),
              const SizedBox(width: 8),
              Text(
                wasCorrect ? 'DECISIÓN CORRECTA' : 'ERROR DE INSPECCIÓN',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: wasCorrect
                      ? const Color(0xFF197960)
                      : const Color(0xFFB44146),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            entry.shouldAllow
                ? 'El acceso era válido: sus documentos cumplen el protocolo.'
                : entry.rejectionReasons.join('\n• '),
            style: const TextStyle(fontSize: 12, color: _ink),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _saving ? null : _continue,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF276B84),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: const Text('SIGUIENTE PERSONA'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _daySummary(HospitalProgress p) => Container(
    padding: const EdgeInsets.all(21),
    decoration: BoxDecoration(
      color: _warm,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      children: [
        const Icon(
          Icons.assignment_turned_in_rounded,
          color: Color(0xFF207D86),
          size: 54,
        ),
        const SizedBox(height: 10),
        Text(
          'TURNO ${p.day} TERMINADO',
          style: const TextStyle(
            color: _ink,
            fontSize: 20,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Correctas: ${p.correctToday}    ·    Errores: ${p.errorsToday}',
          style: const TextStyle(color: _ink, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          'Permitidos: ${p.allowedToday}    ·    Denegados: ${p.deniedToday}',
          style: const TextStyle(color: _ink),
        ),
        const SizedBox(height: 6),
        Text(
          'Puntuación acumulada: ${p.points}',
          style: const TextStyle(color: _ink, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _saving ? null : _nextDay,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF197D85),
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            icon: const Icon(Icons.arrow_forward_rounded),
            label: Text('ABRIR TURNO ${p.day + 1}'),
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'El hospital tiene jornadas ilimitadas y reglas más exigentes conforme avanzas.',
          style: TextStyle(color: Color(0xFF697B88), fontSize: 11),
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );
}

class _HospitalDoc {
  const _HospitalDoc(
    this.title,
    this.icon,
    this.color,
    this.present,
    this.fields, {
    this.portrait,
  });
  final String title;
  final IconData icon;
  final Color color;
  final bool present;
  final List<(String, String)> fields;
  final int? portrait;
}

class _HospitalPortrait extends StatelessWidget {
  const _HospitalPortrait({super.key, required this.face});
  final int face;
  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/illustrations/hospital_person_${(face % 32).toString().padLeft(2, '0')}.png',
    fit: BoxFit.contain,
    alignment: Alignment.bottomCenter,
    filterQuality: FilterQuality.high,
    errorBuilder: (_, __, ___) =>
        const Icon(Icons.person_rounded, color: Color(0xFF88CFDC), size: 56),
  );
}

class _HospitalBackgroundPainter extends CustomPainter {
  const _HospitalBackgroundPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final wall = Paint()
      ..color = const Color(0xFF74A5AE).withValues(alpha: .18);
    for (var x = 0.0; x < width; x += 66) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 36, height * .55), wall);
    }
    final door = Paint()..color = const Color(0xFF0E354D);
    canvas.drawRect(
      Rect.fromLTWH(width * .58, 16, width * .28, height * .64),
      door,
    );
    final glass = Paint()
      ..color = const Color(0xFF6EADB4).withValues(alpha: .24);
    canvas.drawRect(
      Rect.fromLTWH(width * .61, 18, width * .1, height * .56),
      glass,
    );
    canvas.drawRect(
      Rect.fromLTWH(width * .74, 18, width * .09, height * .56),
      glass,
    );
    final frame = Paint()
      ..color = const Color(0xFF12364A)
      ..strokeWidth = 5;
    canvas.drawLine(
      Offset(width * .72, 16),
      Offset(width * .72, height * .65),
      frame,
    );
    final ceiling = Paint()
      ..color = const Color(0xFFB9DBCB).withValues(alpha: .3);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(width * .65, 8, 68, 7),
        const Radius.circular(3),
      ),
      ceiling,
    );
    final line = Paint()
      ..color = const Color(0xFF95D9E6).withValues(alpha: .24)
      ..strokeWidth = 1;
    for (var y = height * .56; y < height; y += 25) {
      canvas.drawLine(Offset(0, y), Offset(width, y), line);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
