import 'dart:math';

enum GateRole { student, staff, guardian, vendor }

enum GateIssue {
  none,
  noBadge,
  notRegistered,
  nameMismatch,
  expiredBadge,
  wrongGroup,
  suspended,
  photoMismatch,
  alternateEntrance,
  wrongRole,
  dailyClearance,
  missingVisitorPass,
  guardianLink,
  deliveryOrder,
  appointmentMismatch,
  accessArea,
  authorizationCode,
  expiredPass,
}

extension GateRoleLabel on GateRole {
  String get label => switch (this) {
    GateRole.student => 'ALUMNO',
    GateRole.staff => 'PERSONAL',
    GateRole.guardian => 'FAMILIAR',
    GateRole.vendor => 'PROVEEDOR',
  };
  String get document => switch (this) {
    GateRole.student => 'CREDENCIAL ESCOLAR',
    GateRole.staff => 'GAFETE DE PERSONAL',
    GateRole.guardian => 'IDENTIFICACIÓN DE VISITA',
    GateRole.vendor => 'IDENTIFICACIÓN DE PROVEEDOR',
  };
}

class GateRules {
  const GateRules({required this.day, required this.restrictedGroup});

  final int day;
  final String? restrictedGroup;

  bool get checkExpiry => day >= 2;
  bool get checkGroup => day >= 3;
  bool get checkStatus => day >= 4;
  bool get allowStaff => day >= 5;
  bool get checkPhoto => day >= 6;
  bool get checkDailyClearance => day >= 9;
  bool get allowGuardians => day >= 11;
  bool get checkVisitorPass => day >= 13;
  bool get allowVendors => day >= 15;
  bool get checkAppointment => day >= 17;
  bool get checkArea => day >= 19;
  bool get checkCode => day >= 22;
  bool get checkPassExpiry => day >= 25;
  int get visitors => 6 + min((day - 1) ~/ 4, 6);
  String get chapter => day < 5
      ? 'CONTROL DE ALUMNOS'
      : day < 11
      ? 'PERSONAL Y ACCESOS'
      : day < 17
      ? 'FAMILIAS Y ENTREGAS'
      : day < 25
      ? 'AGENDA DE VISITAS'
      : 'PROTOCOLO REFORZADO';
  int get chapterNumber => day < 5
      ? 1
      : day < 11
      ? 2
      : day < 17
      ? 3
      : day < 25
      ? 4
      : 5;

  List<String> get instructions => [
    'Solo entra quien tenga identificación y aparezca en el registro oficial.',
    'Compara nombre, matrícula y tipo de persona con el registro.',
    if (checkExpiry) 'Rechaza credenciales escolares vencidas.',
    if (checkGroup) 'El grupo del alumno debe coincidir con el padrón.',
    if (checkStatus) 'Las personas suspendidas no pueden acceder.',
    if (allowStaff) 'El personal necesita gafete de su categoría correcta.',
    if (checkPhoto) 'Comprueba la fotografía de quien está en la ventanilla.',
    if (restrictedGroup != null)
      '$restrictedGroup utiliza la entrada norte, no esta portería.',
    if (checkDailyClearance)
      'Revisa la lista diaria de autorizaciones: solo entra quien figure como HABILITADO.',
    if (allowGuardians)
      'Los familiares solo pueden solicitar acceso si figuran en el registro.',
    if (checkVisitorPass)
      'Familiares y proveedores deben presentar un pase de visita.',
    if (allowVendors)
      'Cada entrega debe coincidir con la orden oficial del proveedor.',
    if (checkAppointment)
      'La cita del pase debe corresponder a la jornada actual.',
    if (checkArea)
      'El área de acceso en el pase debe coincidir con la autorizada.',
    if (checkCode)
      'Comprueba el código de autorización del pase contra el registro.',
    if (checkPassExpiry) 'Los pases de visita también tienen vencimiento.',
  ];
}

class GateStudent {
  const GateStudent({
    required this.name,
    required this.id,
    required this.group,
    required this.face,
    required this.active,
    this.role = GateRole.student,
    this.clearedToday = true,
    this.area = 'PORTERÍA',
    this.referenceCode = 'A-000',
    this.hostId = '',
    this.company = '',
    this.deliveryCode = '',
  });

  final String name;
  final String id;
  final String group;
  final int face;
  final bool active;
  final GateRole role;
  final bool clearedToday;
  final String area;
  final String referenceCode;
  final String hostId;
  final String company;
  final String deliveryCode;
}

class GateVisitor {
  const GateVisitor({
    required this.spokenName,
    required this.face,
    required this.badgeName,
    required this.badgeId,
    required this.badgeGroup,
    required this.badgeFace,
    required this.validThrough,
    required this.hasBadge,
    this.role = GateRole.student,
    this.badgeRole = GateRole.student,
    this.hasPass = false,
    this.passCode = '',
    this.passHostId = '',
    this.passArea = '',
    this.passCompany = '',
    this.passDeliveryCode = '',
    this.passAppointmentDay = 1,
    this.passValidThrough = 1,
  });

  final String spokenName;
  final int face;
  final String badgeName;
  final String badgeId;
  final String badgeGroup;
  final int badgeFace;
  final int validThrough;
  final bool hasBadge;
  final GateRole role;
  final GateRole badgeRole;
  final bool hasPass;
  final String passCode;
  final String passHostId;
  final String passArea;
  final String passCompany;
  final String passDeliveryCode;
  final int passAppointmentDay;
  final int passValidThrough;
}

class GateCase {
  const GateCase({
    required this.day,
    required this.index,
    required this.visitor,
    required this.registry,
    required this.issue,
    required this.rules,
    this.issues = const [],
  });

  final int day;
  final int index;
  final GateVisitor visitor;
  final List<GateStudent> registry;
  final GateIssue issue;
  final List<GateIssue> issues;
  final GateRules rules;

  GateStudent? get student {
    if (!visitor.hasBadge) return null;
    for (final candidate in registry) {
      if (candidate.id == visitor.badgeId) return candidate;
    }
    return null;
  }

  List<String> get rejectionReasons {
    final problems = <String>[];
    if (!visitor.hasBadge) return ['No presentó una identificación de acceso.'];
    final official = student;
    if (official == null) {
      return ['La matrícula o folio no aparece en el registro.'];
    }
    if (visitor.spokenName != visitor.badgeName ||
        official.name != visitor.badgeName) {
      problems.add(
        'El nombre no coincide con la identificación y el registro.',
      );
    }
    if (official.role != visitor.badgeRole) {
      problems.add(
        'La categoría del gafete no coincide con el registro oficial.',
      );
    }
    if (rules.checkExpiry && visitor.validThrough < day) {
      problems.add('La identificación está vencida.');
    }
    if (rules.checkGroup &&
        visitor.role == GateRole.student &&
        visitor.badgeGroup != official.group) {
      problems.add('El grupo de la credencial no coincide con el padrón.');
    }
    if (rules.checkStatus && !official.active) {
      problems.add('La persona figura como suspendida en el registro.');
    }
    if (rules.checkPhoto && visitor.badgeFace != visitor.face) {
      problems.add('La fotografía no coincide con quien solicita el acceso.');
    }
    if (rules.restrictedGroup != null &&
        official.role == GateRole.student &&
        official.group == rules.restrictedGroup) {
      problems.add('Este grupo debe entrar por la puerta norte.');
    }
    if (rules.checkDailyClearance && !official.clearedToday) {
      problems.add('No tiene autorización de acceso en la lista del día.');
    }
    final needsPass =
        visitor.role == GateRole.guardian || visitor.role == GateRole.vendor;
    if (needsPass && rules.checkVisitorPass) {
      if (!visitor.hasPass) {
        problems.add('No presentó un pase de visita.');
      } else {
        if (visitor.role == GateRole.guardian &&
            visitor.passHostId != official.hostId) {
          problems.add(
            'El alumno a cargo no coincide con la autorización familiar.',
          );
        }
        if (visitor.role == GateRole.vendor &&
            visitor.passDeliveryCode != official.deliveryCode) {
          problems.add(
            'La orden de entrega no coincide con el registro de proveedores.',
          );
        }
        if (rules.checkAppointment && visitor.passAppointmentDay != day) {
          problems.add('La cita está programada para otra jornada.');
        }
        if (rules.checkArea && visitor.passArea != official.area) {
          problems.add('El pase autoriza otra área, no la solicitada.');
        }
        if (rules.checkCode && visitor.passCode != official.referenceCode) {
          problems.add(
            'El código de autorización no coincide con el registro.',
          );
        }
        if (rules.checkPassExpiry && visitor.passValidThrough < day) {
          problems.add('El pase de visita está vencido.');
        }
      }
    }
    return problems;
  }

  String? get rejectionReason =>
      rejectionReasons.isEmpty ? null : rejectionReasons.join(' ');
  bool get shouldAllow => rejectionReasons.isEmpty;
}

class GateGenerator {
  const GateGenerator._();

  static const studentPortraits = <int>[
    0,
    1,
    2,
    3,
    4,
    5,
    6,
    7,
    8,
    9,
    10,
    11,
    16,
    17,
    18,
    19,
    20,
    21,
    22,
    23,
    24,
    25,
    26,
    27,
  ];
  static const adultPortraits = <int>[12, 13, 14, 15, 28, 29, 30, 31];

  static int portraitFor(int day, int index, GateRole role) {
    final portraits = role == GateRole.student
        ? studentPortraits
        : adultPortraits;
    final rules = rulesFor(day);
    var ordinal = 0;
    for (var previous = 0; previous < index; previous++) {
      final rng = _caseRandom(rules.day, previous);
      if (_roleFor(rules, previous, rng) == role) ordinal++;
    }
    final offset = role == GateRole.student
        ? day * 11
        : day * 3 + role.index * 3;
    return portraits[(offset + ordinal * 5) % portraits.length];
  }

  static int alternatePortrait(int face, GateRole role) {
    final portraits = role == GateRole.student
        ? studentPortraits
        : adultPortraits;
    final position = portraits.indexOf(face);
    return portraits[(position + 1) % portraits.length];
  }

  static const portraitNames = <String>[
    'Amoura',
    'Angelo',
    'Angie',
    'Antonio',
    'Ari',
    'Avery',
    'Brinley',
    'Chase',
    'Dawson',
    'Felix',
    'Finn',
    'Gina',
    'Roberto Navarro',
    'Elena Cortés',
    'Miguel Delgado',
    'Patricia Aguilar',
    'Hanna',
    'Inaya',
    'Ismael',
    'Jennifer',
    'Juan',
    'Kora',
    'Luis',
    'Matteo',
    'Myla',
    'Otto',
    'Rafael',
    'Renata',
    'Francisco Mora',
    'Rosa Carrillo',
    'Héctor Vela',
    'Mónica Estrada',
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
    false,
    false,
    false,
    true,
    false,
    true,
    false,
    true,
    true,
    true,
    false,
    true,
    false,
    true,
    false,
    false,
    true,
    false,
    false,
    true,
    false,
    true,
    false,
    true,
  ];

  static const groups = ['1A', '1B', '2A', '2B', '3A', '3B'];
  static const firstNames = [
    'Alex',
    'Camila',
    'Renata',
    'Leo',
    'Mateo',
    'Diana',
    'Emma',
    'Bruno',
    'Valeria',
    'Nicolás',
    'Regina',
    'Gael',
    'Mía',
    'Emiliano',
    'Sofía',
    'Diego',
    'Luisa',
    'Ian',
    'Ximena',
    'Iker',
    'Andrea',
    'Samuel',
    'Paula',
    'Iván',
    'Natalia',
    'Julián',
    'Elena',
    'Sara',
    'Daniel',
    'Aitana',
  ];
  static const surnames = [
    'García',
    'López',
    'Martínez',
    'Sánchez',
    'Mendoza',
    'Torres',
    'Vargas',
    'Flores',
    'Rivera',
    'Salazar',
    'Castillo',
    'Morales',
    'Ruiz',
    'Ortega',
    'Herrera',
    'Cortés',
    'Aguilar',
    'Pérez',
    'Reyes',
    'Navarro',
    'Soto',
    'Campos',
    'Fuentes',
    'Delgado',
  ];
  static const areas = [
    'DIRECCIÓN',
    'BIBLIOTECA',
    'ADMINISTRACIÓN',
    'ALMACÉN',
    'ENFERMERÍA',
  ];
  static const companies = [
    'PAPELERÍA DEL SOL',
    'ALIMENTOS RÍO',
    'LIBROS DEL CENTRO',
    'SUMINISTROS DEL SUR',
  ];

  static GateRules rulesFor(int day) {
    final safeDay = max(day, 1);
    return GateRules(
      day: safeDay,
      restrictedGroup: safeDay >= 8
          ? groups[(safeDay + 1) % groups.length]
          : null,
    );
  }

  static String _name(Random rng) =>
      '${firstNames[rng.nextInt(firstNames.length)]} ${surnames[rng.nextInt(surnames.length)]}';

  static GateStudent _student(
    Random rng, {
    GateRole role = GateRole.student,
    bool active = true,
    int? faceOverride,
  }) {
    final prefix = switch (role) {
      GateRole.student => 'AL',
      GateRole.staff => 'PR',
      GateRole.guardian => 'FA',
      GateRole.vendor => 'PV',
    };
    _name(rng);
    final id = '$prefix-${10000 + rng.nextInt(90000)}';
    final group = role == GateRole.student
        ? groups[rng.nextInt(groups.length)]
        : role == GateRole.staff
        ? 'DOCENTES'
        : 'EXTERNO';
    final face =
        faceOverride ??
        (role == GateRole.student
            ? studentPortraits[rng.nextInt(studentPortraits.length)]
            : adultPortraits[rng.nextInt(adultPortraits.length)]);
    final area = role == GateRole.student
        ? 'AULAS'
        : areas[rng.nextInt(areas.length)];
    final referenceCode = 'AU-${1000 + rng.nextInt(9000)}';
    final hostId = 'AL-${10000 + rng.nextInt(90000)}';
    final company = role == GateRole.vendor
        ? companies[rng.nextInt(companies.length)]
        : '';
    final deliveryCode = 'OC-${1000 + rng.nextInt(9000)}';
    return GateStudent(
      name: portraitNames[face],
      id: id,
      group: group,
      face: face,
      active: active,
      role: role,
      area: area,
      referenceCode: referenceCode,
      hostId: hostId,
      company: company,
      deliveryCode: deliveryCode,
    );
  }

  static List<GateRole> _roles(GateRules rules) => [
    GateRole.student,
    if (rules.allowStaff) GateRole.staff,
    if (rules.allowGuardians) GateRole.guardian,
    if (rules.allowVendors) GateRole.vendor,
  ];

  static List<GateIssue> _issues(GateRules rules, GateRole role) => [
    GateIssue.noBadge,
    GateIssue.notRegistered,
    GateIssue.nameMismatch,
    if (rules.checkExpiry) GateIssue.expiredBadge,
    if (rules.checkStatus) GateIssue.suspended,
    if (rules.checkPhoto) GateIssue.photoMismatch,
    if (rules.checkDailyClearance) GateIssue.dailyClearance,
    if (role == GateRole.student && rules.checkGroup) GateIssue.wrongGroup,
    if (role == GateRole.student && rules.restrictedGroup != null)
      GateIssue.alternateEntrance,
    if (role != GateRole.student && rules.allowStaff) GateIssue.wrongRole,
    if (role == GateRole.guardian && rules.checkVisitorPass)
      GateIssue.guardianLink,
    if (role == GateRole.vendor && rules.checkVisitorPass)
      GateIssue.deliveryOrder,
    if ((role == GateRole.guardian || role == GateRole.vendor) &&
        rules.checkVisitorPass)
      GateIssue.missingVisitorPass,
    if ((role == GateRole.guardian || role == GateRole.vendor) &&
        rules.checkAppointment)
      GateIssue.appointmentMismatch,
    if ((role == GateRole.guardian || role == GateRole.vendor) &&
        rules.checkArea)
      GateIssue.accessArea,
    if ((role == GateRole.guardian || role == GateRole.vendor) &&
        rules.checkCode)
      GateIssue.authorizationCode,
    if ((role == GateRole.guardian || role == GateRole.vendor) &&
        rules.checkPassExpiry)
      GateIssue.expiredPass,
  ];

  static Random _caseRandom(int day, int index) =>
      Random((day * 100003 + index * 7919 + 601) & 0x7fffffff);

  static GateRole _roleFor(GateRules rules, int index, Random rng) {
    if (rules.day == 5 && index == 0) return GateRole.staff;
    if (rules.day == 11 && index == 0) return GateRole.guardian;
    if (rules.day == 15 && index == 0) return GateRole.vendor;
    final roles = _roles(rules);
    return roles[rng.nextInt(roles.length)];
  }

  static GateCase generate(int day, int index) {
    final rules = rulesFor(day);
    final rng = _caseRandom(rules.day, index);
    final availableRoles = _roles(rules);
    final role = _roleFor(rules, index, rng);
    final pool = _issues(rules, role);
    final noneChance = max(29, 53 - rules.day ~/ 3);
    final issue = rng.nextInt(100) < noneChance
        ? GateIssue.none
        : pool[rng.nextInt(pool.length)];
    final applied = <GateIssue>[if (issue != GateIssue.none) issue];
    if (rules.day >= 27 && issue != GateIssue.none && rng.nextInt(100) < 21) {
      final candidates = pool
          .where(
            (item) =>
                item != issue &&
                item != GateIssue.noBadge &&
                item != GateIssue.notRegistered &&
                item != GateIssue.missingVisitorPass,
          )
          .toList();
      if (candidates.isNotEmpty) {
        applied.add(candidates[rng.nextInt(candidates.length)]);
      }
    }

    var current = _student(
      rng,
      role: role,
      active: !applied.contains(GateIssue.suspended),
      faceOverride: portraitFor(rules.day, index, role),
    );
    if (role == GateRole.student && rules.restrictedGroup != null) {
      final desired = applied.contains(GateIssue.alternateEntrance)
          ? rules.restrictedGroup!
          : (groups.where((group) => group != rules.restrictedGroup).toList()
                  ..shuffle(rng))
                .first;
      current = GateStudent(
        name: current.name,
        id: current.id,
        group: desired,
        face: current.face,
        active: current.active,
        role: current.role,
        clearedToday: !applied.contains(GateIssue.dailyClearance),
        area: current.area,
        referenceCode: current.referenceCode,
        hostId: current.hostId,
        company: current.company,
        deliveryCode: current.deliveryCode,
      );
    } else if (applied.contains(GateIssue.dailyClearance)) {
      current = GateStudent(
        name: current.name,
        id: current.id,
        group: current.group,
        face: current.face,
        active: current.active,
        role: current.role,
        clearedToday: false,
        area: current.area,
        referenceCode: current.referenceCode,
        hostId: current.hostId,
        company: current.company,
        deliveryCode: current.deliveryCode,
      );
    }

    final unregistered = applied.contains(GateIssue.notRegistered);
    final roster = <GateStudent>[];
    if (!unregistered) roster.add(current);
    final rosterSize = min(12, 5 + (rules.day - 1) ~/ 6);
    while (roster.length < rosterSize) {
      final other = _student(
        rng,
        role: availableRoles[rng.nextInt(availableRoles.length)],
      );
      if (other.id != current.id &&
          roster.every((entry) => entry.id != other.id)) {
        roster.add(other);
      }
    }
    roster.shuffle(rng);
    final otherGroups = groups
        .where((group) => group != current.group)
        .toList();
    final differentRole = GateRole.values.firstWhere((value) => value != role);
    final nextFace = alternatePortrait(current.face, role);
    final differentName = _name(rng);
    final visitor = GateVisitor(
      spokenName: current.name,
      face: current.face,
      badgeName: applied.contains(GateIssue.nameMismatch)
          ? (differentName == current.name
                ? '${current.name} Jr.'
                : differentName)
          : current.name,
      badgeId: current.id,
      badgeGroup: applied.contains(GateIssue.wrongGroup)
          ? otherGroups[rng.nextInt(otherGroups.length)]
          : current.group,
      badgeFace: applied.contains(GateIssue.photoMismatch)
          ? nextFace
          : current.face,
      validThrough: applied.contains(GateIssue.expiredBadge)
          ? rules.day - 1
          : rules.day + 10 + rng.nextInt(80),
      hasBadge: !applied.contains(GateIssue.noBadge),
      role: role,
      badgeRole: applied.contains(GateIssue.wrongRole) ? differentRole : role,
      hasPass:
          !applied.contains(GateIssue.missingVisitorPass) &&
          (role == GateRole.guardian || role == GateRole.vendor),
      passCode: applied.contains(GateIssue.authorizationCode)
          ? 'AU-0000'
          : current.referenceCode,
      passHostId: applied.contains(GateIssue.guardianLink)
          ? 'AL-00000'
          : current.hostId,
      passArea: applied.contains(GateIssue.accessArea)
          ? areas.firstWhere((area) => area != current.area)
          : current.area,
      passCompany: current.company,
      passDeliveryCode: applied.contains(GateIssue.deliveryOrder)
          ? 'OC-0000'
          : current.deliveryCode,
      passAppointmentDay: applied.contains(GateIssue.appointmentMismatch)
          ? rules.day + 1
          : rules.day,
      passValidThrough: applied.contains(GateIssue.expiredPass)
          ? rules.day - 1
          : rules.day + 2,
    );
    return GateCase(
      day: rules.day,
      index: index,
      visitor: visitor,
      registry: List.unmodifiable(roster),
      issue: issue,
      issues: List.unmodifiable(applied),
      rules: rules,
    );
  }
}
