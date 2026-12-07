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