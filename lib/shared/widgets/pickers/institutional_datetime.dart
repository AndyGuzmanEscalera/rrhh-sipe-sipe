import 'package:rrhh_sipe_sipe/core/datetime/institutional_clock.dart';

import 'institutional_date_format.dart';

/// Combina fecha (día civil) y hora en horario institucional La Paz (naive local).
DateTime institutionalDateTime(DateTime date, int hour, int minute) {
  final d = InstitutionalClock.dateOnly(date);
  return DateTime(d.year, d.month, d.day, hour, minute);
}

String formatInstitutionalInterval(DateTime start, DateTime end) {
  final dateStart = formatInstitutionalDate(start);
  final dateEnd = formatInstitutionalDate(end);
  final timeStart = formatInstitutionalTime(start.hour, start.minute);
  final timeEnd = formatInstitutionalTime(end.hour, end.minute);
  if (dateStart == dateEnd) {
    return '$dateStart $timeStart – $timeEnd (America/La_Paz)';
  }
  return '$dateStart $timeStart → $dateEnd $timeEnd (America/La_Paz)';
}

bool isInstitutionalFullDay(DateTime start, DateTime end) {
  final day = InstitutionalClock.dateOnly(start);
  final endDay = InstitutionalClock.dateOnly(end);
  return day == endDay &&
      start.hour == 0 &&
      start.minute == 0 &&
      end.hour == 23 &&
      end.minute == 59;
}

({DateTime start, DateTime end}) institutionalFullDayRange(DateTime day) {
  final d = InstitutionalClock.dateOnly(day);
  return (
    start: DateTime(d.year, d.month, d.day),
    end: DateTime(d.year, d.month, d.day, 23, 59),
  );
}