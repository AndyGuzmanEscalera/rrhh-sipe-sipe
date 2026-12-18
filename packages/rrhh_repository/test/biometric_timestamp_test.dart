import 'package:flutter_test/flutter_test.dart';
import 'package:rrhh_repository/rrhh_repository.dart';

void main() {
  test('acepta formatos alineados con el backend', () {
    expect(
      BiometricTimestamp.parse('2026-07-15 08:10:00')?.second,
      0,
    );
    expect(
      BiometricTimestamp.parse('2026-07-15T08:10:00')?.hour,
      8,
    );
    expect(
      BiometricTimestamp.parse('2026/07/15 08:10')?.minute,
      10,
    );
  });

  test('rechaza fechas imposibles y formatos ambiguos', () {
    expect(BiometricTimestamp.parse('2026-02-29 12:00'), isNull);
    expect(BiometricTimestamp.parse('01/09/2026 12:00'), isNull);
    expect(BiometricTimestamp.parse('2026-09-01 12:00:00Z'), isNull);
  });
}