import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/features/shift_roles/shift_role_editor_logic.dart';
import 'package:rrhh_sipe_sipe/features/shift_roles/shift_role_editor_state.dart';
import 'package:rrhh_sipe_sipe/features/shift_roles/shift_role_employee_multi_field.dart';
import 'package:rrhh_sipe_sipe/core/util/form/controllers/controllers.dart';
import 'package:rrhh_sipe_sipe/features/shift_roles/shift_role_shift_dropdown.dart';

WorkShift _shift(String id, String name, {String entry = '06:00', String exit = '14:00'}) =>
    WorkShift.fromJson({
      'id': id,
      'name': name,
      'is_active': true,
      'schedule_effective_from': '2026-01-01',
      'blocks': [
        {'entry_time': entry, 'exit_time': exit, 'entry_tolerance': 0},
      ],
    });

EmployeeAdmin _employee(String id, String first, String last, {String? unit}) =>
    EmployeeAdmin(
      id: id,
      firstName: first,
      lastName: last,
      documentNumber: 'CI$id',
      unitName: unit,
      isActive: true,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

void main() {
  group('shift role single shift logic', () {
    test('setSingleWorkShift deja un único slot', () {
      final draft = ShiftRoleEditorDraft.empty();
      final a = _shift('a', 'Madrugada');
      final b = _shift('b', 'Tarde');
      setSingleWorkShift(draft, a);
      setSingleWorkShift(draft, b);
      expect(draft.slots.length, 1);
      expect(draft.slots.first.workShiftId, 'b');
    });

    test('addMemberToDraft no duplica funcionarios', () {
      final draft = ShiftRoleEditorDraft.empty();
      setSingleWorkShift(draft, _shift('a', 'Madrugada'));
      final key = draft.slots.first.clientKey;
      addMemberToDraft(draft, 'e1', key);
      addMemberToDraft(draft, 'e1', key);
      expect(draft.members.length, 1);
    });

    test('countExplicitAssignments detecta celdas especiales', () {
      final draft = ShiftRoleEditorDraft.empty();
      setSingleWorkShift(draft, _shift('a', 'Madrugada'));
      addMemberToDraft(draft, 'e1', draft.slots.first.clientKey);
      expect(countExplicitAssignments(draft), 0);
      draft.setCell(
        employeeId: 'e1',
        day: draft.validFrom,
        targetSlotKey: draft.slots.first.clientKey,
      );
      expect(countExplicitAssignments(draft), 1);
    });
  });

  group('shift role form widgets', () {
    testWidgets('ComboBox horario: una sola selección', (tester) async {
      final controller = ControllerFieldDropdown<WorkShift>();
      WorkShift? picked;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ShiftRoleShiftDropdown(
              controller: controller,
              catalog: [_shift('a', 'Madrugada'), _shift('b', 'Tarde')],
              enabled: true,
              onSelected: (s) => picked = s,
            ),
          ),
        ),
      );
      final options = shiftRoleWorkShiftOptions([_shift('a', 'Madrugada')]);
      expect(options.length, 1);
      controller.setValue(options.first);
      await tester.pump();
      picked = options.first.value;
      expect(picked?.id, 'a');
      setSingleWorkShift(ShiftRoleEditorDraft.empty(), picked!);
      expect(ShiftRoleEditorDraft.empty().slots, isEmpty);
    });

    testWidgets('funcionarios: multi selección y chips', (tester) async {
      final employees = [
        _employee('1', 'Sara', 'Lopez', unit: 'Intendencia'),
        _employee('2', 'Alberto', 'Paz', unit: 'Obras'),
      ];
      var selected = <String>{};
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return ShiftRoleEmployeeMultiField(
                  employees: employees,
                  selectedIds: selected,
                  enabled: true,
                  onSelectionChanged: (next) => setState(() => selected = next),
                );
              },
            ),
          ),
        ),
      );
      await tester.tap(find.textContaining('Buscar y seleccionar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Sara Lopez'));
      await tester.pump();
      await tester.tap(find.text('Alberto Paz'));
      await tester.pump();
      expect(selected.length, 2);
      final draft = ShiftRoleEditorDraft.empty();
      setSingleWorkShift(draft, _shift('a', 'Madrugada'));
      final slotKey = draft.slots.first.clientKey;
      for (final id in selected) {
        addMemberToDraft(draft, id, slotKey);
      }
      expect(draft.members.length, 2);
    });
  });
}