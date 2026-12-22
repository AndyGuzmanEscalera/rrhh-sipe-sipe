import 'package:intl/intl.dart';

/// Formatos y textos de presentación en español (valores de API sin cambiar).
class RrhhFormat {
  RrhhFormat._();

  static final DateFormat _fecha = DateFormat('dd/MM/yyyy', 'es');

  static String fecha(DateTime value) =>
      _fecha.format(DateTime(value.year, value.month, value.day));

  static String fechaDesdeIso(String? iso) {
    if (iso == null || iso.isEmpty) return '—';
    return fecha(DateTime.parse(iso));
  }

  static String periodo(DateTime desde, DateTime hasta) =>
      '${fecha(desde)} al ${fecha(hasta)}';

  static String periodoDesdeIso(String? desde, String? hasta) {
    if (desde == null || hasta == null) return '—';
    return periodo(DateTime.parse(desde), DateTime.parse(hasta));
  }

  static String hora(String isoClock) {
    final parts = isoClock.split(':');
    if (parts.length >= 2) {
      return '${parts[0].padLeft(2, '0')}:${parts[1].padLeft(2, '0')}';
    }
    return isoClock;
  }

  static String encabezadoDia(DateTime day) {
    const cortos = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
    return '${cortos[day.weekday - 1]} ${day.day}';
  }

  static bool esFinDeSemana(DateTime day) => day.weekday >= 6;

  static String plural(int count, String singular, String pluralForm) {
    if (count == 1) return '1 $singular';
    return '$count $pluralForm';
  }

  static String estadoRolTurno(String? codigo) => switch (codigo) {
        'draft' => 'Borrador',
        'published' => 'Publicado',
        'cancelled' => 'Anulado',
        _ => codigo ?? '—',
      };
}