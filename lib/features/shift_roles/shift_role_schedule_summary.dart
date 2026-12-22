import 'package:rrhh_repository/rrhh_repository.dart';

import '../../core/l10n/rrhh_format.dart';

String turnoJornadaEtiqueta(WorkShift shift) {
  if (shift.blocks.isEmpty) return 'Sin horario';
  if (shift.blocks.length >= 2) return 'Jornada dividida';
  final block = shift.blocks.first;
  if (block.startsNextDay || block.endsNextDay) return 'Jornada nocturna';
  return 'Jornada continua';
}

String turnoResumenHorario(WorkShift shift) {
  if (shift.blocks.isEmpty) return '—';
  final inicio = RrhhFormat.hora(shift.blocks.first.entry);
  final fin = RrhhFormat.hora(shift.blocks.last.exit);
  return '$inicio a $fin';
}

String turnoResumenCompleto(WorkShift shift) {
  final bloques = shift.blocks.map((b) => b.hours.replaceAll('–', ' a ')).join(' · ');
  return '${turnoJornadaEtiqueta(shift)} · $bloques';
}