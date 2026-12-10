import 'package:flutter_test/flutter_test.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_api/rrhh_api.dart';

class _CapturingApi extends Fake implements AttendanceApi {
  Map<String, Object?>? lastBody;

  @override
  Future<Map<String, dynamic>> createMarkJustification(
      Map<String, Object?> values) async {
    lastBody = values;
    return {
      'id': 'j1',
      'starts_at': values['starts_at'],
      'ends_at': values['ends_at'],
      'reason': values['reason'],
      'scope_type': values['scope_type'],
      'shift_ids': values['shift_ids'],
      'employee_ids': values['employee_ids'],
      'is_active': true,
    };
  }
}

void main() {
  test('saveMarkJustification envía 07:00 y 09:00 sin desplazamiento', () async {
    final api = _CapturingApi();
    final repository = AttendanceRepository(api: api);
    final start = DateTime(2026, 3, 10, 7, 0);
    final end = DateTime(2026, 3, 10, 9, 0);
    final result = await repository.saveMarkJustification(
      startsAt: start,
      endsAt: end,
      reason: 'Omisión matutina',
      scopeType: 'all_active',
    );
    expect(result.isOk, isTrue);
    expect(api.lastBody?['starts_at'], '2026-03-10T07:00');
    expect(api.lastBody?['ends_at'], '2026-03-10T09:00');
  });
}