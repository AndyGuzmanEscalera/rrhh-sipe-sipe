import 'package:flutter/material.dart';
import 'package:rrhh_repository/rrhh_repository.dart';

import 'shift_role_editor_state.dart';
import 'shift_role_schedule_summary.dart';

/// Abre el selector de horarios del catálogo (siempre muestra feedback al usuario).
Future<List<WorkShift>?> showShiftRoleAddScheduleDialog({
  required BuildContext context,
  required List<WorkShift> catalog,
  required Set<String> alreadyIncludedShiftIds,
}) async {
  if (catalog.isEmpty) {
    await showDialog<void>(
      context: context,
      useRootNavigator: true,
      builder: (context) => AlertDialog(
        title: const Text('Sin horarios en catálogo'),
        content: const Text(
          'No hay horarios cargados desde RRHH. Verifique la conexión o configure '
          'horarios en el catálogo antes de crear un rol.',
        ),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Entendido')),
        ],
      ),
    );
    return null;
  }

  final available =
      catalog.where((s) => !alreadyIncludedShiftIds.contains(s.id)).toList();

  if (available.isEmpty) {
    await showDialog<void>(
      context: context,
      useRootNavigator: true,
      builder: (context) => AlertDialog(
        title: const Text('Horarios ya agregados'),
        content: const Text(
          'Todos los horarios del catálogo ya están incluidos en este rol. '
          'Puede retirar uno para volver a agregarlo o editar los existentes.',
        ),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Entendido')),
        ],
      ),
    );
    return null;
  }

  return showDialog<List<WorkShift>>(
    context: context,
    useRootNavigator: true,
    builder: (context) => _ShiftRoleAddScheduleDialog(available: available),
  );
}

class _ShiftRoleAddScheduleDialog extends StatefulWidget {
  const _ShiftRoleAddScheduleDialog({required this.available});

  final List<WorkShift> available;

  @override
  State<_ShiftRoleAddScheduleDialog> createState() => _ShiftRoleAddScheduleDialogState();
}

class _ShiftRoleAddScheduleDialogState extends State<_ShiftRoleAddScheduleDialog> {
  final Set<String> _selected = {};

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Agregar horario'),
      content: SizedBox(
        width: 520,
        height: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Seleccione uno o varios horarios de trabajo para este rol.',
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.builder(
                itemCount: widget.available.length,
                itemBuilder: (context, index) {
                  final shift = widget.available[index];
                  final checked = _selected.contains(shift.id);
                  return CheckboxListTile(
                    value: checked,
                    onChanged: (v) => setState(() {
                      if (v == true) {
                        _selected.add(shift.id);
                      } else {
                        _selected.remove(shift.id);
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
          onPressed: _selected.isEmpty
              ? null
              : () {
                  Navigator.pop(
                    context,
                    widget.available.where((s) => _selected.contains(s.id)).toList(),
                  );
                },
          child: const Text('Agregar'),
        ),
      ],
    );
  }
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