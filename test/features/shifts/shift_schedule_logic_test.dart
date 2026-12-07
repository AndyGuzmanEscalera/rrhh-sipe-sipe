import 'package:flutter_test/flutter_test.dart';
import 'package:rrhh_sipe_sipe/features/shifts/shift_schedule_logic.dart';

void main() {
  test('Horario continuo nocturno infiere salida al día siguiente', () {
    final blocks = resolveShiftBlocks(
      kind: ShiftScheduleKind.continuous,
      entries: ['22:00', '08:00'],
      exits: ['06:00', '18:00'],
      tolerances: [5, 0],
    )!;
    expect(blocks.length, 1);
    expect(blocks.first.endsNextDay, isTrue);
    expect(validateResolvedBlocks(blocks), isNull);
  });

  test('Horario dividido mantiene orden entre jornadas', () {
    final blocks = resolveShiftBlocks(
      kind: ShiftScheduleKind.split,
      entries: ['08:00', '14:00'],
      exits: ['12:00', '18:00'],
      tolerances: [5, 5],
    )!;
    expect(blocks.every((b) => !b.startsNextDay && !b.endsNextDay), isTrue);
    expect(validateResolvedBlocks(blocks), isNull);
  });
}