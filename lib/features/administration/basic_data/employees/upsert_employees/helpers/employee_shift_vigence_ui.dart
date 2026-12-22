import 'package:flutter/material.dart';

DateTime employeeShiftDayOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

bool employeeShiftIsHistoricalDate(DateTime effectiveFrom) {
  final today = employeeShiftDayOnly(DateTime.now());
  return employeeShiftDayOnly(effectiveFrom).isBefore(today);
}

String employeeShiftEffectiveFromIso(DateTime effectiveFrom) =>
  '${effectiveFrom.year.toString().padLeft(4, '0')}-'
    '${effectiveFrom.month.toString().padLeft(2, '0')}-'
    '${effectiveFrom.day.toString().padLeft(2, '0')}';

/// RRHH confirma vigencia retroactiva (auditoría en servidor).
Future<bool> confirmEmployeeShiftHistoricalVigence(
  BuildContext context, {
  required DateTime effectiveFrom,
  required bool assigning,
}) async {
  final date = employeeShiftEffectiveFromIso(effectiveFrom);
  final action = assigning ? 'asignará' : 'aplicará';
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Vigencia histórica del turno'),
      content: Text(
        'El cambio $action con vigencia desde $date, anterior a hoy. '
        'La asistencia de ese periodo se evaluará con este turno cuando corresponda. '
        'El sistema registrará el cambio en el historial de asignaciones.\n\n'
        '¿Confirma la vigencia histórica?',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirmar')),
      ],
    ),
  );
  return result == true;
}