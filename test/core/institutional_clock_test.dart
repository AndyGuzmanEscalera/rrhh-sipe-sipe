import 'package:flutter_test/flutter_test.dart';
import 'package:rrhh_sipe_sipe/core/datetime/institutional_clock.dart';

void main() {
  test('la semana institucional inicia en lunes', () {
    final wednesday = DateTime(2026, 3, 11);
    expect(InstitutionalClock.mondayOfWeek(wednesday).weekday, DateTime.monday);
    expect(InstitutionalClock.mondayOfWeek(wednesday).day, 9);
  });

  test('mes actual respeta ultimo dia del mes', () {
    final range = InstitutionalClock.currentMonth();
    expect(range.end.day, greaterThanOrEqualTo(28));
    expect(range.start.day, 1);
  });
}