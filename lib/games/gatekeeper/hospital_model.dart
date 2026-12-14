import 'dart:math';

enum HospitalRole {
  medico,
  enfermeria,
  laboratorio,
  paciente,
  familiar,
  proveedor,
  mantenimiento,
}

extension HospitalRoleText on HospitalRole {
  String get title => switch (this) {
    HospitalRole.medico => 'PERSONAL MÉDICO',
    HospitalRole.enfermeria => 'ENFERMERÍA',
    HospitalRole.laboratorio => 'LABORATORIO',
    HospitalRole.paciente => 'PACIENTE',
    HospitalRole.familiar => 'FAMILIAR',
    HospitalRole.proveedor => 'PROVEEDOR',
    HospitalRole.mantenimiento => 'MANTENIMIENTO',
  };

  bool get isStaff =>
      this == HospitalRole.medico ||
      this == HospitalRole.enfermeria ||
      this == HospitalRole.laboratorio;
  bool get isExternal =>
      this == HospitalRole.proveedor || this == HospitalRole.mantenimiento;
}

enum HospitalIssue {
  none,
  missingIdentity,
  unknownId,
  nameMismatch,
  photoMismatch,
  identityExpired,
  disabled,
  roleMismatch,
  missingBadge,
  badgeExpired,
  wrongShift,
  wrongArea,
  missingAppointment,
  appointmentDay,
  appointmentCode,
  missingWristband,
  wristbandMismatch,
  missingPass,
  wrongPatient,
  visitingTime,
  passExpired,
  missingOrder,
  orderMismatch,
  missingAuthorization,
  authorizationCode,
  authorizationArea,
  authorizationExpired,
  trainingExpired,
  isolationRestricted,
  referralMismatch,
}

class HospitalRules {
  const HospitalRules(this.day);
  final int day;
  bool get checkWristband => day >= 2;
  bool get checkBadgeExpiry => day >= 3;
  bool get checkSpecialAuthorization => day >= 4;
  bool get checkTraining => day >= 5;
  bool get checkPassExpiry => day >= 6;
  bool get checkRestrictions => day >= 8;
  bool get checkReferral => day >= 10;
  bool get multipleIssues => day >= 12;
  int get visitors => min(15, 9 + (day - 1) ~/ 5);
  int get registrySize => min(20, 10 + (day - 1) ~/ 3);
  String get phase => day < 4
      ? 'IDENTIFICACIÓN Y TURNOS'
      : day < 8
      ? 'ACCESOS Y AUTORIZACIONES'
      : day < 12
      ? 'CONTROL CLÍNICO'
      : 'AUDITORÍA DE SEGURIDAD';
  List<String> get instructions => [
    'Comprueba identidad, folio, fotografía, vigencia y registro activo.',
    'El tipo de persona debe corresponder a su expediente oficial.',
    'Personal: gafete, turno y área autorizada.',
    'Pacientes: cita vigente, servicio correcto y folio de programación.',
    'Familiares: pase, paciente asociado y horario de visita (10:00 a 18:00).',
    'Proveedores y mantenimiento: pase y orden de servicio coincidentes.',
    if (checkWristband)
      'Pacientes: el brazalete debe mostrar el mismo expediente.',
    if (checkBadgeExpiry) 'Comprueba la vigencia del gafete del personal.',
    if (checkSpecialAuthorization)
      'UCI y QUIRÓFANOS: autorización especial para el personal.',
    if (checkTraining)
      'Personal y mantenimiento deben tener capacitación vigente.',
    if (checkPassExpiry) 'Verifica fechas de pases y autorizaciones.',
    if (checkRestrictions)
      'Consulta alertas y bloqueos en el sistema del hospital.',
    if (checkReferral)
      'Pacientes: referencia médica coincidente con el expediente.',
    if (multipleIssues)
      'Un expediente puede contener más de una irregularidad.',
  ];
}

class HospitalRecord {
  const HospitalRecord({
    required this.id,
    required this.name,
    required this.face,
    required this.role,
    required this.area,
    required this.shift,
    required this.appointmentCode,
    required this.patientId,
    required this.orderId,
    required this.authorization,
    required this.referral,
    this.active = true,
    this.blocked = false,
  });
  final String id,
      name,
      area,
      shift,
      appointmentCode,
      patientId,
      orderId,
      authorization,
      referral;
  final int face;
  final HospitalRole role;
  final bool active, blocked;
}

class HospitalVisitor {
  const HospitalVisitor({
    required this.role,
    required this.face,
    required this.name,
    required this.id,
    required this.area,
    required this.hour,
    required this.hasIdentity,
    required this.identityName,
    required this.identityFace,
    required this.identityExpiry,
    required this.hasBadge,
    required this.badgeRole,
    required this.badgeArea,
    required this.badgeShift,
    required this.badgeExpiry,
    required this.hasAppointment,
    required this.appointmentDay,
    required this.appointmentArea,
    required this.appointmentCode,
    required this.hasWristband,
    required this.wristbandId,
    required this.hasPass,
    required this.passPatientId,
    required this.passArea,
    required this.passExpiry,
    required this.hasOrder,
    required this.orderId,
    required this.hasAuthorization,
    required this.authCode,
    required this.authArea,
    required this.authExpiry,
    required this.trainingExpiry,
    required this.referral,
  });
  final HospitalRole role, badgeRole;
  final int face,
      hour,
      identityFace,
      identityExpiry,
      badgeExpiry,
      appointmentDay,
      passExpiry,
      authExpiry,
      trainingExpiry;
  final String name,
      id,
      area,
      identityName,
      badgeArea,
      badgeShift,
      appointmentArea,
      appointmentCode;
  final String wristbandId,
      passPatientId,
      passArea,
      orderId,
      authCode,
      authArea,
      referral;
  final bool hasIdentity,
      hasBadge,
      hasAppointment,
      hasWristband,
      hasPass,
      hasOrder,
      hasAuthorization;
}

class HospitalCase {
  const HospitalCase({
    required this.day,
    required this.index,
    required this.rules,
    required this.visitor,
    required this.registry,
    required this.issues,
  });
  final int day, index;
  final HospitalRules rules;
  final HospitalVisitor visitor;
  final List<HospitalRecord> registry;
  final List<HospitalIssue> issues;

  HospitalRecord? get official {
    for (final record in registry) {
      if (record.id == visitor.id) return record;
    }
    return null;
  }

  List<String> get rejectionReasons {
    final v = visitor;
    final out = <String>[];
    if (!v.hasIdentity) return ['No presentó una identificación oficial.'];
    final r = official;
    if (r == null) return ['El folio no existe en el registro del hospital.'];
    if (v.identityName != r.name) {
      out.add('El nombre no coincide con el expediente oficial.');
    }
    if (v.identityFace != v.face || v.face != r.face) {
      out.add('La fotografía no coincide con la persona.');
    }
    if (v.identityExpiry < day) {
      out.add('La identificación oficial está vencida.');
    }
    if (!r.active) out.add('El expediente está inactivo o suspendido.');
    if (v.role != r.role) {
      out.add('La categoría declarada no coincide con el registro.');
    }
    if (r.blocked && rules.checkRestrictions) {
      out.add('Existe una alerta de acceso en el expediente.');
    }
    if (v.role.isStaff) {
      if (!v.hasBadge) {
        out.add('Falta el gafete hospitalario.');
      } else {
        if (v.badgeRole != r.role) {
          out.add('El cargo del gafete es incorrecto.');
        }
        if (v.badgeArea != r.area || v.area != r.area) {
          out.add('El área no coincide con la asignación oficial.');
        }
        if (v.badgeShift != r.shift) {
          out.add('El turno del gafete no coincide.');
        }
        if (rules.checkBadgeExpiry && v.badgeExpiry < day) {
          out.add('El gafete está vencido.');
        }
      }
      if (rules.checkSpecialAuthorization && _restricted(r.area)) {
        _checkAuthorization(v, r, out);
      }
      if (rules.checkTraining && v.trainingExpiry < day) {
        out.add('La capacitación del personal está vencida.');
      }
    } else if (v.role == HospitalRole.paciente) {
      if (!v.hasAppointment) {
        out.add('Falta el comprobante de cita o ingreso.');
      } else {
        if (v.appointmentDay != day) {
          out.add('La cita corresponde a otra fecha.');
        }
        if (v.appointmentArea != r.area || v.area != r.area) {
          out.add('El servicio médico no coincide con la cita.');
        }
        if (v.appointmentCode != r.appointmentCode) {
          out.add('El folio de la cita es incorrecto.');
        }
      }
      if (rules.checkWristband) {
        if (!v.hasWristband) {
          out.add('No presentó brazalete de paciente.');
        } else if (v.wristbandId != r.id) {
          out.add('El brazalete pertenece a otro expediente.');
        }
      }
      if (rules.checkReferral && v.referral != r.referral) {
        out.add('La referencia médica no coincide.');
      }
    } else {
      if (!v.hasPass) {
        out.add('No presentó pase de acceso.');
      } else {
        if (v.passArea != r.area || v.area != r.area) {
          out.add('El pase no autoriza el área solicitada.');
        }
        if (rules.checkPassExpiry && v.passExpiry < day) {
          out.add('El pase de acceso está vencido.');
        }
        if (v.role == HospitalRole.familiar && v.passPatientId != r.patientId) {
          out.add('El paciente asociado no está autorizado para esta visita.');
        }
      }
      if (v.role == HospitalRole.familiar) {
        if (v.hour < 10 || v.hour >= 18) {
          out.add('La visita está fuera del horario de 10:00 a 18:00.');
        }
      } else if (v.role.isExternal) {
        if (!v.hasOrder) {
          out.add('No presentó orden de trabajo o entrega.');
        } else if (v.orderId != r.orderId) {
          out.add('La orden de servicio no coincide con el expediente.');
        }
        if (rules.checkTraining &&
            v.role == HospitalRole.mantenimiento &&
            v.trainingExpiry < day) {
          out.add('La acreditación de seguridad industrial está vencida.');
        }
      }
    }
    return out;
  }

  void _checkAuthorization(
    HospitalVisitor v,
    HospitalRecord r,
    List<String> out,
  ) {
    if (!v.hasAuthorization) {
      out.add('La zona restringida exige autorización especial.');
      return;
    }
    if (v.authCode != r.authorization) {
      out.add('El código especial no coincide.');
    }
    if (v.authArea != r.area) {
      out.add('La autorización corresponde a otra zona.');
    }
    if (v.authExpiry < day) out.add('La autorización especial está vencida.');
  }

  static bool _restricted(String area) => area == 'UCI' || area == 'QUIRÓFANOS';
  bool get shouldAllow => rejectionReasons.isEmpty;
  String? get rejectionReason =>
      shouldAllow ? null : rejectionReasons.join(' ');
}

class HospitalGenerator {
  const HospitalGenerator._();
  static const areas = [
    'URGENCIAS',
    'HOSPITALIZACIÓN',
    'CONSULTA EXTERNA',
    'LABORATORIO',
    'IMAGENOLOGÍA',
    'UCI',
    'QUIRÓFANOS',
    'ALMACÉN',
  ];
  static const shifts = ['MATUTINO', 'VESPERTINO', 'NOCTURNO'];
  static const portraitNames = <String>[
    'María Gálvez',
    'Daniel Reyes',
    'Sofía Rojas',
    'Ángel Guzmán',
    'Lucía Campos',
    'Alfonso Prado',
    'Elena Santos',
    'Tomás Vélez',
    'Paola Rivera',
    'Hugo Vargas',
    'Camila Soto',
    'Rocío Salas',
    'Roberto Núñez',
    'Valeria Medina',
    'César Luna',
    'Óscar Morales',
    'Ana Herrera',
    'Matías Moreno',
    'Diana Aguilar',
    'Guillermo Cruz',
    'Mónica Pérez',
    'Gabriel Pineda',
    'Teresa Cervantes',
    'Bruno Castillo',
    'Fabiola Méndez',
    'Mauricio Padilla',
    'Carolina Salcedo',
    'Claudia Carrillo',
    'Ricardo Beltrán',
    'Isabel Cárdenas',
    'Edgar Escobedo',
    'Francisco Arriaga',
  ];

  static const portraitRoles = <HospitalRole>[
    HospitalRole.enfermeria,
    HospitalRole.medico,
    HospitalRole.medico,
    HospitalRole.laboratorio,
    HospitalRole.familiar,
    HospitalRole.medico,
    HospitalRole.paciente,
    HospitalRole.familiar,
    HospitalRole.paciente,
    HospitalRole.mantenimiento,
    HospitalRole.proveedor,
    HospitalRole.mantenimiento,
    HospitalRole.paciente,
    HospitalRole.familiar,
    HospitalRole.mantenimiento,
    HospitalRole.medico,
    HospitalRole.enfermeria,
    HospitalRole.medico,
    HospitalRole.medico,
    HospitalRole.laboratorio,
    HospitalRole.familiar,
    HospitalRole.medico,
    HospitalRole.paciente,
    HospitalRole.familiar,
    HospitalRole.paciente,
    HospitalRole.mantenimiento,
    HospitalRole.proveedor,
    HospitalRole.mantenimiento,
    HospitalRole.paciente,
    HospitalRole.familiar,
    HospitalRole.mantenimiento,
    HospitalRole.medico,
  ];

  static const portraitFemale = <bool>[
    true,
    false,
    true,
    false,
    true,
    false,
    true,
    false,
    true,
    false,
    true,
    true,
    false,
    true,
    false,
    false,
    true,
    false,
    true,
    false,
    true,
    false,
    true,
    false,
    true,
    false,
    true,
    true,
    false,
    true,
    false,
    false,
  ];

  static int portraitFor(int day, int index) =>
      (day * 11 + index * 13 + 7) % 32;
  static String visitorNameFor(int day, int index) =>
      portraitNames[portraitFor(day, index)];
  static HospitalRole roleFor(int day, int index) =>
      portraitRoles[portraitFor(day, index)];

  static HospitalRules rulesFor(int day) => HospitalRules(max(1, day));

  static HospitalRecord _record(
    Random rng,
    HospitalRole role,
    int serial, {
    bool active = true,
    bool blocked = false,
    String? forceArea,
    int? faceOverride,
    String? nameOverride,
  }) {
    final face = faceOverride ?? rng.nextInt(32);
    final id = 'HG-${100000 + serial}';
    final area =
        forceArea ??
        (role == HospitalRole.laboratorio
            ? 'LABORATORIO'
            : role == HospitalRole.proveedor
            ? 'ALMACÉN'
            : areas[rng.nextInt(areas.length)]);
    return HospitalRecord(
      id: id,
      name: nameOverride ?? portraitNames[face],
      face: face,
      role: role,
      area: area,
      shift: shifts[rng.nextInt(shifts.length)],
      appointmentCode: 'CT-${2000 + serial}',
      patientId: 'HG-${110000 + serial}',
      orderId: 'OS-${3000 + serial}',
      authorization: 'AZ-${4000 + serial}',
      referral: 'RF-${5000 + serial}',
      active: active,
      blocked: blocked,
    );
  }

  static List<HospitalIssue> _pool(HospitalRules rules, HospitalRole role) => [
    HospitalIssue.missingIdentity,
    HospitalIssue.unknownId,
    HospitalIssue.nameMismatch,
    HospitalIssue.photoMismatch,
    HospitalIssue.identityExpired,
    HospitalIssue.disabled,
    HospitalIssue.roleMismatch,
    if (role.isStaff) ...[
      HospitalIssue.missingBadge,
      HospitalIssue.wrongArea,
      HospitalIssue.wrongShift,
      if (rules.checkBadgeExpiry) HospitalIssue.badgeExpired,
      if (rules.checkSpecialAuthorization) HospitalIssue.missingAuthorization,
      if (rules.checkSpecialAuthorization) HospitalIssue.authorizationCode,
      if (rules.checkSpecialAuthorization) HospitalIssue.authorizationArea,
      if (rules.checkPassExpiry) HospitalIssue.authorizationExpired,
      if (rules.checkTraining) HospitalIssue.trainingExpired,
    ],
    if (role == HospitalRole.paciente) ...[
      HospitalIssue.missingAppointment,
      HospitalIssue.appointmentDay,
      HospitalIssue.appointmentCode,
      HospitalIssue.wrongArea,
      if (rules.checkWristband) HospitalIssue.missingWristband,
      if (rules.checkWristband) HospitalIssue.wristbandMismatch,
      if (rules.checkReferral) HospitalIssue.referralMismatch,
    ],
    if (role == HospitalRole.familiar) ...[
      HospitalIssue.missingPass,
      HospitalIssue.wrongPatient,
      HospitalIssue.visitingTime,
      HospitalIssue.wrongArea,
      if (rules.checkPassExpiry) HospitalIssue.passExpired,
    ],
    if (role.isExternal) ...[
      HospitalIssue.missingPass,
      HospitalIssue.missingOrder,
      HospitalIssue.orderMismatch,
      HospitalIssue.wrongArea,
      if (rules.checkPassExpiry) HospitalIssue.passExpired,
      if (rules.checkTraining && role == HospitalRole.mantenimiento)
        HospitalIssue.trainingExpired,
    ],
    if (rules.checkRestrictions) HospitalIssue.isolationRestricted,
  ];

  static HospitalCase generate(int day, int index) {
    final rules = rulesFor(day);
    final rng = Random((rules.day * 523177 + index * 9323 + 911) & 0x7fffffff);
    final role = roleFor(rules.day, index);
    final pool = _pool(rules, role);
    final issue = rng.nextInt(100) < 42
        ? HospitalIssue.none
        : pool[rng.nextInt(pool.length)];
    final applied = <HospitalIssue>{if (issue != HospitalIssue.none) issue};
    if (rules.multipleIssues &&
        issue != HospitalIssue.none &&
        rng.nextInt(100) < 35) {
      final other =
          pool
              .where(
                (i) =>
                    i != issue &&
                    i != HospitalIssue.missingIdentity &&
                    i != HospitalIssue.unknownId,
              )
              .toList()
            ..shuffle(rng);
      if (other.isNotEmpty) applied.add(other.first);
    }
    if (rules.day >= 20 &&
        issue != HospitalIssue.none &&
        rng.nextInt(100) < 20) {
      final other =
          pool
              .where(
                (i) =>
                    !applied.contains(i) &&
                    i != HospitalIssue.missingIdentity &&
                    i != HospitalIssue.unknownId,
              )
              .toList()
            ..shuffle(rng);
      if (other.isNotEmpty) applied.add(other.first);
    }
    final specialIssue = applied.any(
      (i) =>
          i == HospitalIssue.missingAuthorization ||
          i == HospitalIssue.authorizationCode ||
          i == HospitalIssue.authorizationArea ||
          i == HospitalIssue.authorizationExpired,
    );
    final current = _record(
      rng,
      role,
      900000 + day * 43 + index,
      active: !applied.contains(HospitalIssue.disabled),
      blocked: applied.contains(HospitalIssue.isolationRestricted),
      forceArea: specialIssue ? 'UCI' : null,
      faceOverride: portraitFor(rules.day, index),
      nameOverride: visitorNameFor(rules.day, index),
    );
    final registry = <HospitalRecord>[];
    if (!applied.contains(HospitalIssue.unknownId)) registry.add(current);
    for (var i = 0; registry.length < rules.registrySize; i++) {
      final portrait = rng.nextInt(32);
      final r = _record(
        rng,
        portraitRoles[portrait],
        100000 + day * 87 + index * 23 + i,
        faceOverride: portrait,
      );
      if (r.id != current.id && !registry.any((entry) => entry.id == r.id)) {
        registry.add(r);
      }
    }
    registry.shuffle(rng);
    final area = applied.contains(HospitalIssue.wrongArea)
        ? areas.firstWhere((a) => a != current.area)
        : current.area;
    final restricted = current.area == 'UCI' || current.area == 'QUIRÓFANOS';
    final hasAuthorization = !applied.contains(
      HospitalIssue.missingAuthorization,
    );
    final visitor = HospitalVisitor(
      role: applied.contains(HospitalIssue.roleMismatch)
          ? HospitalRole.values.firstWhere((r) => r != role)
          : role,
      face: current.face,
      name: current.name,
      id: current.id,
      area: area,
      hour: applied.contains(HospitalIssue.visitingTime)
          ? 22
          : 10 + rng.nextInt(8),
      hasIdentity: !applied.contains(HospitalIssue.missingIdentity),
      identityName: applied.contains(HospitalIssue.nameMismatch)
          ? 'Nombre no coincidente'
          : current.name,
      identityFace: applied.contains(HospitalIssue.photoMismatch)
          ? (current.face + 1) % 32
          : current.face,
      identityExpiry: applied.contains(HospitalIssue.identityExpired)
          ? rules.day - 1
          : rules.day + 30,
      hasBadge: !applied.contains(HospitalIssue.missingBadge),
      badgeRole: current.role,
      badgeArea: area,
      badgeShift: applied.contains(HospitalIssue.wrongShift)
          ? shifts.firstWhere((s) => s != current.shift)
          : current.shift,
      badgeExpiry: applied.contains(HospitalIssue.badgeExpired)
          ? rules.day - 1
          : rules.day + 15,
      hasAppointment: !applied.contains(HospitalIssue.missingAppointment),
      appointmentDay: applied.contains(HospitalIssue.appointmentDay)
          ? rules.day + 1
          : rules.day,
      appointmentArea: area,
      appointmentCode: applied.contains(HospitalIssue.appointmentCode)
          ? 'CT-0000'
          : current.appointmentCode,
      hasWristband: !applied.contains(HospitalIssue.missingWristband),
      wristbandId: applied.contains(HospitalIssue.wristbandMismatch)
          ? 'HG-000000'
          : current.id,
      hasPass: !applied.contains(HospitalIssue.missingPass),
      passPatientId: applied.contains(HospitalIssue.wrongPatient)
          ? 'HG-000000'
          : current.patientId,
      passArea: area,
      passExpiry: applied.contains(HospitalIssue.passExpired)
          ? rules.day - 1
          : rules.day + 15,
      hasOrder: !applied.contains(HospitalIssue.missingOrder),
      orderId: applied.contains(HospitalIssue.orderMismatch)
          ? 'OS-0000'
          : current.orderId,
      hasAuthorization: restricted && hasAuthorization,
      authCode: applied.contains(HospitalIssue.authorizationCode)
          ? 'AZ-0000'
          : current.authorization,
      authArea: applied.contains(HospitalIssue.authorizationArea)
          ? areas.firstWhere((a) => a != current.area)
          : current.area,
      authExpiry: applied.contains(HospitalIssue.authorizationExpired)
          ? rules.day - 1
          : rules.day + 15,
      trainingExpiry: applied.contains(HospitalIssue.trainingExpired)
          ? rules.day - 1
          : rules.day + 15,
      referral: applied.contains(HospitalIssue.referralMismatch)
          ? 'RF-0000'
          : current.referral,
    );
    return HospitalCase(
      day: rules.day,
      index: index,
      rules: rules,
      visitor: visitor,
      registry: List.unmodifiable(registry),
      issues: List.unmodifiable(applied),
    );
  }
}
