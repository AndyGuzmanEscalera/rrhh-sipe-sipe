/// Máscaras de días (bit 0 = lunes … bit 6 = domingo), alineado con el backend.
int shiftRoleWeekdayBit(DateTime day) => 1 << (day.weekday - 1);

/// `work` | `rest` | `unplanned`
String shiftRolePlanKind(DateTime day, int workingMask, int restMask) {
  final bit = shiftRoleWeekdayBit(day);
  if ((restMask & bit) != 0) return 'rest';
  if ((workingMask & bit) != 0) return 'work';
  return 'unplanned';
}

const shiftRoleWeekdayShort = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

int toggleWeekdayMask(int mask, int weekdayIndex, bool on) {
  final bit = 1 << weekdayIndex;
  return on ? (mask | bit) : (mask & ~bit);
}

/// Sin patrón semanal hasta que RRHH lo configure (cuadrícula vacía por defecto).
const defaultWorkingWeekdays = 0;
const defaultRestWeekdays = 0;