import 'package:flutter_test/flutter_test.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/features/shift_roles/shift_role_editor_logic.dart';
import 'package:rrhh_sipe_sipe/features/shift_roles/shift_role_editor_state.dart';
import 'package:rrhh_sipe_sipe/features/shift_roles/shift_role_pdf_codec.dart';

const _workShiftId = '11111111-1111-4111-8111-111111111111';

WorkShift _madrugada() => WorkShift.fromJson({
      'id': _workShiftId,
      'name': 'Intendencia – Madrugada',
      'is_active': true,
      'schedule_effective_from': '2026-01-01',
      'blocks': [
        {'entry_time': '06:00', 'exit_time': '14:00', 'entry_tolerance': 0},
      ],
    });

String _employee(int index) {
  final n = (index + 1).toString().padLeft(2, '0');
  return '22222222-2222-4222-8222-22222222$n';
}

EmployeeAdmin _emp(int index, String last, String first) => EmployeeAdmin(
      id: _employee(index),
      firstName: first,
      lastName: last,
      documentNumber: 'CI$index',
      isActive: true,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

void main() {
  test('PDF codec: diciembre 2026, 12 funcionarios, códigos M/H/D', () {
    final draft = ShiftRoleEditorDraft(
      name: 'Intendencia Grupo 1 - Diciembre 2026',
      validFrom: DateTime(2026, 12, 1),
      validTo: DateTime(2026, 12, 31),
    );
    setSingleWorkShift(draft, _madrugada());
    final slotKey = draft.slots.single.clientKey;
    final employees = <String, EmployeeAdmin>{
      for (var i = 0; i < 12; i++)
        _employee(i): _emp(i, 'Apellido${String.fromCharCode(65 + i)}', 'Nombre$i'),
    };
    for (var i = 0; i < 12; i++) {
      addMemberToDraft(draft, _employee(i), slotKey);
    }
  draft.setCell(
      employeeId: _employee(0),
      day: DateTime(2026, 12, 5),
      targetSlotKey: slotKey,
    );
    draft.setCell(employeeId: _employee(1), day: DateTime(2026, 12, 6), rest: true);

    final codec = ShiftRolePdfCodec.build(
      draft: draft,
      shiftsById: {_workShiftId: _madrugada()},
    );
    expect(codec.legend.any((e) => e.code == 'H' && e.description.contains('habitual')), isTrue);
    expect(codec.legend.any((e) => e.code == 'D'), isTrue);
    expect(codec.legend.any((e) => e.code == 'M'), isTrue);

    expect(codec.cellCode(draft, draft.members.first, DateTime(2026, 12, 1)), 'H');
    expect(codec.cellCode(draft, draft.members.first, DateTime(2026, 12, 5)), isNot('H'));
    expect(codec.cellCode(draft, draft.members[1], DateTime(2026, 12, 6)), 'D');

    final sorted = shiftRoleMembersSortedByName(draft, employees);
    expect(sorted.length, 12);
    expect(
      employees[sorted.first.employeeId]!.lastName.compareTo(
            employees[sorted.last.employeeId]!.lastName,
          ),
      lessThanOrEqualTo(0),
    );

    expect(shiftRolePeriodDays(draft).length, 31);
    expect(countShiftRolePdfSpecialCells(draft), greaterThanOrEqualTo(1));
  });
}