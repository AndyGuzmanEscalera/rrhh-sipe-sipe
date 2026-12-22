import 'shift_role_weekdays.dart';

class ShiftRoleCellOverride {
  const ShiftRoleCellOverride({
    this.isRest = false,
    this.isUnplanned = false,
    this.targetSlotKey,
  });

  final bool isRest;
  final bool isUnplanned;
  final String? targetSlotKey;

  bool get isEmpty => !isRest && !isUnplanned && targetSlotKey == null;
}

class ShiftRoleEditorMember {
  ShiftRoleEditorMember({
    required this.employeeId,
    required this.slotKey,
    required this.validFrom,
    required this.validTo,
    Map<String, ShiftRoleCellOverride>? exceptions,
  }) : exceptions = exceptions ?? {};

  final String employeeId;
  String slotKey;
  DateTime validFrom;
  DateTime validTo;
  final Map<String, ShiftRoleCellOverride> exceptions;

  String exceptionKey(DateTime day) =>
      DateTime(day.year, day.month, day.day).toIso8601String().split('T').first;
}

class ShiftRoleEditorSlot {
  ShiftRoleEditorSlot({
    required this.clientKey,
    required this.workShiftId,
    required this.label,
    this.serverId,
    this.workingWeekdays = defaultWorkingWeekdays,
    this.restWeekdays = defaultRestWeekdays,
  });

  final String clientKey;
  String? serverId;
  String workShiftId;
  String label;
  int workingWeekdays;
  int restWeekdays;
}

class ShiftRoleEditorDraft {
  ShiftRoleEditorDraft({
    required this.name,
    required this.validFrom,
    required this.validTo,
    this.campaignId,
    this.description,
    this.organizationalUnitId,
    this.status = 'draft',
    List<ShiftRoleEditorSlot>? slots,
    List<ShiftRoleEditorMember>? members,
  })  : slots = List<ShiftRoleEditorSlot>.of(slots ?? []),
        members = List<ShiftRoleEditorMember>.of(members ?? []);

  String? campaignId;
  String name;
  String? description;
  DateTime validFrom;
  DateTime validTo;
  String? organizationalUnitId;
  String status;
  final List<ShiftRoleEditorSlot> slots;
  final List<ShiftRoleEditorMember> members;

  static ShiftRoleEditorDraft empty({List<ShiftRoleEditorSlot>? slots}) {
    final today = DateTime.now();
    final from = DateTime(today.year, today.month, today.day);
    // Periodo corto por defecto (5 días inclusivos); el usuario ajusta en el formulario.
    final to = from.add(const Duration(days: 4));
    return ShiftRoleEditorDraft(
      name: '',
      validFrom: from,
      validTo: to,
      slots: slots ?? <ShiftRoleEditorSlot>[],
      members: <ShiftRoleEditorMember>[],
    );
  }

  factory ShiftRoleEditorDraft.fromDetail(Map<String, dynamic> detail) {
    final slots = <ShiftRoleEditorSlot>[];
    final members = <ShiftRoleEditorMember>[];
    final slotKeyByServer = <String, String>{};
    for (final raw in (detail['slots'] as List? ?? const [])) {
      final map = Map<String, dynamic>.from(raw as Map);
      final serverId = map['id'] as String;
      final clientKey = serverId;
      slotKeyByServer[serverId] = clientKey;
      slots.add(ShiftRoleEditorSlot(
        clientKey: clientKey,
        serverId: serverId,
        workShiftId: map['work_shift_id'] as String,
        label: map['label'] as String? ?? 'Turno',
        workingWeekdays: map['working_weekdays'] as int? ?? defaultWorkingWeekdays,
        restWeekdays: map['rest_weekdays'] as int? ?? defaultRestWeekdays,
      ));
      for (final memberRaw in (map['members'] as List? ?? const [])) {
        final memberMap = Map<String, dynamic>.from(memberRaw as Map);
        final exceptions = <String, ShiftRoleCellOverride>{};
        for (final excRaw in (memberMap['exceptions'] as List? ?? const [])) {
          final exc = Map<String, dynamic>.from(excRaw as Map);
          final date = exc['date'] as String;
          final targetId = exc['target_slot_id'] as String?;
          exceptions[date] = ShiftRoleCellOverride(
            isRest: exc['is_rest'] == true,
            isUnplanned: exc['is_unplanned'] == true,
            targetSlotKey:
                targetId != null ? slotKeyByServer[targetId] ?? targetId : null,
          );
        }
        members.add(ShiftRoleEditorMember(
          employeeId: memberMap['employee_id_external'] as String,
          slotKey: clientKey,
          validFrom: DateTime.parse(memberMap['valid_from'] as String),
          validTo: DateTime.parse(memberMap['valid_to'] as String),
          exceptions: exceptions,
        ));
      }
    }
    return ShiftRoleEditorDraft(
      campaignId: detail['id'] as String?,
      name: detail['name'] as String? ?? '',
      description: detail['description'] as String?,
      validFrom: DateTime.parse(detail['valid_from'] as String),
      validTo: DateTime.parse(detail['valid_to'] as String),
      organizationalUnitId:
          detail['organizational_unit_id_external'] as String?,
      status: detail['status'] as String? ?? 'draft',
      slots: slots,
      members: members,
    );
  }

  ShiftRoleEditorSlot? slotByKey(String key) {
    for (final slot in slots) {
      if (slot.clientKey == key) return slot;
    }
    return null;
  }

  ShiftRoleEditorMember? memberForEmployee(String employeeId) {
    for (final member in members) {
      if (member.employeeId == employeeId) return member;
    }
    return null;
  }

  void addEmployeesToSlot(Iterable<String> employeeIds, String slotKey) {
    assignEmployeesToSlot(employeeIds, slotKey);
  }

  void assignEmployeesToSlot(Iterable<String> employeeIds, String slotKey) {
    for (final id in employeeIds) {
      final existing = memberForEmployee(id);
      if (existing != null) {
        existing.slotKey = slotKey;
        existing.exceptions.clear();
        continue;
      }
      members.add(ShiftRoleEditorMember(
        employeeId: id,
        slotKey: slotKey,
        validFrom: validFrom,
        validTo: validTo,
      ));
    }
  }

  void moveMembersToSlot(Iterable<String> employeeIds, String slotKey) {
    for (final id in employeeIds) {
      final member = memberForEmployee(id);
      if (member == null) continue;
      member.slotKey = slotKey;
      member.exceptions.clear();
    }
  }

  void removeMembers(Iterable<String> employeeIds) {
    members.removeWhere((m) => employeeIds.contains(m.employeeId));
  }

  String resolveCellKind(ShiftRoleEditorMember member, DateTime day) {
    final key = member.exceptionKey(day);
    final override = member.exceptions[key];
    if (override != null) {
      if (override.isUnplanned) return 'unplanned';
      if (override.isRest) return 'rest';
      if (override.targetSlotKey != null) return 'slot:${override.targetSlotKey}';
    }
    final home = slotByKey(member.slotKey);
    if (home == null) return 'unplanned';
    return shiftRolePlanKind(day, home.workingWeekdays, home.restWeekdays);
  }

  String? resolveSlotKeyForCell(ShiftRoleEditorMember member, DateTime day) {
    final kind = resolveCellKind(member, day);
    if (kind.startsWith('slot:')) return kind.substring(5);
    if (kind == 'work') return member.slotKey;
    return null;
  }

  void setCell({
    required String employeeId,
    required DateTime day,
    bool? rest,
    bool? unplanned,
    String? targetSlotKey,
    bool clear = false,
  }) {
    final member = memberForEmployee(employeeId);
    if (member == null) return;
    final key = member.exceptionKey(day);
    if (clear) {
      member.exceptions.remove(key);
      return;
    }
    member.exceptions[key] = ShiftRoleCellOverride(
      isRest: rest == true,
      isUnplanned: unplanned == true,
      targetSlotKey: targetSlotKey,
    );
  }

  void applySlotToDays({
    required Iterable<String> employeeIds,
    required Iterable<DateTime> days,
    String? targetSlotKey,
    bool rest = false,
    bool unplanned = false,
    bool useSlotPattern = false,
  }) {
    for (final employeeId in employeeIds) {
      for (final day in days) {
        if (useSlotPattern) {
          setCell(employeeId: employeeId, day: day, clear: true);
          continue;
        }
        if (targetSlotKey != null) {
          setCell(
            employeeId: employeeId,
            day: day,
            targetSlotKey: targetSlotKey,
          );
        } else if (rest) {
          setCell(employeeId: employeeId, day: day, rest: true);
        } else if (unplanned) {
          setCell(employeeId: employeeId, day: day, unplanned: true);
        }
      }
    }
  }

  Map<String, Object?> toPayload() {
    final slotMembers = <String, List<Map<String, Object?>>>{};
    for (final slot in slots) {
      slotMembers[slot.clientKey] = [];
    }
    for (final member in members) {
      final list = slotMembers[member.slotKey];
      if (list == null) continue;
      list.add({
        'employee_id_external': member.employeeId,
        'valid_from': member.validFrom.toIso8601String().split('T').first,
        'valid_to': member.validTo.toIso8601String().split('T').first,
        'exceptions': member.exceptions.entries
            .map((entry) {
              final override = entry.value;
              String? targetSlotId;
              if (override.targetSlotKey != null) {
                final slot = slotByKey(override.targetSlotKey!);
                targetSlotId = slot?.serverId ?? override.targetSlotKey;
              }
              return {
                'date': entry.key,
                'is_rest': override.isRest,
                'is_unplanned': override.isUnplanned,
                if (targetSlotId != null) 'target_slot_id': targetSlotId,
              };
            })
            .toList(growable: false),
      });
    }
    return {
      'name': name.trim(),
      if (description != null && description!.trim().isNotEmpty)
        'description': description!.trim(),
      'valid_from': validFrom.toIso8601String().split('T').first,
      'valid_to': validTo.toIso8601String().split('T').first,
      if (organizationalUnitId != null)
        'organizational_unit_id_external': organizationalUnitId,
      'slots': [
        for (final slot in slots)
          {
            'client_key': slot.clientKey,
            'work_shift_id': slot.workShiftId,
            'label': slot.label,
            'working_weekdays': slot.workingWeekdays,
            'rest_weekdays': slot.restWeekdays,
            'members': slotMembers[slot.clientKey] ?? const [],
          },
      ],
    };
  }

  String newSlotKey() => 'slot-${DateTime.now().microsecondsSinceEpoch}';

  /// Conteo de celdas en el periodo del rol (todas las filas).
  Map<String, int> planningSummary() {
    var special = 0;
    var rest = 0;
    var unplanned = 0;
    for (final member in members) {
      var day = DateTime(validFrom.year, validFrom.month, validFrom.day);
      final end = DateTime(validTo.year, validTo.month, validTo.day);
      while (!day.isAfter(end)) {
        final kind = resolveCellKind(member, day);
        if (kind == 'rest') {
          rest++;
        } else if (kind == 'unplanned') {
          unplanned++;
        } else if (kind.startsWith('slot:') || kind == 'work') {
          special++;
        }
        day = day.add(const Duration(days: 1));
      }
    }
    return {
      'special': special,
      'rest': rest,
      'unplanned': unplanned,
    };
  }

  int countExceptionsOutsidePeriod(DateTime? newFrom, DateTime? newTo) {
    final from = newFrom != null
        ? DateTime(newFrom.year, newFrom.month, newFrom.day)
        : DateTime(validFrom.year, validFrom.month, validFrom.day);
    final to = newTo != null
        ? DateTime(newTo.year, newTo.month, newTo.day)
        : DateTime(validTo.year, validTo.month, validTo.day);
    var removed = 0;
    for (final member in members) {
      for (final key in member.exceptions.keys) {
        final day = DateTime.parse(key);
        final cell = DateTime(day.year, day.month, day.day);
        if (cell.isBefore(from) || cell.isAfter(to)) removed++;
      }
    }
    return removed;
  }
}