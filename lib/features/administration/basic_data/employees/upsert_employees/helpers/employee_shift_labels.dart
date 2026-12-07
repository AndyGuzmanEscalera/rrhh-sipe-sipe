import 'package:rrhh_repository/rrhh_repository.dart';

const employeeShiftNoneValue = 'none';

String employeeShiftKindLabel(WorkShift shift) {
  if (shift.blocks.isEmpty) return 'Sin bloques';
  if (shift.blocks.length >= 2) return 'Dividido';
  final block = shift.blocks.first;
  if (block.startsNextDay || block.endsNextDay) return 'Nocturno';
  return 'Continuo';
}

String employeeShiftScheduleSummary(WorkShift shift) {
  if (shift.blocks.isEmpty) return 'Sin horario definido';
  final hours = shift.blocks.map((block) => block.hours).join(' / ');
  return '${employeeShiftKindLabel(shift)} · $hours';
}

String? currentEmployeeShiftId(
  List<EmployeeShiftAssignment> assignments,
  DateTime day,
) {
  final anchor = DateTime(day.year, day.month, day.day);
  final active = assignments
      .where((assignment) => assignment.activeOn(anchor))
      .toList();
  if (active.isEmpty) return null;
  if (active.length == 1) return active.single.shiftId;
  active.sort((a, b) => b.from.compareTo(a.from));
  return active.first.shiftId;
}

List<WorkShift> employeeShiftDropdownOptions({
  required List<WorkShift> catalog,
  String? currentShiftId,
}) =>
    catalog
        .where((shift) => shift.active || shift.id == currentShiftId)
        .toList();

String employeeContractTypeLabel(String code) {
  switch (code) {
    case 'PLANTA':
      return 'Planta';
    case 'CONSULTOR':
      return 'Consultor';
    case 'EVENTUAL':
      return 'Eventual';
    default:
      return code;
  }
}

/// Días del rango [from, to] inclusivos sin asignación de turno vigente.
int daysWithoutShiftAssignment({
  required List<EmployeeShiftAssignment> assignments,
  required DateTime from,
  required DateTime to,
}) {
  final start = DateTime(from.year, from.month, from.day);
  final end = DateTime(to.year, to.month, to.day);
  if (end.isBefore(start)) return 0;
  var count = 0;
  for (var day = start;
      !day.isAfter(end);
      day = day.add(const Duration(days: 1))) {
    if (currentEmployeeShiftId(assignments, day) == null) count++;
  }
  return count;
}

String? employeeShiftEffectiveFromHint({
  required String shiftSelection,
  required String initialShiftSelection,
}) {
  if (shiftSelection == initialShiftSelection) return null;
  if (shiftSelection == employeeShiftNoneValue &&
      initialShiftSelection == employeeShiftNoneValue) {
    return null;
  }
  final assigningFirst =
      initialShiftSelection == employeeShiftNoneValue &&
          shiftSelection != employeeShiftNoneValue;
  if (assigningFirst) {
    return 'La asignación del turno entra en vigencia de inmediato.';
  }
  final tomorrow = DateTime.now().add(const Duration(days: 1));
  final label =
      '${tomorrow.day.toString().padLeft(2, '0')}/${tomorrow.month.toString().padLeft(2, '0')}/${tomorrow.year}';
  if (shiftSelection == employeeShiftNoneValue) {
    return 'El retiro del turno entra en vigencia a partir del $label.';
  }
  return 'El cambio de turno entra en vigencia a partir del $label.';
}