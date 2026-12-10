import 'package:flutter_test/flutter_test.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/features/administration/basic_data/employees/upsert_employees/helpers/employee_shift_labels.dart';

void main() {
  test('resume turnos continuos, divididos y nocturnos', () {
    final continuous = WorkShift.fromJson({
      'id': 's1',
      'name': 'Administrativo',
      'is_active': true,
      'schedule_effective_from': '2026-01-01',
      'blocks': [
        {'entry_time': '08:00', 'exit_time': '16:00', 'entry_tolerance': 5},
      ],
    });
    final split = WorkShift.fromJson({
      'id': 's2',
      'name': 'Dividido',
      'is_active': true,
      'schedule_effective_from': '2026-01-01',
      'blocks': [
        {'entry_time': '08:00', 'exit_time': '12:00', 'entry_tolerance': 0},
        {'entry_time': '14:00', 'exit_time': '18:00', 'entry_tolerance': 0},
      ],
    });
    final night = WorkShift.fromJson({
      'id': 's3',
      'name': 'Nocturno',
      'is_active': true,
      'schedule_effective_from': '2026-01-01',
      'blocks': [
        {
          'entry_time': '20:00',
          'exit_time': '06:00',
          'entry_tolerance': 0,
          'ends_next_day': true,
        },
      ],
    });
    expect(employeeShiftScheduleSummary(continuous), contains('Continuo'));
    expect(employeeShiftScheduleSummary(split), contains('Dividido'));
    expect(employeeShiftScheduleSummary(night), contains('Nocturno'));
  });

  test('detecta turno vigente hoy', () {
    final rows = [
      EmployeeShiftAssignment.fromJson({
        'funcionario_id_external': 'e-1',
        'shift_id': 'old',
        'valid_from': '2026-01-01',
        'valid_to': '2026-06-30',
      }),
      EmployeeShiftAssignment.fromJson({
        'funcionario_id_external': 'e-1',
        'shift_id': 'current',
        'valid_from': '2026-07-01',
        'valid_to': null,
      }),
    ];
    final id = currentEmployeeShiftId(rows, DateTime(2026, 7, 6));
    expect(id, 'current');
  });

  test('cuenta días del periodo sin asignación vigente', () {
    final rows = [
      EmployeeShiftAssignment.fromJson({
        'funcionario_id_external': 'e-1',
        'shift_id': 's1',
        'valid_from': '2026-10-01',
        'valid_to': '2026-10-02',
      }),
    ];
    final missing = daysWithoutShiftAssignment(
      assignments: rows,
      from: DateTime(2026, 10, 1),
      to: DateTime(2026, 10, 4),
    );
    expect(missing, 2);
  });

  test('indica vigencia inmediata o desde mañana al cambiar turno', () {
    expect(
      employeeShiftEffectiveFromHint(
        shiftSelection: 'nuevo',
        initialShiftSelection: employeeShiftNoneValue,
      ),
      contains('inmediato'),
    );
    expect(
      employeeShiftEffectiveFromHint(
        shiftSelection: 'otro',
        initialShiftSelection: 'viejo',
      ),
      contains('inmediato'),
    );
  });
}