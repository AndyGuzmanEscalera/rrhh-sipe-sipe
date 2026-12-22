import 'package:rrhh_repository/rrhh_repository.dart';

import 'shift_role_editor_state.dart';

/// Asignaciones explícitas (horario especial o descanso en una celda).
int countExplicitAssignments(ShiftRoleEditorDraft draft) {
  var count = 0;
  for (final member in draft.members) {
    count += member.exceptions.values
        .where((o) => o.isRest || o.targetSlotKey != null)
        .length;
  }
  return count;
}

/// Establece un único horario participante (conserva `clientKey` del primer slot si existe).
void setSingleWorkShift(ShiftRoleEditorDraft draft, WorkShift shift) {
  if (draft.slots.isEmpty) {
    draft.slots.add(
      ShiftRoleEditorSlot(
        clientKey: draft.newSlotKey(),
        workShiftId: shift.id,
        label: shift.name,
      ),
    );
    return;
  }

  final primary = draft.slots.first;
  if (draft.slots.length == 1 &&
      primary.workShiftId == shift.id &&
      primary.label == shift.name) {
    return;
  }

  final preservedKey = primary.clientKey;
  final serverId = primary.serverId;
  final working = primary.workingWeekdays;
  final rest = primary.restWeekdays;
  final removedKeys =
      draft.slots.map((s) => s.clientKey).where((k) => k != preservedKey).toSet();

  draft.slots
    ..clear()
    ..add(
      ShiftRoleEditorSlot(
        clientKey: preservedKey,
        serverId: serverId,
        workShiftId: shift.id,
        label: shift.name,
        workingWeekdays: working,
        restWeekdays: rest,
      ),
    );

  for (final member in draft.members) {
    member.slotKey = preservedKey;
    for (final entry in member.exceptions.entries.toList()) {
      final override = entry.value;
      if (override.targetSlotKey != null &&
          removedKeys.contains(override.targetSlotKey)) {
        member.exceptions[entry.key] = ShiftRoleCellOverride(
          isRest: override.isRest,
          isUnplanned: override.isUnplanned,
          targetSlotKey: preservedKey,
        );
      }
    }
  }
}

void addMemberToDraft(
  ShiftRoleEditorDraft draft,
  String employeeId,
  String slotKey,
) {
  if (draft.memberForEmployee(employeeId) != null) return;
  draft.members.add(
    ShiftRoleEditorMember(
      employeeId: employeeId,
      slotKey: slotKey,
      validFrom: DateTime(draft.validFrom.year, draft.validFrom.month, draft.validFrom.day),
      validTo: DateTime(draft.validTo.year, draft.validTo.month, draft.validTo.day),
    ),
  );
}