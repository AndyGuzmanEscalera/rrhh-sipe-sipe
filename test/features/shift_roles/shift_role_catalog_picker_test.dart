import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/features/shift_roles/shift_role_catalog_picker.dart';
import 'package:rrhh_sipe_sipe/features/shift_roles/shift_role_editor_state.dart';

WorkShift _shift(String id, String name) => WorkShift.fromJson({
      'id': id,
      'name': name,
      'is_active': true,
      'schedule_effective_from': '2026-01-01',
      'blocks': [
        {'entry_time': '06:00', 'exit_time': '14:00', 'entry_tolerance': 0},
      ],
    });

void main() {
  test('addCatalogShiftToDraft incorpora horario al rol', () {
    final draft = ShiftRoleEditorDraft.empty();
    final shift = _shift('m1', 'Madrugada');
    addCatalogShiftToDraft(draft, shift);
    expect(draft.slots.length, 1);
    expect(draft.slots.first.workShiftId, 'm1');
    expect(draft.slots.first.label, 'Madrugada');
    addCatalogShiftToDraft(draft, shift);
    expect(draft.slots.length, 1);
  });

  testWidgets('tap Agregar en lista actualiza horarios del rol', (tester) async {
    final draft = ShiftRoleEditorDraft.empty();
    var changed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ShiftRoleCatalogPicker(
            catalog: [_shift('m1', 'Madrugada'), _shift('t1', 'Tarde')],
            draft: draft,
            readOnly: false,
            onChanged: () => changed++,
          ),
        ),
      ),
    );

    expect(find.text('Madrugada'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Agregar').first);
    await tester.pump();

    expect(draft.slots.length, 1);
    expect(draft.slots.first.label, 'Madrugada');
    expect(changed, 1);
    expect(find.text('1 horario en el rol'), findsOneWidget);
  });
}