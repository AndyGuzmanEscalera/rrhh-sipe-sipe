import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/auth/permissions.dart';
import 'package:rrhh_sipe_sipe/core/routes.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';
import 'package:rrhh_sipe_sipe/features/app/cubit/app_session_cubit.dart';
import 'package:rrhh_sipe_sipe/features/attendance/models/attendance_presentation.dart';
import 'package:rrhh_sipe_sipe/features/dashboard/cubit/dashboard_cubit.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/empty_state.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/pickers/institutional_date_fields.dart';

const _contractLabels = {
  'planta': 'Planta',
  'consultor': 'Consultor',
  'eventual': 'Eventual',
  'sin_contrato': 'Sin contrato',
};

const _pieColors = [
  UiColors.primary,
  UiColors.info,
  UiColors.warning,
  UiColors.textMuted,
  UiColors.success,
];

String _dashboardIncidentLabel(String key) {
  if (key.isEmpty) return 'Sin tipo';
  return attendanceIncidentLabel(key.toUpperCase());
}

String _formatDurationSeconds(int seconds) {
  if (seconds <= 0) return '0:00';
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  return '$h:${m.toString().padLeft(2, '0')}';
}

String? _formatBiometricTimestamp(Object? raw) {
  if (raw == null) return null;
  final text = raw.toString().trim();
  if (text.isEmpty) return null;
  final parsed = DateTime.tryParse(text);
  if (parsed == null) return text;
  return DateFormat('dd/MM/yyyy HH:mm').format(parsed.toLocal());
}

String _biometricStatusLabel(String? status) {
  return switch (status?.toLowerCase()) {
    'completed' || 'success' || 'succeeded' => 'Completado',
    'failed' || 'error' => 'Fallido',
    'processing' || 'running' || 'in_progress' => 'En proceso',
    'pending' || 'queued' => 'En cola',
    _ => status?.isNotEmpty == true ? status! : 'Sin importaciones',
  };
}

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DashboardCubit, DashboardState>(
      builder: (context, state) {
        final cubit = context.read<DashboardCubit>();
        final session = context.watch<AppSessionCubit>().state.userSession;
        final from = state.rangeStart;
        final to = state.rangeEnd;
        final overview = state.overview;

        return LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 640;
            final wide = constraints.maxWidth >= 1000;
            final kpiColumns = wide ? 4 : (constraints.maxWidth >= 520 ? 2 : 1);
            final kpiWidth = kpiColumns == 1
                ? constraints.maxWidth
                : (constraints.maxWidth - (kpiColumns - 1) * 12) / kpiColumns;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _DashboardHeader(
                  compact: compact,
                  loading: state.loading,
                  from: from,
                  to: to,
                  onRangeApplied: cubit.applyRange,
                  onRefresh: state.loading ? null : cubit.refresh,
                ),
                if (state.error.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _ErrorBanner(
                    message: state.error,
                    onRetry: cubit.load,
                  ),
                ],
                if (state.partialError.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _PartialErrorBanner(message: state.partialError),
                ],
                const SizedBox(height: 18),
                if (state.loading && overview == null)
                  _DashboardSkeleton(compact: compact, kpiColumns: kpiColumns)
                else if (overview == null && state.error.isEmpty)
                  const EmptyState(
                    title: 'Sin datos del panel',
                    message: 'Seleccione un periodo o actualice la vista.',
                    icon: Icons.space_dashboard_outlined,
                  )
                else if (overview != null) ...[
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      _KpiCard(
                        width: kpiWidth,
                        label: 'Funcionarios activos',
                        value: '${overview.activeEmployees}',
                        icon: Icons.people_outline_rounded,
                        color: UiColors.primary,
                      ),
                      _KpiCard(
                        width: kpiWidth,
                        label: 'Con turno',
                        value: '${overview.withShift}',
                        icon: Icons.schedule_outlined,
                        color: UiColors.info,
                      ),
                      _KpiCard(
                        width: kpiWidth,
                        label: 'Sin turno',
                        value: '${overview.withoutShift}',
                        icon: Icons.event_busy_outlined,
                        color: UiColors.warning,
                      ),
                      _KpiCard(
                        width: kpiWidth,
                        label: 'Días regulares',
                        value: '${overview.regularDays}',
                        icon: Icons.check_circle_outline_rounded,
                        color: UiColors.success,
                      ),
                      _KpiCard(
                        width: kpiWidth,
                        label: 'Días con incidencias',
                        value: '${overview.incidentDays}',
                        icon: Icons.report_problem_outlined,
                        color: UiColors.warning,
                      ),
                      _KpiCard(
                        width: kpiWidth,
                        label: 'Ausencias confirmadas',
                        value: '${overview.absenceDays}',
                        icon: Icons.person_off_outlined,
                        color: UiColors.danger,
                      ),
                      _KpiCard(
                        width: kpiWidth,
                        label: 'Hojas de salida',
                        value: '${overview.exitSlipsInPeriod}',
                        icon: Icons.exit_to_app_rounded,
                        color: UiColors.primary,
                      ),
                      _KpiCard(
                        width: kpiWidth,
                        label: 'Justificativos',
                        value: '${overview.admin.justificationsInPeriod}',
                        icon: Icons.fact_check_outlined,
                        color: UiColors.info,
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _DashboardRow(
                    compact: compact,
                    leftFlex: 3,
                    left: _SectionCard(
                      title: 'Tendencia diaria de asistencia',
                      subtitle: 'Normal, con incidencias y ausencias confirmadas',
                      child: SizedBox(
                        height: 260,
                        child: overview.dailyTrend.isEmpty
                            ? const _ChartEmpty(
                                message: 'No hay tendencia diaria para el periodo.',
                              )
                            : Column(
                                children: [
                                  const _TrendLegend(),
                                  const SizedBox(height: 8),
                                  SizedBox(
                                    height: 200,
                                    child: _DailyTrendChart(
                                      trend: overview.dailyTrend,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                    right: _SectionCard(
                      title: 'Distribución por contrato',
                      child: SizedBox(
                        height: 260,
                        child: overview.byContract.isEmpty
                            ? const _ChartEmpty(message: 'Sin datos de contrato.')
                            : _ContractPieChart(items: overview.byContract),
                      ),
                    ),
                    rightFlex: 2,
                  ),
                  const SizedBox(height: 12),
                  _DashboardRow(
                    compact: compact,
                    left: _SectionCard(
                      title: 'Funcionarios por turno',
                      child: _HorizontalBarList(
                        items: [
                          for (final row in overview.byShift)
                            _BarItem(label: row.shiftName, value: row.count),
                        ],
                        emptyMessage: 'Sin turnos asignados.',
                      ),
                    ),
                    right: _SectionCard(
                      title: 'Incidencias por tipo',
                      child: _HorizontalBarList(
                        items: [
                          for (final row in overview.incidents)
                            _BarItem(
                              label: _dashboardIncidentLabel(row.key),
                              value: row.count,
                            ),
                        ],
                        emptyMessage: 'Sin incidencias en el periodo.',
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _DashboardRow(
                    compact: compact,
                    left: _SectionCard(
                      title: 'Hojas de salida por motivo',
                      child: _HorizontalBarList(
                        items: [
                          for (final row in overview.exitSlipsByReason)
                            _BarItem(label: row.label, value: row.count),
                        ],
                        emptyMessage: 'Sin hojas de salida registradas.',
                      ),
                    ),
                    right: _SectionCard(
                      title: 'Totales de tiempo (periodo)',
                      subtitle: 'Atrasos, salidas anticipadas y horas extra',
                      child: SizedBox(
                        height: 220,
                        child: _TimeTotalsBarChart(totals: overview.totals),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _AdminControlSection(session: session, admin: overview.admin),
                  const SizedBox(height: 12),
                  _BiometricSection(latest: overview.biometricLatest),
                  const SizedBox(height: 12),
                  _QuickActionsRow(session: session, compact: compact),
                ],
                if (state.loading && overview != null) ...[
                  const SizedBox(height: 12),
                  const LinearProgressIndicator(
                    minHeight: 2,
                    color: UiColors.primary,
                    backgroundColor: UiColors.primarySoft,
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }
}

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({
    required this.compact,
    required this.loading,
    required this.from,
    required this.to,
    required this.onRangeApplied,
    required this.onRefresh,
  });

  final bool compact;
  final bool loading;
  final DateTime? from;
  final DateTime? to;
  final Future<void> Function(DateTimeRange range) onRangeApplied;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final controls = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (from != null && to != null)
          InstitutionalDateRangeField(
            start: from!,
            end: to!,
            compact: compact,
            label: compact ? null : 'Periodo',
            onChanged: onRangeApplied,
          ),
        IconButton(
          tooltip: 'Actualizar',
          onPressed: onRefresh,
          icon: loading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh_rounded),
        ),
      ],
    );

    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Panel de Recursos Humanos',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: UiColors.textPrimary,
              ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Gobierno Autónomo Municipal de Sipe Sipe',
          style: TextStyle(color: UiColors.textSecondary, fontSize: 13),
        ),
      ],
    );

    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          titleBlock,
          const SizedBox(height: 12),
          controls,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: titleBlock),
        const SizedBox(width: 12),
        controls,
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFFEF2F2),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            const Icon(Icons.error_outline, color: UiColors.danger, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(message, style: const TextStyle(fontSize: 13)),
            ),
            TextButton(onPressed: onRetry, child: const Text('Reintentar')),
          ],
        ),
      ),
    );
  }
}

class _PartialErrorBanner extends StatelessWidget {
  const _PartialErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: UiColors.warningSoft,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            const Icon(Icons.warning_amber_rounded,
                color: UiColors.warning, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'No se pudo actualizar: $message',
                style: const TextStyle(fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.width,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final double width;
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: UiColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: UiColors.borderLight),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withOpacity(.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11,
                      color: UiColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontSize: 22,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.child,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: UiColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: UiColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
              )),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(subtitle!,
                style: const TextStyle(
                  fontSize: 12,
                  color: UiColors.textSecondary,
                )),
          ],
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _TrendLegend extends StatelessWidget {
  const _TrendLegend();

  @override
  Widget build(BuildContext context) {
    Widget item(Color color, String label) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(fontSize: 11)),
          ],
        );

    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: [
        item(UiColors.success, 'Normal'),
        item(UiColors.warning, 'Con incidencias'),
        item(UiColors.danger, 'Ausencia confirmada'),
      ],
    );
  }
}

class _ChartEmpty extends StatelessWidget {
  const _ChartEmpty({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(color: UiColors.textSecondary, fontSize: 13),
      ),
    );
  }
}

class _DailyTrendChart extends StatelessWidget {
  const _DailyTrendChart({required this.trend});

  final List<DashboardDailyTrend> trend;

  @override
  Widget build(BuildContext context) {
    final maxY = trend
        .map((e) => [e.normal, e.withIncidents, e.confirmedAbsence])
        .expand((e) => e)
        .fold<int>(0, (a, b) => a > b ? a : b)
        .toDouble();
    final ceiling = maxY < 1 ? 1.0 : maxY * 1.15;

    LineChartBarData line(
      List<FlSpot> spots,
      Color color,
    ) =>
        LineChartBarData(
          spots: spots,
          isCurved: true,
          barWidth: 2.5,
          dotData: const FlDotData(show: false),
          color: color,
          belowBarData: BarAreaData(show: false),
        );

    List<FlSpot> spots(int Function(DashboardDailyTrend e) pick) {
      return [
        for (var i = 0; i < trend.length; i++)
          FlSpot(i.toDouble(), pick(trend[i]).toDouble()),
      ];
    }

    return LineChart(
      LineChartData(
        minY: 0,
        maxY: ceiling,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) =>
              const FlLine(color: UiColors.borderLight, strokeWidth: 1),
        ),
        titlesData: FlTitlesData(
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              getTitlesWidget: (value, _) => Text(
                value.toInt().toString(),
                style: const TextStyle(fontSize: 10, color: UiColors.textMuted),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              interval: (trend.length / 6).clamp(1, 999).toDouble(),
              getTitlesWidget: (value, _) {
                final i = value.toInt();
                if (i < 0 || i >= trend.length) return const SizedBox.shrink();
                final parsed = DateTime.tryParse(trend[i].date);
                final label = parsed == null
                    ? trend[i].date
                    : DateFormat('dd/MM').format(parsed);
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    label,
                    style: const TextStyle(
                        fontSize: 9, color: UiColors.textMuted),
                  ),
                );
              },
            ),
          ),
        ),
        borderData: FlBorderData(show: false),
        lineBarsData: [
          line(spots((e) => e.normal), UiColors.success),
          line(spots((e) => e.withIncidents), UiColors.warning),
          line(spots((e) => e.confirmedAbsence), UiColors.danger),
        ],
      ),
    );
  }
}

class _ContractPieChart extends StatelessWidget {
  const _ContractPieChart({required this.items});

  final List<DashboardCount> items;

  @override
  Widget build(BuildContext context) {
    final total = items.fold<int>(0, (sum, e) => sum + e.count);
    if (total == 0) {
      return const _ChartEmpty(message: 'Sin funcionarios en el periodo.');
    }

    return Row(
      children: [
        Expanded(
          child: PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 36,
              sections: [
                for (var i = 0; i < items.length; i++)
                  PieChartSectionData(
                    value: items[i].count.toDouble(),
                    color: _pieColors[i % _pieColors.length],
                    radius: 52,
                    title: '${((items[i].count / total) * 100).round()}%',
                    titleStyle: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < items.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: _pieColors[i % _pieColors.length],
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _contractLabels[items[i].key] ?? items[i].key,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      Text(
                        '${items[i].count}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BarItem {
  const _BarItem({required this.label, required this.value});

  final String label;
  final int value;
}

class _HorizontalBarList extends StatelessWidget {
  const _HorizontalBarList({
    required this.items,
    required this.emptyMessage,
  });

  final List<_BarItem> items;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(emptyMessage,
              style: const TextStyle(
                  color: UiColors.textSecondary, fontSize: 13)),
        ),
      );
    }

    final max = items.fold<int>(0, (m, e) => e.value > m ? e.value : m);

    return Column(
      children: [
        for (final item in items.take(8))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${item.value}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: max == 0 ? 0 : item.value / max,
                    minHeight: 8,
                    color: UiColors.primary,
                    backgroundColor: UiColors.primarySoft,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _TimeTotalsBarChart extends StatelessWidget {
  const _TimeTotalsBarChart({required this.totals});

  final DashboardAttendanceTotals totals;

  @override
  Widget build(BuildContext context) {
    final data = [
      ('Atrasos', totals.lateSeconds, UiColors.warning),
      ('Salidas anticipadas', totals.earlySeconds, UiColors.info),
      ('Horas extra', totals.overtimeSeconds, UiColors.primary),
    ];
    final maxSeconds =
        data.map((e) => e.$2).fold<int>(0, (m, v) => v > m ? v : m);
    final maxY = (maxSeconds <= 0 ? 3600 : maxSeconds * 1.2).toDouble();

    return BarChart(
      BarChartData(
        maxY: maxY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) =>
              const FlLine(color: UiColors.borderLight, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 44,
              getTitlesWidget: (value, _) {
                if (value <= 0) {
                  return const Text('0:00',
                      style:
                          TextStyle(fontSize: 9, color: UiColors.textMuted));
                }
                return Text(
                  _formatDurationSeconds(value.toInt()),
                  style: const TextStyle(
                      fontSize: 9, color: UiColors.textMuted),
                );
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, _) {
                final i = value.toInt();
                if (i < 0 || i >= data.length) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    data[i].$1,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 9, color: UiColors.textSecondary),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < data.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: data[i].$2.toDouble(),
                  width: 28,
                  color: data[i].$3,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(6),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _AdminControlSection extends StatelessWidget {
  const _AdminControlSection({
    required this.session,
    required this.admin,
  });

  final UserSession? session;
  final DashboardAdminStats admin;

  @override
  Widget build(BuildContext context) {
    final canRead = hasPermission(session, Permissions.attendanceRead);

    final links = <({String label, String route, IconData icon})>[
      if (canRead)
        (
          label: 'Hojas de salida',
          route: Routes.exitSlips,
          icon: Icons.exit_to_app_rounded,
        ),
      if (canRead)
        (
          label: 'Justificativos',
          route: Routes.markJustifications,
          icon: Icons.fact_check_outlined,
        ),
      if (canRead)
        (
          label: 'Calendario institucional',
          route: Routes.institutionalCalendar,
          icon: Icons.calendar_month_outlined,
        ),
      if (canRead)
        (
          label: 'Exportación masiva',
          route: Routes.bulkExport,
          icon: Icons.folder_zip_outlined,
        ),
    ];

    if (links.isEmpty) return const SizedBox.shrink();

    return _SectionCard(
      title: 'Control administrativo',
      subtitle:
          'Hojas activas: ${admin.activeExitSlips} · Justificativos activos: ${admin.activeJustifications} · Jornadas especiales: ${admin.specialSchedulesInPeriod} · Exportaciones: ${admin.exportsCompleted} completadas / ${admin.exportsProcessing} en proceso',
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final link in links)
            OutlinedButton.icon(
              onPressed: () => context.go(link.route),
              icon: Icon(link.icon, size: 18),
              label: Text(link.label),
            ),
        ],
      ),
    );
  }
}

class _BiometricSection extends StatelessWidget {
  const _BiometricSection({required this.latest});

  final Map<String, dynamic>? latest;

  @override
  Widget build(BuildContext context) {
    final status = latest?['status']?.toString();
    final finished = _formatBiometricTimestamp(latest?['finished_at']);
    final records = latest?['records_received'];
    final errorMessage = latest?['error_message']?.toString();

    return _SectionCard(
      title: 'Última importación biométrica',
      child: latest == null
          ? const Text(
              'Aún no hay importaciones registradas en el periodo consultado.',
              style: TextStyle(color: UiColors.textSecondary, fontSize: 13),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _BiometricRow(
                  label: 'Estado',
                  value: _biometricStatusLabel(status),
                ),
                if (finished != null)
                  _BiometricRow(label: 'Finalizado', value: finished),
                if (records != null)
                  _BiometricRow(label: 'Registros recibidos', value: '$records'),
                if (errorMessage != null && errorMessage.isNotEmpty)
                  _BiometricRow(
                    label: 'Detalle',
                    value: errorMessage,
                    valueColor: UiColors.danger,
                  ),
              ],
            ),
    );
  }
}

class _BiometricRow extends StatelessWidget {
  const _BiometricRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: UiColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12,
                color: valueColor ?? UiColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionsRow extends StatelessWidget {
  const _QuickActionsRow({required this.session, required this.compact});

  final UserSession? session;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final actions = <({String label, String route, IconData icon})>[
      if (hasPermission(session, Permissions.employeesRead))
        (
          label: 'Funcionarios',
          route: Routes.employees,
          icon: Icons.people_outline_rounded,
        ),
      if (hasPermission(session, Permissions.attendanceRead))
        (
          label: 'Asistencia',
          route: Routes.attendance,
          icon: Icons.fact_check_outlined,
        ),
      if (hasPermission(session, Permissions.attendanceRead))
        (
          label: 'Importar biométrico',
          route: Routes.biometricImport,
          icon: Icons.upload_file_outlined,
        ),
      if (hasPermission(session, Permissions.attendanceRead))
        (
          label: 'Turnos',
          route: Routes.shifts,
          icon: Icons.schedule_outlined,
        ),
    ];

    if (actions.isEmpty) return const SizedBox.shrink();

    return _SectionCard(
      title: 'Accesos rápidos',
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final action in actions)
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                foregroundColor: UiColors.primary,
                backgroundColor: UiColors.primarySoft,
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 12 : 14,
                  vertical: 10,
                ),
              ),
              onPressed: () => context.go(action.route),
              icon: Icon(action.icon, size: 18),
              label: Text(action.label),
            ),
        ],
      ),
    );
  }
}

class _DashboardRow extends StatelessWidget {
  const _DashboardRow({
    required this.compact,
    required this.left,
    required this.right,
    this.leftFlex = 1,
    this.rightFlex = 1,
  });

  final bool compact;
  final Widget left;
  final Widget right;
  final int leftFlex;
  final int rightFlex;

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          left,
          const SizedBox(height: 12),
          right,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: leftFlex, child: left),
        const SizedBox(width: 12),
        Expanded(flex: rightFlex, child: right),
      ],
    );
  }
}

class _DashboardSkeleton extends StatelessWidget {
  const _DashboardSkeleton({
    required this.compact,
    required this.kpiColumns,
  });

  final bool compact;
  final int kpiColumns;

  @override
  Widget build(BuildContext context) {
    Widget block({double height = 88}) => Container(
          height: height,
          decoration: BoxDecoration(
            color: UiColors.borderLight,
            borderRadius: BorderRadius.circular(14),
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: List.generate(
            8,
            (_) => SizedBox(
              width: kpiColumns == 1
                  ? double.infinity
                  : (MediaQuery.sizeOf(context).width -
                          36 * 2 -
                          (kpiColumns - 1) * 12) /
                      kpiColumns,
              child: block(height: 72),
            ),
          ),
        ),
        const SizedBox(height: 12),
        block(height: compact ? 240 : 280),
        const SizedBox(height: 12),
        block(height: 180),
      ],
    );
  }
}