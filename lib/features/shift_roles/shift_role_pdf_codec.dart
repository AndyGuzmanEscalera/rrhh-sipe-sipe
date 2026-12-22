import 'package:rrhh_repository/rrhh_repository.dart';

import 'shift_role_editor_logic.dart';
import 'shift_role_editor_state.dart';
import 'shift_role_weekdays.dart';

class ShiftRolePdfLegendEntry {
  const ShiftRolePdfLegendEntry({
    required this.code,
    required this.description,
  });

  final String code;
  final String description;
}

/// Códigos cortos para celdas y leyenda del PDF mensual.
class ShiftRolePdfCodec {
  ShiftRolePdfCodec._({
    required this.slotCodeByKey,
    required this.legend,
  });

  final Map<String, String> slotCodeByKey;
  final List<ShiftRolePdfLegendEntry> legend;

  factory ShiftRolePdfCodec.build({
    required ShiftRoleEditorDraft draft,
    required Map<String, WorkShift> shiftsById,
  }) {
    final slotCodeByKey = <String, String>{};
    final used = <String>{'H', 'D'};
    for (final slot in draft.slots) {
      final code = _allocateSlotCode(slot.label, used);
      slotCodeByKey[slot.clientKey] = code;
      used.add(code);
    }

    final legend = <ShiftRolePdfLegendEntry>[
      const ShiftRolePdfLegendEntry(code: 'H', description: 'Horario habitual'),
      const ShiftRolePdfLegendEntry(code: 'D', description: 'Descanso'),
    ];
    for (final slot in draft.slots) {
      final code = slotCodeByKey[slot.clientKey]!;
      final shift = shiftsById[slot.workShiftId];
      final hours = shift?.blocks.map((b) => b.hours).join('–') ?? '';
      final label = slot.label.trim().isEmpty ? (shift?.name ?? 'Turno') : slot.label.trim();
      legend.add(
        ShiftRolePdfLegendEntry(
          code: code,
          description: hours.isEmpty ? label : '$label ($hours)',
        ),
      );
    }
    return ShiftRolePdfCodec._(slotCodeByKey: slotCodeByKey, legend: legend);
  }

  String cellCode(ShiftRoleEditorDraft draft, ShiftRoleEditorMember member, DateTime day) {
    final kind = draft.resolveCellKind(member, day);
    if (kind == 'rest') return 'D';
    if (kind == 'unplanned') return 'H';
    if (kind == 'work') {
      return slotCodeByKey[member.slotKey] ?? 'H';
    }
    if (kind.startsWith('slot:')) {
      final key = kind.substring(5);
      return slotCodeByKey[key] ?? 'T';
    }
    return 'H';
  }

  static String _allocateSlotCode(String label, Set<String> used) {
    final lower = label.toLowerCase();
    if (lower.contains('madrugada') && !used.contains('M')) return 'M';
    if (lower.contains('tarde') && !used.contains('T')) return 'T';
    if (lower.contains('noche') && !used.contains('N')) return 'N';
    final trimmed = label.trim();
    final runes = trimmed.isNotEmpty ? trimmed.runes.toList() : 'T'.runes.toList();
    final primary = String.fromCharCode(runes.first).toUpperCase();
    if (!used.contains(primary)) return primary;
    if (runes.length >= 2) {
      final two = '${String.fromCharCode(runes[0])}${String.fromCharCode(runes[1])}'.toUpperCase();
      if (!used.contains(two)) return two;
    }
    var n = 1;
    while (used.contains('T$n')) {
      n++;
    }
    return 'T$n';
  }
}

List<ShiftRoleEditorMember> shiftRoleMembersSortedByName(
  ShiftRoleEditorDraft draft,
  Map<String, EmployeeAdmin> employeesById,
) {
  final list = List<ShiftRoleEditorMember>.of(draft.members);
  list.sort((a, b) {
    final na = employeesById[a.employeeId]?.fullName ?? a.employeeId;
    final nb = employeesById[b.employeeId]?.fullName ?? b.employeeId;
    return na.toLowerCase().compareTo(nb.toLowerCase());
  });
  return list;
}

List<DateTime> shiftRolePeriodDays(ShiftRoleEditorDraft draft) {
  final days = <DateTime>[];
  for (var d = DateTime(draft.validFrom.year, draft.validFrom.month, draft.validFrom.day);
      !d.isAfter(draft.validTo);
      d = d.add(const Duration(days: 1))) {
    days.add(d);
  }
  return days;
}

int countShiftRolePdfSpecialCells(ShiftRoleEditorDraft draft) =>
    countExplicitAssignments(draft);