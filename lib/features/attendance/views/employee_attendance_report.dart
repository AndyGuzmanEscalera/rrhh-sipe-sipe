import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';
import 'package:rrhh_sipe_sipe/core/routes.dart';
import 'package:rrhh_sipe_sipe/core/auth/permissions.dart';
import 'package:rrhh_sipe_sipe/features/app/cubit/app_session_cubit.dart';
import 'package:rrhh_sipe_sipe/injection/get_it.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/official_logo.dart';

import '../models/attendance_presentation.dart';
import '../models/attendance_pdf.dart';
import '../models/institutional_period.dart';
import '../widgets/attendance_common.dart';
import '../widgets/compact_date_range_picker.dart';
import '../widgets/exit_slip_sheets.dart';
import '../widgets/marks_activation_dialog.dart';
import '../../administration/basic_data/employees/upsert_employees/helpers/employee_shift_labels.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/employee_photo_avatar.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/status_badge.dart';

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
  WorkShift? _assignedShift;
  List<WorkShift> _shifts = const [];
  bool _loadingShifts = true;
  String? _shiftError;
  List<SpecialSchedule> _institutionalSchedules = const [];
  final _periodAnchorKey = GlobalKey();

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
      _loadShifts();
    });
  }

  Future<void> _loadShifts() async {
    setState(() {
      _loadingShifts = true;
      _shiftError = null;
    });
    final repository = sl<AttendanceRepository>();
    final result = await repository.workShifts();
    final assignments = await repository.shiftAssignments(
        employeeId: widget.employeeId);
    if (!mounted) return;
    setState(() {
      _loadingShifts = false;
      result.when(
        ok: (value) {
          _shifts = value.where((shift) => shift.active).toList();
          assignments.when(
            ok: (rows) {
              final current = currentEmployeeShiftId(rows, DateTime.now());
              _assignedShift =
                  _shifts.where((shift) => shift.id == current).firstOrNull;
            },
            err: (_) {},
          );
        },
        err: (failure) => _shiftError = failure.message,
      );
    });
    if (_shiftError == null) {
      await _load();
    }
  }

  WorkShift? _shiftByName(String? name) {
    if (name == null || name.isEmpty) return null;
    return _shifts.where((shift) => shift.name == name).firstOrNull;
  }

  WorkShift? _pdfShiftFor(AttendanceReport? report) {
    if (report != null) {
      for (final name in report.configuredShifts) {
        final match = _shiftByName(name);
        if (match != null) return match;
      }
    }
    return _assignedShift;
  }

  String get _assignedShiftReadOnlyLabel {
    if (_loadingShifts) return 'Cargando...';
    return _assignedShift?.name ?? 'Sin turno asignado';
  }

  Future<void> _load() async {
    if (_loading) return;
    final days = DateTime.utc(_to.year, _to.month, _to.day)
        .difference(DateTime.utc(_from.year, _from.month, _from.day))
        .inDays;
    if (days < 0 || days > 366) {
      setState(() => _error = 'Seleccione un rango válido de hasta 367 días.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final repository = sl<AttendanceRepository>();
    final format = DateFormat('yyyy-MM-dd');
    final fromKey = format.format(_from);
    final toKey = format.format(_to);
    final response = await repository.reportRange(
        widget.employeeId, fromKey, toKey,
        evaluation: const {});
    final institutional = await repository.specialSchedules(
        from: fromKey, to: toKey, active: true);
    if (!mounted) return;
    setState(() {
      _loading = false;
      response.when(
          ok: (value) => _report = value,
          err: (failure) => _error = failure.message);
      institutional.when(
        ok: (value) => _institutionalSchedules = value,
        err: (_) => _institutionalSchedules = const [],
      );
    });
  }

  Future<void> _pickRange() async {
    final value = await showCompactDateRangePicker(
      context: context,
      anchorKey: _periodAnchorKey,
      initialStart: _from,
      initialEnd: _to,
      firstDate: DateTime(1901),
      lastDate: DateTime(9998, 12, 31),
    );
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
    final session = context.read<AppSessionCubit?>()?.state.userSession;
    final report = _report;
    final employee = report?.employee;
    final pdfShift = _pdfShiftFor(report);
    final shift = pdfShift ?? _assignedShift;
    final canManageEmployees =
        hasPermission(session, Permissions.employeesManage);
    final canAssignShifts =
        hasPermission(session, Permissions.attendanceManage);
    final allDays = report?.days ?? const <ServerAttendanceDay>[];
    final visibleDays = _showEmptyDays
        ? allDays
        : allDays
            .where((day) => day.records.isNotEmpty)
            .toList(growable: false);
    final dateFormat = DateFormat('dd/MM/yyyy');
    const actionSize = Size(122, 36);
    const actionText = TextStyle(fontSize: 13, fontWeight: FontWeight.w600);
    final canManageSlips =
        hasPermission(session, Permissions.attendanceManage) && employee != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 36),
              textStyle: actionText,
            ),
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go(Routes.attendance);
              }
            },
            icon: const Icon(Icons.arrow_back, size: 18),
            label: const Text('Volver a funcionarios'),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const OfficialLogo(compact: true, width: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Reporte de asistencia',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: UiColors.textPrimary,
                  height: 1.2,
                ),
              ),
            ),
          ],
        ),
        if (employee != null) ...[
          const SizedBox(height: 10),
          _EmployeeInfoCard(
              employee: employee, employeeId: widget.employeeId),
        ],
        const SizedBox(height: 12),
        _ReportCard(
          title: 'Parámetros de consulta',
          icon: Icons.tune,
          children: [
            LayoutBuilder(builder: (context, constraints) {
              final stacked = constraints.maxWidth < 500;
              return Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: stacked ? constraints.maxWidth : 300,
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Turno asignado',
                        border: OutlineInputBorder(),
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                            horizontal: 10, vertical: 10),
                      ),
                      child: Text(
                        _assignedShiftReadOnlyLabel,
                        style: theme.textTheme.bodyMedium?.copyWith(fontSize: 13),
                      ),
                    ),
                  ),
                  KeyedSubtree(
                    key: const ValueKey('attendance-date-range'),
                    child: OutlinedButton.icon(
                      key: _periodAnchorKey,
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 36), textStyle: actionText),
                      onPressed: _loading ? null : _pickRange,
                      icon: const Icon(Icons.date_range, size: 18),
                      label: Text(
                          '${dateFormat.format(_from)} – ${dateFormat.format(_to)}'),
                    ),
                  ),
                ],
              );
            }),
            if (_assignedShift == null &&
                !_loadingShifts &&
                _shiftError == null) ...[
              const SizedBox(height: 8),
              AttendanceNotice(
                'Este funcionario no tiene turno asignado. Asigne un turno en funcionarios para evaluar la asistencia.',
              ),
              if (canManageEmployees || canAssignShifts) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: actionSize,
                      textStyle: actionText,
                    ),
                    onPressed: () => context.go(Routes.employees),
                    icon: const Icon(Icons.person_outline, size: 18),
                    label: const Text('Gestionar en funcionarios'),
                  ),
                ),
              ],
            ],
            if (shift != null && shift.blocks.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final (index, block) in shift.blocks.indexed)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    labelStyle: const TextStyle(fontSize: 12),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    avatar: const Icon(Icons.schedule,
                        size: 16, color: UiColors.primary),
                    backgroundColor: UiColors.primarySoft,
                    side: BorderSide.none,
                    label: Text('Jornada ${index + 1}  ·  ${block.hours}  ·  '
                        '${block.tolerance == null ? 'Tolerancia general' : 'Entrada +${block.tolerance} min'}'),
                  ),
              ]),
            ],
            if (report != null) _ScheduledHours(days: allDays),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                      minimumSize: actionSize,
                      textStyle: actionText,
                      backgroundColor: UiColors.primary),
                  onPressed: _loading ? null : _load,
                  icon: const Icon(Icons.search, size: 18),
                  label: const Text('Consultar'),
                ),
                if (canManageSlips)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: actionSize,
                      textStyle: actionText,
                      foregroundColor: UiColors.primary,
                      side: const BorderSide(color: UiColors.primary),
                    ),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Agregar hoja de salida'),
                    onPressed: _loading
                        ? null
                        : () async {
                            final saved = await showAddExitSlipSheetDialog(
                              context,
                              employee: employee,
                            );
                            if (saved == true && mounted) await _load();
                          },
                  ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                      minimumSize: actionSize, textStyle: actionText),
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                  label: const Text('Generar PDF'),
                  onPressed: _loading ||
                          _error != null ||
                          report == null ||
                          pdfShift == null
                      ? null
                      : () async {
                          try {
                            await downloadAttendancePdf(report, pdfShift,
                                institutionalSchedules:
                                    _institutionalSchedules);
                          } catch (_) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context)
                                .showSnackBar(const SnackBar(
                              content: Text('No se pudo generar el PDF.'),
                            ));
                          }
                        },
                ),
                if (canManageSlips)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        minimumSize: actionSize, textStyle: actionText),
                    icon: const Icon(Icons.receipt_long_outlined, size: 18),
                    label: const Text('Ver hojas de salida'),
                    onPressed: () async {
                      final changed = await showExitSlipHistoryDialog(context,
                          employeeId: widget.employeeId, employee: employee);
                      if (changed == true && mounted) await _load();
                    },
                  ),
              ],
            ),
            if (_shiftError != null ||
                _shifts.isEmpty ||
                _loading ||
                _error != null)
              const SizedBox(height: 10),
            if (_shiftError != null)
              AttendanceNotice(_shiftError!, error: true, onRetry: _loadShifts)
            else if (_loading || _loadingShifts)
              const LinearProgressIndicator()
            else if (_shifts.isEmpty && _shiftError == null)
              const AttendanceNotice(
                  'No hay turnos activos configurados en el sistema.')
            else if (_error != null)
              AttendanceNotice(_error!, error: true),
          ],
        ),
        if (report != null && !_loading && _error == null) ...[
          const SizedBox(height: 12),
          _InstitutionalPeriodCard(
            rows: institutionalPeriodRows(
              schedules: _institutionalSchedules,
              days: allDays,
            ),
          ),
          const SizedBox(height: 12),
          _ReportCard(
            title: 'Detalle diario',
            icon: Icons.table_chart_outlined,
            children: [
              if (!allDays.any((day) => day.records.isNotEmpty))
                const AttendanceNotice(
                    'No existen marcaciones biométricas para este funcionario en el período seleccionado.'),
              if (report.pending.isNotEmpty) AttendancePending(report.pending),
              _EmptyDaysToggle(
                showEmptyDays: _showEmptyDays,
                visibleDays: visibleDays.length,
                totalDays: allDays.length,
                onChanged: (value) => setState(() => _showEmptyDays = value),
              ),
              const SizedBox(height: 8),
              _DailyReportTable(
                days: visibleDays,
                singleShift: report.singleShift,
                employeeId: widget.employeeId,
                shiftId: _assignedShift?.id ?? shift?.id ?? '',
                onMarksChanged: _load,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text('Resumen de asistencia',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          _ReportSummary(summary: report.summary),
        ],
      ],
    );
  }
}

class _EmployeeInfoCard extends StatelessWidget {
  const _EmployeeInfoCard({required this.employee, required this.employeeId});
  final AttendanceEmployee employee;
  final String employeeId;

  static String _value(String? raw) =>
      (raw == null || raw.trim().isEmpty) ? '—' : raw;

  static String _contractLabel(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '—';
    return employeeContractTypeLabel(raw.trim());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final nameStyle = theme.textTheme.titleLarge?.copyWith(
      fontSize: 18,
      fontWeight: FontWeight.w800,
      color: UiColors.textPrimary,
      height: 1.15,
    );
    final positionStyle = theme.textTheme.bodyMedium?.copyWith(
        fontSize: 13, fontWeight: FontWeight.w600, color: UiColors.textSecondary);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: UiColors.surface,
        border: Border.all(color: UiColors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: LayoutBuilder(builder: (context, constraints) {
        final stacked = constraints.maxWidth < 520;
        final details = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text(employee.name, style: nameStyle)),
                const SizedBox(width: 8),
                StatusBadge(
                    label: employee.isActive ? 'Activo' : 'Inactivo'),
              ],
            ),
            if (_value(employee.position) != '—') ...[
              const SizedBox(height: 4),
              Text(_value(employee.position), style: positionStyle),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 16,
              runSpacing: 10,
              children: [
                _EmployeeMetaField(
                    label: 'Cédula de identidad',
                    value: _value(employee.document)),
                _EmployeeMetaField(
                    label: 'Unidad organizacional',
                    value: _value(employee.unit)),
                _EmployeeMetaField(
                    label: 'Tipo de contrato',
                    value: _contractLabel(employee.contract)),
              ],
            ),
          ],
        );
        final photo = ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: EmployeePhotoAvatar(
            employeeId: employeeId,
            name: employee.name,
            radius: 50,
          ),
        );
        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: photo),
              const SizedBox(height: 12),
              details,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            photo,
            const SizedBox(width: 16),
            Expanded(child: details),
          ],
        );
      }),
    );
  }
}

class _EmployeeMetaField extends StatelessWidget {
  const _EmployeeMetaField({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: theme.textTheme.labelMedium?.copyWith(
                fontSize: 11, color: UiColors.textSecondary, height: 1.1)),
        const SizedBox(height: 2),
        Text(value,
            style: theme.textTheme.bodyMedium?.copyWith(
                fontSize: 13, fontWeight: FontWeight.w600, height: 1.2),
            maxLines: 2,
            overflow: TextOverflow.ellipsis),
      ],
    );
  }
}

class _InstitutionalPeriodCard extends StatelessWidget {
  const _InstitutionalPeriodCard({required this.rows});
  final List<InstitutionalPeriodRow> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
  final theme = Theme.of(context);
    return _ReportCard(
      title: 'Calendario institucional del periodo',
      icon: Icons.event_note_outlined,
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 92,
                  child: Text(
                    attendanceDate(row.date),
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: theme.textTheme.bodyMedium?.copyWith(
                          fontSize: 12, color: UiColors.textPrimary),
                      children: [
                        TextSpan(
                          text: '${row.kind}: ',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(text: row.detail),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard(
      {required this.title, required this.icon, required this.children});
  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: UiColors.surface,
          border: Border.all(color: UiColors.border),
          borderRadius: BorderRadius.circular(12),
        ),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(icon, size: 18, color: UiColors.primary),
            const SizedBox(width: 8),
            Expanded(
                child: Text(title,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontSize: 15, fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 8),
          ...children,
        ]),
      );
}

class _ReportSummary extends StatelessWidget {
  const _ReportSummary({required this.summary});
  final AttendanceSummary? summary;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    if (s == null) {
      return const AttendanceNotice(
          'No hay un resumen evaluado para este período.');
    }
    final values = <(IconData, String, String, Color)>[
      (Icons.calendar_today_outlined, 'Días evaluados', '${s.evaluated}',
          UiColors.primary),
      (Icons.check_circle_outline, 'Normales', '${s.normal}', UiColors.success),
      (Icons.info_outline, 'Observaciones', '${s.observations}',
          UiColors.warning),
      (Icons.warning_amber_outlined, 'Anomalías', '${s.anomalies}',
          UiColors.danger),
      (Icons.hourglass_empty_outlined, 'Sin datos', '${s.noData}',
          UiColors.textMuted),
      (Icons.fingerprint, 'Marcaciones', '${s.records}', UiColors.primary),
      (Icons.report_problem_outlined, 'Incidencias', '${s.incidents}',
          UiColors.warning),
      (Icons.schedule, 'Atrasos (min)', attendanceMinutes(s.lateMinutes),
          UiColors.warning),
      (Icons.logout, 'Salidas anticipadas (min)',
          attendanceMinutes(s.earlyMinutes), UiColors.warning),
      (Icons.more_time, 'Horas extra (min)',
          attendanceMinutes(s.overtimeMinutes), UiColors.primary),
      if (s.grossEarlyMinutes != null)
        (Icons.timer_off_outlined, 'Salida bruta (min)',
            attendanceMinutes(s.grossEarlyMinutes), UiColors.textMuted),
      if (s.absenceMinutes != null)
        (Icons.event_busy_outlined, 'Ausencia (min)',
            attendanceMinutes(s.absenceMinutes), UiColors.danger),
    ];
    return LayoutBuilder(builder: (context, constraints) {
      const spacing = 10.0;
      final columns =
          ((constraints.maxWidth + spacing) / 148).floor().clamp(1, 4);
      final width = (constraints.maxWidth - spacing * (columns - 1)) / columns;
      final theme = Theme.of(context);
      return Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: [
          for (final (icon, label, value, accent) in values)
            Container(
              width: width,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              constraints: const BoxConstraints(minHeight: 72),
              decoration: BoxDecoration(
                color: UiColors.surface,
                border: Border.all(color: UiColors.border),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(icon, size: 15, color: accent),
                    const SizedBox(width: 7),
                    Expanded(
                        child: Text(label,
                            style: theme.textTheme.labelMedium?.copyWith(
                                fontSize: 11.5, color: UiColors.textSecondary))),
                  ]),
                  const SizedBox(height: 4),
                  Text(value,
                      style: theme.textTheme.titleLarge?.copyWith(
                          color: UiColors.textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()])),
                ],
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
              style: theme.textTheme.bodyMedium?.copyWith(fontSize: 13)),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            '$visibleDays de $totalDays días',
            style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}

class _DailyReportTable extends StatefulWidget {
  const _DailyReportTable({
    required this.days,
    required this.singleShift,
    required this.employeeId,
    required this.shiftId,
    this.onMarksChanged,
  });
  final List<ServerAttendanceDay> days;
  final bool singleShift;
  final String employeeId, shiftId;

  /// Recalcula el informe tras activar o desactivar una marcación.
  final Future<void> Function()? onMarksChanged;

  @override
  State<_DailyReportTable> createState() => _DailyReportTableState();
}

class _DailyReportTableState extends State<_DailyReportTable> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _showMarks(BuildContext context, ServerAttendanceDay day) async {
    final session = context.read<AppSessionCubit?>()?.state.userSession;
    final canReview = hasPermission(session, Permissions.attendanceManage);
    final onChanged = widget.onMarksChanged;
    final shiftId = widget.shiftId.isNotEmpty
        ? widget.shiftId
        : day.scheduleShiftId;
    if (canReview && (shiftId == null || shiftId.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text(
            'No hay turno asignado para este día; asigne un turno antes de revisar marcaciones.'),
      ));
      return;
    }
    final saved = await showDialog<bool>(
        context: context,
        builder: (context) => canReview
            ? MarkReviewDialog(
                day: day,
                employeeId: widget.employeeId,
                save: (decisions, reason) => sl<AttendanceRepository>()
                    .reviewMarks(
                        widget.employeeId,
                        shiftId!,
                        DateFormat('yyyy-MM-dd').format(day.date),
                        decisions,
                        reason),
              )
            : MarksActivationDialog(
                day: day,
                readOnly: true,
                onChanged: () async {},
              ));
    if (saved == true && mounted) await onChanged?.call();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final theme = Theme.of(context);
        final singleShift = widget.singleShift;
        return Scrollbar(
            controller: _scroll,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: box.maxWidth),
                child: DataTable(
                  border: const TableBorder(
                    horizontalInside: BorderSide(color: UiColors.borderLight),
                    bottom: BorderSide(color: UiColors.border),
                  ),
                  dataTextStyle: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 12,
                      fontFeatures: const [FontFeature.tabularFigures()]),
                  headingTextStyle: theme.textTheme.labelMedium?.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: UiColors.textPrimary),
                  headingRowColor:
                      const WidgetStatePropertyAll(UiColors.primarySoft),
                  headingRowHeight: 46,
                  dataRowMinHeight: 38,
                  dataRowMaxHeight: double.infinity,
                  columnSpacing: 8,
                  horizontalMargin: 10,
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
                      'Horas extra (min)',
                      'Marcaciones',
                      'Estado',
                      'Observaciones',
                      'Evidencia',
                    ])
                      DataColumn(
                        numeric:
                            title.endsWith('(min)') || title == 'Marcaciones',
                        label: SizedBox(
                          width: switch (title) {
                            'Fecha' => 80,
                            'Entrada' || 'Salida' => 85,
                            'Entrada 1ra jornada' ||
                            'Salida 1ra jornada' ||
                            'Entrada 2da jornada' ||
                            'Salida 2da jornada' =>
                              104,
                            'Marcaciones' => 76,
                            'Estado' => 92,
                            'Observaciones' => 208,
                            'Evidencia' => 134,
                            'Salida anticipada (min)' => 114,
                            _ => 90,
                          },
                          child: Text(
                            title,
                            softWrap: true,
                            textAlign: title.endsWith('(min)') ||
                                    title == 'Marcaciones'
                                ? TextAlign.end
                                : TextAlign.start,
                          ),
                        ),
                      ),
                  ],
                  rows: [
                    for (final (index, day) in widget.days.indexed)
                      DataRow(
                          color: WidgetStatePropertyAll(index.isEven
                              ? UiColors.surface
                              : UiColors.background),
                          cells: [
                            DataCell(Text(attendanceDate(day.date))),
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
                              DataCell(Text(stamp != null &&
                                      !DateUtils.isSameDay(stamp, day.date)
                                  ? DateFormat('dd/MM HH:mm').format(stamp)
                                  : attendanceTime(stamp))),
                            for (final minutes in [
                              day.lateMinutes,
                              day.earlyMinutes,
                              day.overtimeMinutes
                            ])
                              DataCell(Text(attendanceMinutes(minutes))),
                            DataCell(Text('${day.records.length}')),
                            DataCell(AttendanceStatusBadge(day.status)),
                            DataCell(SizedBox(
                              width: 208,
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 6),
                                child: Text(attendanceObservations(day),
                                    softWrap: true),
                              ),
                            )),
                            DataCell(day.records.isEmpty
                                ? const Text('—')
                                : TextButton.icon(
                                    style: TextButton.styleFrom(
                                      foregroundColor: UiColors.primary,
                                      backgroundColor: UiColors.primarySoft,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 4),
                                      minimumSize: const Size(0, 30),
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      textStyle: theme.textTheme.labelSmall
                                          ?.copyWith(
                                              fontWeight: FontWeight.w700),
                                    ),
                                    icon: const Icon(Icons.visibility_outlined,
                                        size: 15),
                                    onPressed: () => _showMarks(context, day),
                                    label: Text(
                                        'Ver marcaciones (${day.records.length})'))),
                          ]),
                  ],
                ),
              ),
            ));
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
          .map((value) => '${attendanceTime(value)}'
              '${DateUtils.isSameDay(value, day.date) ? '' : ' (+1 día)'}')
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
      dense: true,
      initiallyExpanded: groups.length == 1,
      title: const Text('Horarios programados', style: TextStyle(fontSize: 13)),
      children: [
        for (final group in groups.entries)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(group.key, style: const TextStyle(fontSize: 13)),
            subtitle: groups.length == 1
                ? null
                : Text(
                    group.value
                        .map((day) => DateFormat('dd/MM').format(day))
                        .join(', '),
                    style: const TextStyle(fontSize: 12)),
          ),
      ],
    );
  }
}
