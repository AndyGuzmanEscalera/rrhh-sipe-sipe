/// Hora local del dispositivo (alineada con `app.biometric.timestamp_parse`).
class BiometricTimestamp {
  BiometricTimestamp._();

  static final _isoPattern = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})[ T](\d{2}):(\d{2})(?::(\d{2}))?(?:\.0+)?$',
  );
  static final _slashPattern = RegExp(
    r'^(\d{4})/(\d{2})/(\d{2})[ T](\d{2}):(\d{2})(?::(\d{2}))?(?:\.0+)?$',
  );
  static final _timezonePattern = RegExp(r'[Zz]$|[+-]\d{2}:?\d{2}$');

  /// Devuelve hora UTC sin zona solo para validar calendario; no convierte zona.
  static DateTime? parse(String input) {
    var text = input.trim().replaceAll('\ufeff', '');
    if (text.isEmpty) return null;
    if (_timezonePattern.hasMatch(text)) return null;
    text = text.replaceAll('T', ' ');
    text = text.replaceAll(RegExp(r'\s+'), ' ');
    text = text.replaceAll(RegExp(r'\.0+(?=\s|$)'), '');
    final match = _isoPattern.firstMatch(text) ?? _slashPattern.firstMatch(text);
    if (match == null) {
      if (RegExp(r'^\d{1,2}/\d{1,2}/\d{4}').hasMatch(text)) return null;
      return null;
    }
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    final hour = int.parse(match.group(4)!);
    final minute = int.parse(match.group(5)!);
    final second = int.parse(match.group(6) ?? '0');
    if (hour < 0 || minute < 0 || second < 0) return null;
    if (hour > 23 || minute > 59 || second > 59) return null;
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    final calendar = DateTime.utc(year, month, day, hour, minute, second);
    if (calendar.year != year ||
        calendar.month != month ||
        calendar.day != day) {
      return null;
    }
    return calendar;
  }

  static String formatCanonical(DateTime value) {
    final y = value.year.toString().padLeft(4, '0');
    final m = value.month.toString().padLeft(2, '0');
    final d = value.day.toString().padLeft(2, '0');
    final h = value.hour.toString().padLeft(2, '0');
    final min = value.minute.toString().padLeft(2, '0');
    final s = value.second.toString().padLeft(2, '0');
    return '$y-$m-$d $h:$min:$s';
  }
}