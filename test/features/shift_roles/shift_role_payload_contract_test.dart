import 'package:flutter_test/flutter_test.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/features/shift_roles/shift_role_editor_logic.dart';
import 'package:rrhh_sipe_sipe/features/shift_roles/shift_role_editor_state.dart';

/// UUIDs fijos (mismo formato que la API RRHH / Pydantic).
const _workShiftId = '11111111-1111-4111-8111-111111111111';
const _employees = [
  '22222222-2222-4222-8222-222222222221',
  '22222222-2222-4222-8222-222222222222',
  '22222222-2222-4222-8222-222222222223',
  '22222222-2222-4222-8222-222222222224',
  '22222222-2222-4222-8222-222222222225',
  '22222222-2222-4222-8222-222222222226',
];

WorkShift _madrugadaShift() => WorkShift.fromJson({
      'id': _workShiftId,
      'name': 'Intendencia – Madrugada',
      'is_active': true,
      'schedule_effective_from': '2026-01-01',
      'blocks': [
        {'entry_time': '06:00', 'exit_time': '14:00', 'entry_tolerance': 0},
      ],
    });

void main() {
  group('shift role payload vs API contract', () {
    test('client_key y target_slot_id son UUID (caso Intendencia 7–11 dic)', () {
      final draft = ShiftRoleEditorDraft(
        name: 'Intendencia Grupo 1 7 al 11 de diciembre',
        validFrom: DateTime(2026, 12, 7),
        validTo: DateTime(2026, 12, 11),
      );
      setSingleWorkShift(draft, _madrugadaShift());
      final slotKey = draft.slots.single.clientKey;
      expect(isShiftRoleUuid(slotKey), isTrue);

      for (final employeeId in _employees) {
        addMemberToDraft(draft, employeeId, slotKey);
      }
      expect(draft.members.length, 6);

      final exceptionDates = [
        '2026-12-07',
        '2026-12-08',
        '2026-12-09',
        '2026-12-10',
        '2026-12-11',
        '2026-12-08',
        '2026-12-09',
        '2026-12-07',
        '2026-12-10',
        '2026-12-11',
      ];
      for (var i = 0; i < exceptionDates.length; i++) {
        final parts = exceptionDates[i].split('-');
        final day = DateTime(
          int.parse(parts[0]),
          int.parse(parts[1]),
          int.parse(parts[2]),
        );
        draft.setCell(
          employeeId: _employees[i % _employees.length],
          day: day,
          targetSlotKey: slotKey,
        );
      }
      expect(countExplicitAssignments(draft), 10);
      expect(draft.payloadContractErrors(), isEmpty);

      final payload = draft.toPayload();
      expect(payload['name'], draft.name);
      expect(payload['valid_from'], '2026-12-07');
      expect(payload['valid_to'], '2026-12-11');
      expect(payload.containsKey('organizational_unit_id_external'), isFalse);

      final slots = payload['slots'] as List;
      expect(slots.length, 1);
      final slot = slots.single as Map<String, Object?>;
      expect(slot['client_key'], slotKey);
      expect(isShiftRoleUuid(slot['work_shift_id'] as String), isTrue);

      final members = slot['members'] as List;
      expect(members.length, 6);

      var exceptionCount = 0;
      for (final raw in members) {
        final member = raw as Map<String, Object?>;
        expect(isShiftRoleUuid(member['employee_id_external'] as String), isTrue);
        final exceptions = member['exceptions'] as List;
        for (final excRaw in exceptions) {
          final exc = excRaw as Map<String, Object?>;
          exceptionCount++;
          if (exc['target_slot_id'] != null) {
            final target = exc['target_slot_id'] as String;
            expect(
              isShiftRoleUuid(target),
              isTrue,
              reason: 'target_slot_id debe ser UUID, no client_key legado slot-*',
            );
            expect(target, equals(slotKey));
          }
        }
      }
      expect(exceptionCount, greaterThanOrEqualTo(10));
    });

    test('client_key legado slot-* falla contrato antes de enviar', () {
      const legacyKey = 'slot-1234567890';
      final draft = ShiftRoleEditorDraft(
        name: 'Rol prueba',
        validFrom: DateTime(2026, 12, 7),
        validTo: DateTime(2026, 12, 11),
        slots: [
          ShiftRoleEditorSlot(
            clientKey: legacyKey,
            workShiftId: _workShiftId,
            label: 'Madrugada',
            workingWeekdays: 0,
            restWeekdays: 0,
          ),
        ],
        members: [
          ShiftRoleEditorMember(
            employeeId: _employees.first,
            slotKey: legacyKey,
            validFrom: DateTime(2026, 12, 7),
            validTo: DateTime(2026, 12, 11),
            exceptions: {
              '2026-12-08': ShiftRoleCellOverride(targetSlotKey: legacyKey),
            },
          ),
        ],
      );
      expect(draft.payloadContractErrors(), isNotEmpty);
      final payload = draft.toPayload();
      final members =
          ((payload['slots'] as List).single as Map)['members'] as List;
      final exc =
          ((members.single as Map)['exceptions'] as List).single as Map;
      expect(exc.containsKey('target_slot_id'), isFalse);
    });
  });
}