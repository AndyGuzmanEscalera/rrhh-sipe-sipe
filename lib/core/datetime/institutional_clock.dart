import 'package:flutter/material.dart';

/// Fechas institucionales (America/La_Paz, sin DST: UTC−4).
class InstitutionalClock {
  const InstitutionalClock._();

  static const _offset = Duration(hours: 4);

  static DateTime now() => asInstitutionalTime(DateTime.now());

  static DateTime asInstitutionalTime(DateTime instant) =>
      instant.toUtc().subtract(_offset);

  static DateTime dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static DateTime today() => dateOnly(now());

  /// Lunes como inicio de semana.
  static DateTime mondayOfWeek(DateTime day) {
    final d = dateOnly(day);
    return d.subtract(Duration(days: d.weekday - DateTime.monday));
  }

  static DateTime sundayOfWeek(DateTime day) =>
      mondayOfWeek(day).add(const Duration(days: 6));

  static DateTimeRange currentMonth() {
    final t = today();
    return DateTimeRange(
      start: DateTime(t.year, t.month),
      end: DateTime(t.year, t.month + 1, 0),
    );
  }

  static DateTimeRange previousMonth() {
    final t = today();
    final start = DateTime(t.year, t.month - 1);
    return DateTimeRange(start: start, end: DateTime(t.year, t.month, 0));
  }

  static DateTimeRange currentWeekToToday() {
    final t = today();
    return DateTimeRange(start: mondayOfWeek(t), end: t);
  }

  static DateTimeRange previousWeek() {
    final monday = mondayOfWeek(today()).subtract(const Duration(days: 7));
    return DateTimeRange(
        start: monday, end: monday.add(const Duration(days: 6)));
  }
}
