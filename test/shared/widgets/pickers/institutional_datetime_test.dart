import 'package:flutter_test/flutter_test.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/pickers/institutional_datetime.dart';

void main() {
  test('intervalo 07:00–09:00 mismo día se formatea en 24 h', () {
    final start = DateTime(2026, 3, 10, 7, 0);
    final end = DateTime(2026, 3, 10, 9, 0);
    expect(isInstitutionalFullDay(start, end), isFalse);
    expect(
      formatInstitutionalInterval(start, end),
      '10/03/2026 07:00 – 09:00 (America/La_Paz)',
    );
  });

  test('jornada completa detecta 00:00 a 23:59', () {
    final range = institutionalFullDayRange(DateTime(2026, 3, 10));
    expect(isInstitutionalFullDay(range.start, range.end), isTrue);
  });

  test('institutionalDateTime conserva hora', () {
    final value = institutionalDateTime(DateTime(2026, 3, 10), 7, 30);
    expect(value.hour, 7);
    expect(value.minute, 30);
  });
}