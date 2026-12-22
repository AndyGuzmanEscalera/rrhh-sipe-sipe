import 'package:flutter/material.dart';
import 'package:rrhh_repository/rrhh_repository.dart';

import 'shift_role_editor_state.dart';
import 'shift_role_schedule_summary.dart';

/// Elige uno o varios horarios del catálogo para incluir en el rol.
Future<List<WorkShift>?> showShiftRoleAddScheduleDialog({
  required BuildContext context,
  required List<WorkShift> catalog,
  required Set<String> alreadyIncludedShiftIds,
}) async {
  final available =
      catalog.where((s) => !alreadyIncludedShiftIds.contains(s.id)).toList();
  if (available.isEmpty) return const [];

  final selected = <String>{};

  return showDialog<List<WorkShift>>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setLocal) {
        return AlertDialog(
          title: const Text('Agregar horario'),
          content: SizedBox(
            width: 520,
            height: 420,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Seleccione los horarios de trabajo que participarán en este rol.',
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: ListView.builder(
                    itemCount: available.length,
                    itemBuilder: (context, index) {
                      final shift = available[index];
                      final checked = selected.contains(shift.id);
                      return CheckboxListTile(
                        value: checked,
                        onChanged: (v) => setLocal(() {
                          if (v == true) {
                            selected.add(shift.id);
                          } else {
                            selected.remove(shift.id);
                          }
                        }),
                        title: Text(shift.name),
                        subtitle: Text(
                          '${turnoResumenHorario(shift)} · ${turnoJornadaEtiqueta(shift)}',
                        ),
                        isThreeLine: true,
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: selected.isEmpty
                  ? null
                  : () {
                      Navigator.pop(
                        context,
                        available.where((s) => selected.contains(s.id)).toList(),
                      );
                    },
              child: const Text('Agregar'),
            ),
          ],
        );
      },
    ),
  );
}

void appendShiftsToDraft(
  ShiftRoleEditorDraft draft,
  List<WorkShift> shifts,
) {
  for (final shift in shifts) {
    if (draft.slots.any((s) => s.workShiftId == shift.id)) continue;
    draft.slots.add(
      ShiftRoleEditorSlot(
        clientKey: draft.newSlotKey(),
        workShiftId: shift.id,
        label: shift.name,
      ),
    );
  }
}