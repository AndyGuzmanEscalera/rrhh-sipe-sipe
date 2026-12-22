import 'package:flutter/material.dart';
import 'package:rrhh_repository/rrhh_repository.dart';

import '../../upsert_employees/helpers/employee_shift_labels.dart';
import '../../upsert_employees/helpers/employee_shift_vigence_ui.dart';

Future<void> showEmployeeShiftBulkAssignDialog({
  required BuildContext context,
  required List<WorkShift> shifts,
  required Future<List<String>> Function() loadEmployeeIds,
  required Future<BulkShiftAssignmentResult?> Function({
    required List<String> employeeIds,
    required String? shiftId,
    required DateTime effectiveFrom,
    required bool acknowledgeHistoricalVigence,
  }) runBulk,
}) async {
  if (shifts.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No hay turnos activos en el catálogo.')),
    );
    return;
  }
  var shiftId = shifts.first.id;
  var effectiveFrom = employeeShiftDayOnly(DateTime.now());
  final ids = await loadEmployeeIds();
  if (!context.mounted) return;
  if (ids.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No hay funcionarios que coincidan con los filtros actuales.')),
    );
    return;
  }
  if (ids.length > 500) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Seleccione como máximo 500 funcionarios (refine los filtros).'),
      ),
    );
    return;
  }

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) {
        final removing = shiftId == employeeShiftNoneValue;
        return AlertDialog(
          title: const Text('Asignación masiva de turno'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Funcionarios afectados: ${ids.length} (según filtros y búsqueda actual).'),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: shiftId,
                    decoration: const InputDecoration(labelText: 'Turno'),
                    items: [
                      const DropdownMenuItem(
                        value: employeeShiftNoneValue,
                        child: Text('Retirar turno asignado'),
                      ),
                      for (final shift in shifts)
                        DropdownMenuItem(
                          value: shift.id,
                          child: Text('${shift.name} · ${employeeShiftScheduleSummary(shift)}'),
                        ),
                    ],
                    onChanged: (v) => setState(() => shiftId = v ?? shiftId),
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Vigente desde'),
                    subtitle: Text(employeeShiftEffectiveFromIso(effectiveFrom)),
                    trailing: const Icon(Icons.calendar_today_outlined),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                        initialDate: effectiveFrom,
                      );
                      if (picked != null) {
                        setState(() => effectiveFrom = employeeShiftDayOnly(picked));
                      }
                    },
                  ),
                  if (!removing)
                    Text(
                      employeeShiftEffectiveFromHint(
                            shiftSelection: shiftId,
                            initialShiftSelection: employeeShiftNoneValue,
                            effectiveFrom: effectiveFrom,
                          ) ??
                          '',
                      style: const TextStyle(fontSize: 12),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Aplicar')),
          ],
        );
      },
    ),
  );
  if (confirmed != true || !context.mounted) return;

  var acknowledge = false;
  if (employeeShiftIsHistoricalDate(effectiveFrom)) {
    acknowledge = await confirmEmployeeShiftHistoricalVigence(
      context,
      effectiveFrom: effectiveFrom,
      assigning: shiftId != employeeShiftNoneValue,
    );
    if (!acknowledge || !context.mounted) return;
  }

  final result = await runBulk(
    employeeIds: ids,
    shiftId: shiftId == employeeShiftNoneValue ? null : shiftId,
    effectiveFrom: effectiveFrom,
    acknowledgeHistoricalVigence: acknowledge,
  );
  if (!context.mounted || result == null) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        'Turno actualizado: ${result.successCount} correctos, ${result.failedCount} con error.',
      ),
    ),
  );
}