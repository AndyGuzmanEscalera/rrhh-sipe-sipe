import 'package:rrhh_sipe_sipe/core/datetime/institutional_clock.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/pickers/institutional_date_fields.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/searchable_list_toolbar.dart';
import 'package:rrhh_sipe_sipe/core/auth/permission_guard.dart';
import 'package:rrhh_sipe_sipe/core/auth/permissions.dart';
import 'package:rrhh_sipe_sipe/features/app/cubit/app_session_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/empty_state.dart';
import 'package:rrhh_sipe_sipe/features/special_schedules/cubit/special_schedules_cubit.dart';
import 'package:rrhh_sipe_sipe/features/special_schedules/widgets/special_schedule_form_dialog.dart';

/// Calendario institucional: jornadas especiales por fecha.
///
/// Una jornada institucional activa tiene prioridad sobre la jornada
/// asignada al funcionario para esa fecha.
class SpecialSchedulesPage extends StatelessWidget {
  const SpecialSchedulesPage({super.key});

  @override
  Widget build(BuildContext context) => const PermissionGuard(
        permission: Permissions.attendanceRead,
        child: _SpecialSchedulesCatalog(),
      );
}

class _SpecialSchedulesCatalog extends StatefulWidget {
  const _SpecialSchedulesCatalog();

  @override
  State<_SpecialSchedulesCatalog> createState() => _SpecialSchedulesPageState();
}

class _SpecialSchedulesPageState extends State<_SpecialSchedulesCatalog> {
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<SpecialSchedulesCubit>().initialize();
    });
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<SpecialSchedulesCubit, SpecialSchedulesState>(
        listener: (context, state) {
          if (state.error.isNotEmpty) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(
                content: Text(state.error),
                backgroundColor: UiColors.danger,
              ));
          } else if (state.notice.isNotEmpty) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(state.notice)));
            context.read<SpecialSchedulesCubit>().clearNotice();
          }
        },
        builder: (context, state) {
          final cubit = context.read<SpecialSchedulesCubit>();
          final canManage = hasPermission(
              context.watch<AppSessionCubit>().state.userSession,
              Permissions.attendanceManage);
          final rows = state.schedules
              .where((row) =>
                  (!state.onlyActive || row.isActive) &&
                  matchesListSearch(
                      _query, [row.reason, row.shiftType, row.date]))
              .toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(
                state: state,
                onCreate: canManage ? () => _openForm(context, cubit) : null,
              ),
              const SizedBox(height: 12),
              InstitutionalDateRangeField(
                start: state.from ?? InstitutionalClock.currentMonth().start,
                end: state.to ?? InstitutionalClock.currentMonth().end,
                onChanged: (range) => cubit.setPeriod(range.start, range.end),
              ),
              const SizedBox(height: 8),
              SearchableListToolbar(
                  label: 'Buscar jornada',
                  query: _query,
                  onChanged: (query) => setState(() => _query = query),
                  onRefresh: cubit.load,
                  loading: state.loading,
                  count: rows.length),
              const SizedBox(height: 12),
              _Body(
                state: state.copyWith(schedules: rows),
                cubit: cubit,
                onEdit: canManage
                    ? (schedule) => _openForm(context, cubit, schedule)
                    : null,
              ),
            ],
          );
        },
      );

  Future<void> _openForm(BuildContext context, SpecialSchedulesCubit cubit,
      [SpecialSchedule? current]) async {
    final saved = await showSpecialScheduleForm(
      context,
      current: current,
      shifts: cubit.state.shifts,
    );
    if (saved != null) {
      await cubit.save(
        current: current,
        date: saved.date,
        reason: saved.reason,
        split: saved.split,
        entryTime: saved.entryTime,
        exitTime: saved.exitTime,
        secondEntryTime: saved.secondEntryTime,
        secondExitTime: saved.secondExitTime,
        entryTolerance: saved.entryTolerance,
        secondEntryTolerance: saved.secondEntryTolerance,
        shiftIds: saved.shiftIds,
      );
    }
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.state, required this.onCreate});

  final SpecialSchedulesState state;
  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 900;
    final title = Text(
      'Calendario institucional',
      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
    );
    const subtitle = Text(
      'Jornadas especiales por fecha. Al existir una jornada institucional '
      'activa, esta tiene prioridad sobre el turno asignado para esa fecha.',
      style: TextStyle(color: UiColors.textSecondary),
    );
    final actions = [
      FilterChip(
        label: const Text('Solo activas'),
        selected: state.onlyActive,
        onSelected: (value) =>
            context.read<SpecialSchedulesCubit>().filterActive(value),
      ),
      const SizedBox(width: 10),
      if (onCreate != null)
        FilledButton.icon(
          onPressed: state.saving ? null : onCreate,
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Nueva jornada'),
        ),
    ];

    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title,
          const SizedBox(height: 6),
          subtitle,
          const SizedBox(height: 14),
          Wrap(spacing: 10, runSpacing: 10, children: actions),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
            child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [title, const SizedBox(height: 6), subtitle],
        )),
        const SizedBox(width: 16),
        Wrap(spacing: 10, runSpacing: 10, children: actions),
      ],
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.state,
    required this.cubit,
    required this.onEdit,
  });

  final SpecialSchedulesState state;
  final SpecialSchedulesCubit cubit;
  final void Function(SpecialSchedule schedule)? onEdit;

  @override
  Widget build(BuildContext context) {
    if (state.loading && state.schedules.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.schedules.isEmpty) {
      return const EmptyState(
        title: 'Sin jornadas institucionales',
        message:
            'Registre una jornada especial cuando la institución modifique el '
            'horario de una fecha determinada.',
        icon: Icons.event_note_outlined,
      );
    }
    return LayoutBuilder(builder: (context, constraints) {
      final compact = constraints.maxWidth < 760;
      final rows = state.schedules
          .map((item) => _ScheduleRow(
                schedule: item,
                compact: compact,
                onEdit: onEdit == null ? null : () => onEdit!(item),
                onToggle:
                    onEdit == null ? null : () => cubit.toggleActive(item),
                onHistory: () => _showHistory(context, cubit, item),
              ))
          .toList(growable: false);
      return Column(children: rows);
    });
  }

  Future<void> _showHistory(BuildContext context, SpecialSchedulesCubit cubit,
      SpecialSchedule schedule) async {
    await cubit.loadHistory(schedule.id);
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Historial de cambios'),
        content: SizedBox(
          width: 460,
          child: BlocBuilder<SpecialSchedulesCubit, SpecialSchedulesState>(
            bloc: cubit,
            builder: (context, state) {
              if (state.history.isEmpty) {
                return const Text('Sin cambios registrados.');
              }
              return ListView(
                shrinkWrap: true,
                children: state.history
                    .map((item) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.history_rounded, size: 18),
                          title: Text(_actionLabel(item.action)),
                          subtitle: Text(
                            item.createdAt == null
                                ? ''
                                : item.createdAt!
                                    .toLocal()
                                    .toString()
                                    .substring(0, 16),
                          ),
                        ))
                    .toList(growable: false),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
    cubit.clearHistory();
  }

  static String _actionLabel(String action) => switch (action) {
        'created' => 'Jornada registrada',
        'updated' => 'Jornada modificada',
        'activated' => 'Jornada activada',
        'deactivated' => 'Jornada desactivada',
        _ => action,
      };
}

class _ScheduleRow extends StatelessWidget {
  const _ScheduleRow({
    required this.schedule,
    required this.compact,
    required this.onEdit,
    required this.onToggle,
    required this.onHistory,
  });

  final SpecialSchedule schedule;
  final bool compact;
  final VoidCallback? onEdit;
  final VoidCallback? onToggle;
  final VoidCallback onHistory;

  @override
  Widget build(BuildContext context) {
    final date = '${schedule.date.year.toString().padLeft(4, '0')}-'
        '${schedule.date.month.toString().padLeft(2, '0')}-'
        '${schedule.date.day.toString().padLeft(2, '0')}';
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Text(date,
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(width: 10),
          _Tag(
            label: schedule.isSplit ? '2 turnos' : '1 turno',
            color: schedule.isSplit ? UiColors.primary : UiColors.info,
          ),
          const SizedBox(width: 8),
          _Tag(
            label: schedule.isActive ? 'Activa' : 'Inactiva',
            color: schedule.isActive ? UiColors.success : UiColors.textMuted,
          ),
          const SizedBox(width: 8),
          _Tag(label: schedule.shiftScopeLabel, color: UiColors.primary),
        ]),
        const SizedBox(height: 6),
        Text(schedule.scheduleLabel,
            style: const TextStyle(
                fontWeight: FontWeight.w600, color: UiColors.textSecondary)),
        const SizedBox(height: 2),
        Text(
          schedule.isSplit
              ? 'Tolerancias de entrada: ${schedule.entryTolerance} / ${schedule.secondEntryTolerance} min'
              : 'Tolerancia de entrada: ${schedule.entryTolerance} min',
          style: const TextStyle(color: UiColors.textMuted, fontSize: 12),
        ),
        const SizedBox(height: 4),
        Text(schedule.reason,
            style:
                const TextStyle(color: UiColors.textSecondary, fontSize: 13)),
      ],
    );
    final actions = Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        if (onEdit != null)
          IconButton(
            tooltip: 'Editar',
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined, size: 19),
          ),
        if (onToggle != null)
          IconButton(
            tooltip: schedule.isActive ? 'Desactivar' : 'Activar',
            onPressed: onToggle,
            icon: Icon(
              schedule.isActive
                  ? Icons.toggle_off_outlined
                  : Icons.toggle_on_outlined,
              size: 19,
            ),
          ),
        IconButton(
          tooltip: 'Historial',
          onPressed: onHistory,
          icon: const Icon(Icons.history_rounded, size: 19),
        ),
      ],
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: UiColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: UiColors.borderLight),
      ),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [info, const SizedBox(height: 8), actions],
            )
          : Row(
              children: [
                Expanded(child: info),
                actions,
              ],
            ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w700, color: color),
        ),
      );
}
