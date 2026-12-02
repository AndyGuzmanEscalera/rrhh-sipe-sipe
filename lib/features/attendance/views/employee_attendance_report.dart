import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/app/app_identity.dart';
import 'package:rrhh_sipe_sipe/core/routes.dart';
import 'package:rrhh_sipe_sipe/injection/get_it.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/official_logo.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/employee_photo_avatar.dart';

import '../models/attendance_presentation.dart';
import '../widgets/attendance_common.dart';
import '../widgets/marks_activation_dialog.dart';

class EmployeeAttendanceReport extends StatefulWidget {
  const EmployeeAttendanceReport({required this.employeeId, super.key});
  final String employeeId;

  @override
  State<EmployeeAttendanceReport> createState() =>
      _EmployeeAttendanceReportState();
}

class _EmployeeAttendanceReportState extends State<EmployeeAttendanceReport> {
  late DateTime _from;
  late DateTime _to;
  AttendanceReport? _report;
  String? _error;
  bool _loading = false;
  // Solo visual: los días sin marcación se ocultan, los datos no cambian.
  bool _showEmptyDays = false;
  bool _multiDay = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _from = DateTime(now.year, now.month);
    _to = DateTime(now.year, now.month + 1, 0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final query = GoRouter.maybeOf(context) == null
          ? const <String, String>{}
          : GoRouterState.of(context).uri.queryParameters;
      final from = DateTime.tryParse(query['desde'] ?? '');
      final to = DateTime.tryParse(query['hasta'] ?? '');
      if (from != null &&
          to != null &&
          !from.isAfter(to) &&
          from.year >= 1901 &&
          to.year <= 9998) {
        _from = from;
        _to = to;
      }
      _load();
    });
  }

  Future<void> _load() async {
    if (_loading) return;
    final days = DateTime.utc(_to.year, _to.month, _to.day)
        .difference(DateTime.utc(_from.year, _from.month, _from.day))
        .inDays;
    if (days < (_multiDay ? 1 : 0) || days > (_multiDay ? 31 : 366)) {
      setState(() => _error = _multiDay
          ? 'Seleccione fechas distintas para un intervalo de hasta 31 días.'
          : 'Seleccione un rango válido de hasta 367 días.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final repository = sl<AttendanceRepository>();
    final format = DateFormat('yyyy-MM-dd');
    final response = _multiDay
        ? await repository.reportInterval(widget.employeeId, _from, _to)
        : await repository.reportRange(
            widget.employeeId, format.format(_from), format.format(_to));
    if (!mounted) return;
    setState(() {
      _loading = false;
      response.when(
          ok: (value) => _report = value,
          err: (failure) => _error = failure.message);
    });
  }

  Future<void> _pickRange() async {
    final value = await showDateRangePicker(
        context: context,
        initialDateRange: DateTimeRange(start: _from, end: _to),
        firstDate: DateTime(1901),
        lastDate: DateTime(9998, 12, 31),
        locale: const Locale('es', 'BO'),
        helpText: 'Periodo de consulta',
        cancelText: 'Cancelar',
        confirmText: 'Aplicar',
        saveText: 'Aplicar');
    if (!mounted || value == null) return;
    setState(() {
      _from = value.start;
      _to = value.end;
      _report = null;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final report = _report;
    final employee = report?.employee;
    final shifts = report?.configuredShifts ?? const <String>[];
    // Días sin marcación RAW: se ocultan por defecto y solo cambian la vista.
    final allDays = report?.days ?? const <ServerAttendanceDay>[];
    final visibleDays = _showEmptyDays
        ? allDays
        : allDays
            .where((day) => day.records.isNotEmpty)
            .toList(growable: false);
    return LayoutBuilder(builder: (context, pageConstraints) {
      final pageWidth = pageConstraints.maxWidth;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
                style: TextButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4)),
                onPressed: () =>
                    context.go(Uri(path: Routes.attendance, queryParameters: {
                      'desde': DateFormat('yyyy-MM-dd').format(_from),
                      'hasta': DateFormat('yyyy-MM-dd').format(_to),
                    }).toString()),
                icon: const Icon(Icons.arrow_back, size: 18),
                label: const Text('Volver a funcionarios'))),
        const SizedBox(height: 4),
        DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border.all(color: theme.dividerColor),
          ),
          child: Padding(
            padding: EdgeInsets.all(pageWidth < 600 ? 10 : 12),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ReportHeading(period: report?.period),
                  const Divider(height: 18),
                  if (employee != null) ...[
                    EmployeePhotoAvatar(
                        employeeId: widget.employeeId,
                        name: employee.name,
                        radius: 30),
                    const SizedBox(height: 8),
                    _ReportFields(fields: [
                      ('Funcionario', employee.name),
                      ('CI', employee.document ?? '—'),
                      ('Cargo', employee.position ?? '—'),
                      ('Unidad / área', employee.unit ?? '—'),
                      (
                        'Turno',
                        shifts.isEmpty
                            ? 'Sin turno asignado'
                            : shifts.join(', ')
                      ),
                    ]),
                    const SizedBox(height: 10),
                  ],
                  Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          key: const ValueKey('attendance-date-range'),
                          onPressed: _loading ? null : _pickRange,
                          icon: const Icon(Icons.date_range, size: 19),
                          label: Text(
                              '${DateFormat('dd/MM/yyyy').format(_from)} – '
                              '${DateFormat('dd/MM/yyyy').format(_to)}'),
                        ),
                        SizedBox(
                            width: 230,
                            child: CheckboxListTile(
                              key: const ValueKey('multi-day-toggle'),
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                              title: const Text('Jornada de varios días'),
                              value: _multiDay,
                              onChanged: _loading
                                  ? null
                                  : (value) => setState(() {
                                        _multiDay = value ?? false;
                                        _report = null;
                                        _error = null;
                                      }),
                            )),
                      ]),
                  Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton.icon(
                        onPressed: _loading ? null : _load,
                        icon: const Icon(Icons.search, size: 18),
                        label: const Text('Consultar'),
                      )),
                  const SizedBox(height: 12),
                  if (_loading)
                    const LinearProgressIndicator()
                  else if (_error != null)
                    AttendanceNotice(_error!, error: true)
                  else if (report != null) ...[
                    if (!report.days.any((day) => day.records.isNotEmpty))
                      const AttendanceNotice(
                          'No existen marcaciones biométricas para este funcionario en el período seleccionado.'),
                    if (report.pending.isNotEmpty)
                      AttendancePending(report.pending),
                    const SizedBox(height: 8),
                    _EmptyDaysToggle(
                      showEmptyDays: _showEmptyDays,
                      visibleDays: visibleDays.length,
                      totalDays: report.days.length,
                      onChanged: (value) =>
                          setState(() => _showEmptyDays = value),
                    ),
                    const SizedBox(height: 8),
                    _ScheduledHours(days: allDays),
                    _DailyReportTable(
                        days: visibleDays,
                        singleShift: report.singleShift,
                        multiDay: report.days.any((day) => day.crossDay),
                        onMarksChanged: _load),
                    const SizedBox(height: 16),
                    Text('INDICADORES DEL PERÍODO',
                        style: theme.textTheme.labelLarge
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    _ReportSummary(summary: report.summary),
                  ],
                ]),
          ),
        ),
      ]);
    });
  }
}

class _ReportHeading extends StatelessWidget {
  const _ReportHeading({required this.period});
  final AttendancePeriod? period;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(builder: (context, constraints) {
      final compact = constraints.maxWidth < 500;
      return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        const OfficialLogo(compact: true, width: 40),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment:
                compact ? CrossAxisAlignment.start : CrossAxisAlignment.center,
            children: [
              Text(AppIdentity.institution.toUpperCase(),
                  textAlign: compact ? TextAlign.start : TextAlign.center,
                  style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700, letterSpacing: .4)),
              Text('REPORTE DE ASISTENCIA',
                  textAlign: compact ? TextAlign.start : TextAlign.center,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700)),
            ],
          ),
        ),
        if (!compact && period != null) ...[
          const SizedBox(width: 10),
          Text('Período: ${attendancePeriod(period!, true)}',
              style: theme.textTheme.bodySmall),
        ],
      ]);
    });
  }
}

class _ReportFields extends StatelessWidget {
  const _ReportFields({required this.fields});
  final List<(String, String)> fields;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(builder: (context, constraints) {
      final columns = switch (constraints.maxWidth) {
        >= 1200 => 5,
        >= 900 => 4,
        >= 600 => 3,
        >= 400 => 2,
        _ => 1,
      };
      const spacing = 6.0;
      final cellWidth =
          (constraints.maxWidth - spacing * (columns - 1)) / columns;
      return Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: [
          for (final (label, value) in fields)
            SizedBox(
              width: cellWidth,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: theme.dividerColor),
                  color: theme.colorScheme.surfaceContainerHighest
                      .withOpacity(.35),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label.toUpperCase(),
                          style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(value,
                          softWrap: true,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: label == 'Funcionario'
                                ? FontWeight.w700
                                : FontWeight.normal,
                          )),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    });
  }
}

class _ReportSummary extends StatelessWidget {
  const _ReportSummary({required this.summary});
  final AttendanceSummary? summary;

  @override
  Widget build(BuildContext context) {
    final values = <(String, String)>[
      ('Marcaciones', summary?.records.toString() ?? '—'),
      (
        'Días con observación',
        (summary?.evaluated ?? 0) > 0 ? summary!.observations.toString() : '—'
      ),
      ('Atrasos (min)', attendanceMinutes(summary?.lateMinutes)),
      ('Salidas anticipadas (min)', attendanceMinutes(summary?.earlyMinutes)),
      ('Ausencia (min)', attendanceMinutes(summary?.absenceMinutes)),
      ('Horas extra (min)', attendanceMinutes(summary?.overtimeMinutes)),
    ];
    return LayoutBuilder(builder: (context, constraints) {
      final columns = ((constraints.maxWidth + 8) / 158).floor().clamp(1, 4);
      const spacing = 8.0;
      final width = (constraints.maxWidth - spacing * (columns - 1)) / columns;
      final theme = Theme.of(context);
      return Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: [
          for (final (label, value) in values)
            SizedBox(
              width: width,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: theme.dividerColor),
                  color: theme.colorScheme.surfaceContainerHighest
                      .withOpacity(.35),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant)),
                      const SizedBox(height: 2),
                      Text(value,
                          style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ])),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    });
  }
}

/// Control para mostrar u ocultar los días sin marcación RAW.
///
/// Es únicamente visual: no altera los datos, la evaluación ni los totales.
class _EmptyDaysToggle extends StatelessWidget {
  const _EmptyDaysToggle({
    required this.showEmptyDays,
    required this.visibleDays,
    required this.totalDays,
    required this.onChanged,
  });

  final bool showEmptyDays;
  final int visibleDays;
  final int totalDays;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 24,
          height: 24,
          child: Checkbox(
            value: showEmptyDays,
            onChanged: (value) => onChanged(value ?? false),
          ),
        ),
        const SizedBox(width: 8),
        // Flexible: el rótulo se ajusta al ancho disponible en pantallas compactas.
        Flexible(
          child: Text('Mostrar días sin marcación',
              style: theme.textTheme.bodyMedium),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            '$visibleDays de $totalDays días',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}

class _DailyReportTable extends StatelessWidget {
  const _DailyReportTable({
    required this.days,
    required this.singleShift,
    this.multiDay = false,
    this.onMarksChanged,
  });
  final List<ServerAttendanceDay> days;
  final bool singleShift;
  final bool multiDay;

  /// Recalcula el informe tras activar o desactivar una marcación.
  final Future<void> Function()? onMarksChanged;

  void _showMarks(BuildContext context, ServerAttendanceDay day) {
    // Solo la hora de cada marcación RAW, en orden cronológico y numerada.
    // No se interpretan como entrada ni salida.
    showDialog<void>(
        context: context,
        builder: (context) => MarksActivationDialog(
              day: day,
              onChanged: onMarksChanged ?? () async {},
            ));
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final theme = Theme.of(context);
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: box.maxWidth),
            child: DataTable(
              border: TableBorder.all(color: theme.dividerColor),
              dataTextStyle: theme.textTheme.bodySmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()]),
              headingTextStyle: theme.textTheme.labelMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
              headingRowColor: WidgetStatePropertyAll(
                  theme.colorScheme.surfaceContainerHighest),
              headingRowHeight: 40,
              dataRowMinHeight: 32,
              dataRowMaxHeight: double.infinity,
              columnSpacing: 8,
              horizontalMargin: 6,
              columns: [
                for (final title in [
                  'Fecha',
                  if (singleShift) ...[
                    'Entrada',
                    'Salida'
                  ] else ...[
                    'Entrada 1ra jornada',
                    'Salida 1ra jornada',
                    'Entrada 2da jornada',
                    'Salida 2da jornada',
                  ],
                  'Atraso (min)',
                  'Salida anticipada (min)',
                  'Ausencia (min)',
                  'Horas extra (min)',
                  'Marcaciones',
                  'Estado',
                  'Observaciones',
                  'Evidencia',
                ])
                  DataColumn(
                    numeric: title.endsWith('(min)'),
                    label: SizedBox(
                      width: switch (title) {
                        'Fecha' => multiDay ? 210 : 82,
                        'Entrada' || 'Salida' => 100,
                        'Entrada 1ra jornada' ||
                        'Salida 1ra jornada' ||
                        'Entrada 2da jornada' ||
                        'Salida 2da jornada' =>
                          122,
                        'Marcaciones' => 82,
                        'Estado' => 92,
                        'Observaciones' => 240,
                        'Evidencia' => 142,
                        _ => 86,
                      },
                      child: Text(title, softWrap: true),
                    ),
                  ),
              ],
              rows: [
                for (final day in days)
                  DataRow(cells: [
                    DataCell(Text(multiDay && day.expectedTimes.length >= 2
                        ? '${DateFormat('dd/MM/yyyy HH:mm').format(day.expectedTimes.first)}'
                            ' — ${DateFormat('dd/MM/yyyy HH:mm').format(day.expectedTimes.last)}'
                        : attendanceDate(day.date))),
                    for (final stamp in singleShift
                        ? [
                            day.morningEntry ?? day.afternoonEntry,
                            day.finalExit ?? day.morningExit
                          ]
                        : [
                            day.morningEntry,
                            day.morningExit,
                            day.afternoonEntry,
                            day.finalExit
                          ])
                      DataCell(Text(attendanceTime(stamp))),
                    for (final minutes in [
                      day.lateMinutes,
                      day.earlyMinutes,
                      day.absenceMinutes,
                      day.overtimeMinutes
                    ])
                      DataCell(Text(attendanceMinutes(minutes))),
                    DataCell(Text('${day.records.length}')),
                    DataCell(AttendanceStatusBadge(day.status)),
                    DataCell(day.incidents.isEmpty
                        ? const Text('—')
                        : SizedBox(
                            width: 240,
                            child: Text(
                              day.incidents
                                  .map((incident) => incident.description)
                                  .join('; '),
                              softWrap: true,
                            ),
                          )),
                    DataCell(day.records.isEmpty
                        ? const Text('—')
                        : TextButton(
                            onPressed: () => _showMarks(context, day),
                            child: Text(
                                'Ver marcaciones (${day.records.length})'))),
                  ]),
              ],
            ),
          ),
        );
      });
}

class _ScheduledHours extends StatelessWidget {
  const _ScheduledHours({required this.days});
  final List<ServerAttendanceDay> days;

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<DateTime>>{};
    for (final day in days) {
      if (day.expectedTimes.isEmpty) continue;
      final hours = day.expectedTimes
          .map((value) =>
              DateFormat(day.crossDay ? 'dd/MM/yyyy HH:mm' : 'HH:mm')
                  .format(value))
          .toList();
      final blocks = [
        for (var i = 0; i + 1 < hours.length; i += 2)
          '${hours[i]}–${hours[i + 1]}'
              '${i ~/ 2 < day.entryTolerances.length ? ' (entrada +${day.entryTolerances[i ~/ 2]} min)' : ''}',
      ];
      final description =
          '${day.shift} · ${blocks.length == 1 ? 'Una jornada' : 'Dos jornadas'} · ${blocks.join(' / ')}';
      groups.putIfAbsent(description, () => []).add(day.date);
    }
    if (groups.isEmpty) return const SizedBox.shrink();
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      initiallyExpanded: groups.length == 1,
      title: const Text('Horarios programados'),
      children: [
        for (final group in groups.entries)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(group.key),
            subtitle: groups.length == 1
                ? null
                : Text(group.value
                    .map((day) => DateFormat('dd/MM').format(day))
                    .join(', ')),
          ),
      ],
    );
  }
}
