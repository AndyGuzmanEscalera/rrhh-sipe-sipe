import 'package:intl/intl.dart';

final institutionalDateFormat = DateFormat('dd/MM/yyyy');

DateTime? parseInstitutionalDate(String? text) {
  if (text == null) return null;
  final trimmed = text.trim();
  if (trimmed.isEmpty) return null;
  try {
    final parsed = institutionalDateFormat.parseStrict(trimmed);
    return DateTime(parsed.year, parsed.month, parsed.day);
  } catch (_) {
    return null;
  }
}

String formatInstitutionalDate(DateTime date) =>
    institutionalDateFormat.format(DateTime(date.year, date.month, date.day));

bool parseInstitutionalTime(String text, {int? hour, int? minute}) {
  final parts = text.trim().split(':');
  if (parts.length != 2) return false;
  final h = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) return false;
  return true;
}

({int hour, int minute})? parseTimeParts(String text) {
  final parts = text.trim().split(':');
  if (parts.length != 2) return null;
  final h = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) return null;
  return (hour: h, minute: m);
}

String formatInstitutionalTime(int hour, int minute) =>
    '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';