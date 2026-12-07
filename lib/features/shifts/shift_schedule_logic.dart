import 'package:rrhh_repository/rrhh_repository.dart';

enum ShiftScheduleKind { continuous, split }

int compareShiftSlots(bool nextA, String timeA, bool nextB, String timeB) {
  if (nextA != nextB) return nextA ? 1 : -1;
  return timeA.compareTo(timeB);
}

int _minutes(String hhmm) {
  final parts = hhmm.split(':');
  return int.parse(parts[0]) * 60 + int.parse(parts[1]);
}

/// Calcula flags de día siguiente a partir de la secuencia cronológica (sin UI).
class ResolvedShiftBlock {
  const ResolvedShiftBlock({
    required this.entry,
    required this.exit,
    required this.startsNextDay,
    required this.endsNextDay,
    required this.tolerance,
  });

  final String entry, exit;
  final bool startsNextDay, endsNextDay;
  final int tolerance;

  int get durationMinutes {
    final start = _minutes(entry) + (startsNextDay ? 1440 : 0);
    final end = _minutes(exit) + (endsNextDay ? 1440 : 0);
    return end - start;
  }

  ShiftBlock toShiftBlock() => ShiftBlock(
        entry,
        exit,
        tolerance,
        startsNextDay: startsNextDay,
        endsNextDay: endsNextDay,
      );
}

bool _endsNextDay(bool startsNext, String entry, String exit) {
  if (compareShiftSlots(startsNext, entry, false, exit) < 0) return false;
  if (compareShiftSlots(startsNext, entry, true, exit) < 0) return true;
  return false;
}

bool _startsNextDay(ResolvedShiftBlock previous, String entry) =>
    compareShiftSlots(false, entry, previous.endsNextDay, previous.exit) <= 0;

List<ResolvedShiftBlock>? resolveShiftBlocks({
  required ShiftScheduleKind kind,
  required List<String> entries,
  required List<String> exits,
  required List<int> tolerances,
  List<bool>? exitEndsNextDay,
}) {
  final count = kind == ShiftScheduleKind.continuous ? 1 : 2;
  final resolved = <ResolvedShiftBlock>[];
  for (var i = 0; i < count; i++) {
    final entry = entries[i].trim();
    final exit = exits[i].trim();
    if (entry.isEmpty || exit.isEmpty) return null;
    final startsNext =
        i == 0 ? false : _startsNextDay(resolved[i - 1], entry);
    final autoEndsNext = _endsNextDay(startsNext, entry, exit);
    final endsNext =
        exitEndsNextDay != null && i < exitEndsNextDay.length ? exitEndsNextDay[i] : autoEndsNext;
    if (compareShiftSlots(startsNext, entry, endsNext, exit) >= 0) {
      return null;
    }
    resolved.add(ResolvedShiftBlock(
      entry: entry,
      exit: exit,
      startsNextDay: startsNext,
      endsNextDay: endsNext,
      tolerance: tolerances[i],
    ));
  }
  return resolved;
}

String? validateResolvedBlocks(List<ResolvedShiftBlock> blocks) {
  if (blocks.isEmpty) return 'Defina al menos un horario.';
  final first = blocks.first;
  final last = blocks.last;
  if (first.startsNextDay) {
    return 'El horario debe comenzar el mismo día calendario.';
  }
  if (last.endsNextDay && last.exit.compareTo(first.entry) >= 0) {
    return 'El horario no puede extenderse 24 horas o más.';
  }
  if (blocks.length == 2) {
    final a = blocks[0];
    final b = blocks[1];
    if (compareShiftSlots(a.endsNextDay, a.exit, b.startsNextDay, b.entry) >=
        0) {
      return 'La segunda jornada debe iniciar después de la primera salida.';
    }
  }
  final spanStart = _minutes(first.entry);
  final spanEnd = _minutes(last.exit) + (last.endsNextDay ? 1440 : 0);
  final span = spanEnd - spanStart;
  if (span <= 0 || span >= 1440) {
    return 'La duración total debe ser mayor a cero y menor a 24 horas.';
  }
  for (final block in blocks) {
    if (block.durationMinutes <= 0 || block.durationMinutes >= 1440) {
      return 'Cada jornada debe durar menos de 24 horas.';
    }
  }
  return null;
}

class ShiftScheduleSummary {
  const ShiftScheduleSummary({
    required this.lines,
    required this.totalMinutes,
    required this.crossesMidnight,
  });

  final List<String> lines;
  final int totalMinutes;
  final bool crossesMidnight;
}

ShiftScheduleSummary? buildShiftSummary(List<ResolvedShiftBlock> blocks) {
  if (blocks.isEmpty) return null;
  final lines = <String>[];
  for (var i = 0; i < blocks.length; i++) {
    final block = blocks[i];
    final label = blocks.length == 1
        ? 'Horario'
        : (i == 0 ? 'Primera jornada' : 'Segunda jornada');
    lines.add(
        '$label: ingreso ${block.entry}${block.startsNextDay ? ' (+1 día)' : ''} · '
        'salida ${block.exit}${block.endsNextDay ? ' (+1 día)' : ''} · '
        '${_formatDuration(block.durationMinutes)}');
  }
  final total = blocks.fold<int>(0, (sum, b) => sum + b.durationMinutes);
  final crosses = blocks.any((b) => b.startsNextDay || b.endsNextDay) ||
      (blocks.length == 1 && blocks.first.endsNextDay);
  return ShiftScheduleSummary(
      lines: lines, totalMinutes: total, crossesMidnight: crosses);
}

String _formatDuration(int minutes) {
  final hours = minutes ~/ 60;
  final mins = minutes % 60;
  if (mins == 0) return '$hours h';
  return '$hours h ${mins.toString().padLeft(2, '0')} min';
}

String formatTotalHours(int minutes) => _formatDuration(minutes);