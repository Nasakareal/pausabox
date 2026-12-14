import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class GateVisualGuide extends StatefulWidget {
  const GateVisualGuide({super.key, required this.hospital});

  final bool hospital;

  static String preferenceKey(bool hospital) =>
      hospital ? 'pb_gate_guide_hospital_v17' : 'pb_gate_guide_school_v17';

  static Future<void> open(
    BuildContext context, {
    required bool hospital,
  }) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => GateVisualGuide(hospital: hospital),
    );
  }

  static Future<bool> showOnFirstVisit(
    BuildContext context, {
    required bool hospital,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    if (preferences.getBool(preferenceKey(hospital)) == true ||
        !context.mounted) {
      return false;
    }
    await open(context, hospital: hospital);
    await preferences.setBool(preferenceKey(hospital), true);
    return true;
  }

  @override
  State<GateVisualGuide> createState() => _GateVisualGuideState();
}

class _GateVisualGuideState extends State<GateVisualGuide> {
  int _step = 0;

  static const _ink = Color(0xFF172942);
  static const _blue = Color(0xFF15334D);
  static const _teal = Color(0xFF147D80);
  static const _good = Color(0xFF238459);
  static const _bad = Color(0xFFB4474B);
  static const _paper = Color(0xFFFFFCF4);

  String get _place => widget.hospital ? 'HOSPITAL' : 'ESCUELA';
  String get _id => widget.hospital ? 'HG-10421' : 'ES-10421';
  String get _name => widget.hospital ? 'María Gálvez' : 'Tomás López';
  String get _area => widget.hospital ? 'URGENCIAS' : 'AULA 2';
  String get _doc =>
      widget.hospital ? 'GAFETE / IDENTIFICACIÓN' : 'CREDENCIAL ESCOLAR';

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
      backgroundColor: const Color(0xFFF5F3EC),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 560, maxHeight: height * .89),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(15, 12, 10, 12),
              decoration: const BoxDecoration(
                color: _blue,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.school_rounded,
                    color: Color(0xFFFFD067),
                    size: 27,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'GUÍA VISUAL · $_place',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const Text(
                          'Aprende a revisar antes de decidir',
                          style: TextStyle(
                            color: Color(0xFFBBDBE3),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('gate-guide-close'),
                    tooltip: 'Cerrar guía',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 5),
              child: Row(
                children: [
                  for (var i = 0; i < 6; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Container(
                          height: 6,
                          decoration: BoxDecoration(
                            color: i <= _step ? _teal : const Color(0xFFC7D3D5),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 11, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'PASO ${_step + 1} DE 6',
                      style: const TextStyle(
                        color: _teal,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _titles[_step],
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _descriptions[_step],
                      style: const TextStyle(
                        color: Color(0xFF415469),
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 14),
                    _illustration(),
                    const SizedBox(height: 14),
                    _tip(),
                  ],
                ),
              ),
            ),
            Container(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Color(0xFFDBDEE0))),
              ),
              padding: const EdgeInsets.fromLTRB(15, 11, 15, 14),
              child: Row(
                children: [
                  Expanded(
                    child: _step > 0
                        ? OutlinedButton.icon(
                            onPressed: () => setState(() => _step--),
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              size: 17,
                            ),
                            label: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('Anterior'),
                            ),
                          )
                        : const Text(
                            'Puedes abrirla otra vez con el botón «GUÍA».',
                            style: TextStyle(
                              fontSize: 10,
                              color: Color(0xFF657685),
                            ),
                          ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('gate-guide-next'),
                      style: FilledButton.styleFrom(
                        backgroundColor: _teal,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () {
                        if (_step == 5) {
                          Navigator.of(context).pop();
                        } else {
                          setState(() => _step++);
                        }
                      },
                      icon: Icon(
                        _step == 5
                            ? Icons.check_circle_outline
                            : Icons.arrow_forward_rounded,
                        size: 18,
                      ),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(_step == 5 ? 'ENTENDIDO' : 'SIGUIENTE'),
                      ),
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

  List<String> get _titles => [
    'Compara la fotografía',
    'Comprueba los datos',
    'Busca el expediente',
    'Revisa según la persona',
    'Verifica dónde y cuándo',
    'Toma la decisión',
  ];

  List<String> get _descriptions => [
    'Mira primero a quien está en la ventanilla y compáralo con la fotografía. No basta con que la credencial parezca auténtica.',
    'Lee los datos del documento: nombre, folio y vigencia. Si falta un documento obligatorio, tampoco puede entrar.',
    'Abre REGISTROS y localiza el mismo folio. Compara la información oficial con los documentos que te entregaron.',
    'Cada categoría de persona necesita documentos diferentes. No exijas a un paciente el gafete de un médico.',
    'Un documento auténtico no autoriza todas las zonas ni cualquier horario. Verifica las condiciones de acceso.',
    'Permite únicamente si TODO está correcto. Un solo error obligatorio basta para negar el acceso; después podrás ver el motivo.',
  ];

  Widget _illustration() {
    switch (_step) {
      case 0:
        return _exampleSurface(
          Column(
            children: [
              Row(
                children: [
                  Expanded(child: _faceCard('PERSONA', _name, true)),
                  const SizedBox(width: 6),
                  Expanded(child: _faceCard('FOTO VÁLIDA', _name, true)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _faceCard('FOTO ERRÓNEA', 'Otra persona', false),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _status(
                'CORRECTO: las dos fotografías representan a la misma persona.',
                true,
              ),
              const SizedBox(height: 8),
              _status(
                'INCORRECTO: fotografía de otra persona, aunque el nombre coincida.',
                false,
              ),
            ],
          ),
        );
      case 1:
        return _exampleSurface(
          Column(
            children: [
              _documentSample('$_doc · EJEMPLO', _name, _id, 'DÍA 15', true),
              const SizedBox(height: 10),
              _documentSample(
                'DOCUMENTO CON ERROR',
                _name,
                _id,
                'VENCIDO · DÍA 0',
                false,
              ),
            ],
          ),
        );
      case 2:
        return _exampleSurface(
          Column(
            children: [
              _status('BUSCAR EN EL PADRÓN / SISTEMA', true),
              const SizedBox(height: 9),
              _recordRow(_id, _name, _area, true),
              const SizedBox(height: 9),
              _recordRow('HG-00000', 'OTRA PERSONA', 'OTRA ÁREA', false),
              const SizedBox(height: 9),
              const Text(
                'La coincidencia se comprueba por FOLIO, no por parecido del nombre.',
                style: TextStyle(
                  fontSize: 12,
                  color: _ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        );
      case 3:
        return _exampleSurface(
          Column(
            children: [
              for (final item
                  in (widget.hospital ? _hospitalRoles : _schoolRoles)) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(item.$1, size: 20, color: _teal),
                    const SizedBox(width: 9),
                    SizedBox(
                      width: 95,
                      child: Text(
                        item.$2,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 12,
                          color: _ink,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        item.$3,
                        style: const TextStyle(fontSize: 12, color: _ink),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 15),
              ],
            ],
          ),
        );
      case 4:
        return _exampleSurface(
          Column(
            children: [
              _fieldComparison(
                'ÁREA SOLICITADA',
                _area,
                'ÁREA AUTORIZADA',
                _area,
                true,
              ),
              const SizedBox(height: 10),
              _fieldComparison(
                'ÁREA SOLICITADA',
                widget.hospital ? 'QUIRÓFANOS' : 'LABORATORIO',
                'ÁREA AUTORIZADA',
                _area,
                false,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.access_time_filled, color: _teal),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.hospital
                          ? 'Familiares: visitas de 10:00 a 18:00; personal: turno asignado.'
                          : 'Revisa horario, acceso especial y permisos de cada persona.',
                      style: const TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      default:
        return _exampleSurface(
          Column(
            children: [
              _status(
                'FOTO + NOMBRE + FOLIO + VIGENCIA + REGISTRO + PERMISOS',
                true,
              ),
              const SizedBox(height: 15),
              Row(
                children: [
                  Expanded(
                    child: _decisionButton(
                      Icons.check_circle,
                      'PERMITIR',
                      _good,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _decisionButton(Icons.cancel, 'DENEGAR', _bad),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Si hay una irregularidad, DENEGAR; si todo coincide, PERMITIR.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: _ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        );
    }
  }

  static const _hospitalRoles = <(IconData, String, String)>[
    (
      Icons.medical_services,
      'Personal',
      'Identidad, gafete, área, turno y permisos especiales.',
    ),
    (
      Icons.personal_injury,
      'Paciente',
      'Identidad, cita o ingreso y brazalete cuando corresponda.',
    ),
    (
      Icons.family_restroom,
      'Familiar',
      'Identidad, pase, paciente relacionado y horario de visita.',
    ),
    (Icons.local_shipping, 'Proveedor', 'Identidad, pase y orden de servicio.'),
    (
      Icons.handyman,
      'Mantenimiento',
      'Identidad, pase, orden y capacitación cuando se exija.',
    ),
  ];

  static const _schoolRoles = <(IconData, String, String)>[
    (
      Icons.school,
      'Alumno',
      'Credencial, matrícula, fotografía, vigencia y registro escolar.',
    ),
    (Icons.badge, 'Personal', 'Gafete, identidad, área y permisos especiales.'),
    (
      Icons.family_restroom,
      'Familiar',
      'Identidad, pase de visitante y autorización.',
    ),
    (Icons.local_shipping, 'Proveedor', 'Identidad, pase y orden de entrega.'),
  ];

  Widget _exampleSurface(Widget child) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: _paper,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFC7D2D4)),
    ),
    child: child,
  );

  Widget _faceCard(String header, String name, bool good) => Container(
    padding: const EdgeInsets.all(8),
    decoration: BoxDecoration(
      color: const Color(0xFFE5EDF1),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: good ? _good : _bad, width: 1.5),
    ),
    child: Column(
      children: [
        Text(
          header,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w900,
            color: _ink,
          ),
        ),
        const SizedBox(height: 5),
        Container(
          height: 95,
          decoration: BoxDecoration(
            color: const Color(0xFFB1D7E2),
            borderRadius: BorderRadius.circular(8),
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.asset(
            'assets/illustrations/${widget.hospital ? (good ? 'hospital_person_00' : 'hospital_person_01') : (good ? 'gate_person_00' : 'gate_person_01')}.png',
            fit: BoxFit.contain,
            alignment: Alignment.bottomCenter,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          name,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w900,
            color: _ink,
          ),
        ),
      ],
    ),
  );

  Widget _status(String text, bool valid) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
    decoration: BoxDecoration(
      color: valid ? const Color(0xFFE0F2E7) : const Color(0xFFFFE7E4),
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: valid ? _good : _bad),
    ),
    child: Row(
      children: [
        Icon(
          valid ? Icons.check_circle_rounded : Icons.cancel_rounded,
          color: valid ? _good : _bad,
          size: 19,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: _ink,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _documentSample(
    String title,
    String name,
    String id,
    String validity,
    bool good,
  ) => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: good ? _good : _bad, width: 1.5),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        Container(
          color: _blue,
          padding: const EdgeInsets.all(7),
          child: Row(
            children: [
              const Icon(Icons.badge_rounded, size: 17, color: Colors.white),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(9),
          child: Column(
            children: [
              _smallField('NOMBRE', name),
              _smallField('FOLIO', id),
              _smallField('VIGENCIA', validity, highlight: !good),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _smallField(String label, String value, {bool highlight = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            SizedBox(
              width: 76,
              child: Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF697886),
                  fontWeight: FontWeight.w900,
                  fontSize: 10,
                ),
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 11,
                  color: highlight ? _bad : _ink,
                ),
              ),
            ),
          ],
        ),
      );

  Widget _recordRow(String id, String name, String area, bool good) =>
      Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: good ? const Color(0xFFE3F3EA) : const Color(0xFFFFE8E4),
          border: Border.all(color: good ? _good : _bad),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          children: [
            Icon(
              good ? Icons.verified_rounded : Icons.warning_rounded,
              color: good ? _good : _bad,
              size: 22,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$id · $name',
                    style: const TextStyle(
                      fontSize: 11,
                      color: _ink,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    'ÁREA: $area',
                    style: const TextStyle(color: _ink, fontSize: 10),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _fieldComparison(
    String a,
    String valA,
    String b,
    String valB,
    bool good,
  ) => Row(
    children: [
      Expanded(child: _compareTile(a, valA)),
      const SizedBox(width: 6),
      Icon(
        good ? Icons.compare_arrows_rounded : Icons.report_problem_rounded,
        color: good ? _good : _bad,
      ),
      const SizedBox(width: 6),
      Expanded(child: _compareTile(b, valB)),
    ],
  );

  Widget _compareTile(String title, String value) => Container(
    padding: const EdgeInsets.all(8),
    decoration: BoxDecoration(
      color: const Color(0xFFE4EEF1),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Column(
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xFF65747E),
            fontSize: 9,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: _ink,
            fontSize: 11,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    ),
  );

  Widget _decisionButton(IconData icon, String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 5),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      children: [
        Icon(icon, color: Colors.white, size: 34),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: 12,
          ),
        ),
      ],
    ),
  );

  Widget _tip() => Container(
    decoration: BoxDecoration(
      color: const Color(0xFFFFEFBF),
      borderRadius: BorderRadius.circular(10),
    ),
    padding: const EdgeInsets.all(11),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.tips_and_updates_rounded,
          color: Color(0xFF996319),
          size: 21,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            _tips[_step],
            style: const TextStyle(
              color: Color(0xFF694817),
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    ),
  );

  List<String> get _tips => [
    'La fotografía del documento también debe corresponder al registro oficial.',
    'Una fecha anterior al día actual del juego significa que el documento está vencido.',
    'Si el folio no aparece en el registro, no autorices el paso.',
    'Elige la pestaña de cada documento: algunos están más a la derecha.',
    widget.hospital
        ? 'Las áreas UCI y QUIRÓFANOS requieren autorizaciones adicionales cuando se active la regla.'
        : 'Un pase puede ser válido y, aun así, no autorizar la zona solicitada.',
    'Después de cada respuesta, lee la explicación para aprender del caso.',
  ];
}
