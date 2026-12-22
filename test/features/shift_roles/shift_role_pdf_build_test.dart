import 'package:flutter_test/flutter_test.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/features/shift_roles/shift_role_editor_logic.dart';
import 'package:rrhh_sipe_sipe/features/shift_roles/shift_role_editor_state.dart';
import 'package:rrhh_sipe_sipe/features/shift_roles/shift_role_pdf.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('buildShiftRolePdf genera bytes PDF válidos (diciembre 2026)', () async {
    final shift = WorkShift.fromJson({
      'id': '11111111-1111-4111-8111-111111111111',
      'name': 'Intendencia – Madrugada',
      'is_active': true,
      'schedule_effective_from': '2026-01-01',
      'blocks': [
        {'entry_time': '06:00', 'exit_time': '14:00', 'entry_tolerance': 0},
      ],
    });
    final draft = ShiftRoleEditorDraft(
      name: 'Intendencia – Diciembre 2026',
      validFrom: DateTime(2026, 12, 1),
      validTo: DateTime(2026, 12, 31),
      description: 'Plan mensual intendencia',
    );
    setSingleWorkShift(draft, shift);
    final bytes = await buildShiftRolePdf(
      draft: draft,
      employeesById: const {},
      shiftsById: {shift.id: shift},
    );
    expect(bytes.length, greaterThan(1000));
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });
}