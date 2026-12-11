import 'package:rrhh_sipe_sipe/shared/widgets/searchable_list_toolbar.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/pickers/institutional_date_fields.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:rrhh_sipe_sipe/shared/widgets/pickers/institutional_datetime.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/auth/permission_guard.dart';
import 'package:rrhh_sipe_sipe/core/auth/permissions.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';
import 'package:rrhh_sipe_sipe/features/app/cubit/app_session_cubit.dart';
import 'package:rrhh_sipe_sipe/features/mark_justifications/cubit/mark_justifications_cubit.dart';
import 'package:rrhh_sipe_sipe/features/mark_justifications/widgets/mark_justification_form_dialog.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/empty_state.dart';

class MarkJustificationsPage extends StatelessWidget {
  const MarkJustificationsPage({super.key});

  @override
  Widget build(BuildContext context) => const PermissionGuard(
        permission: Permissions.attendanceRead,
        child: _MarkJustificationsCatalog(),
      );
}

class _MarkJustificationsCatalog extends StatefulWidget {
  const _MarkJustificationsCatalog();

  @override
  State<_MarkJustificationsCatalog> createState() =>
      _MarkJustificationsCatalogState();
}

class _MarkJustificationsCatalogState
    extends State<_MarkJustificationsCatalog> {
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<MarkJustificationsCubit>().initialize();
    });
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<MarkJustificationsCubit, MarkJustificationsState>(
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
            context.read<MarkJustificationsCubit>().clearNotice();
          }
        },
        builder: (context, state) {
          final cubit = context.read<MarkJustificationsCubit>();
          final canManage = hasPermission(
              context.watch<AppSessionCubit>().state.userSession,
              Permissions.attendanceManage);
          final employees = {
            for (final row in cubit.employeeCatalog.items) row.id: row.fullName
          };
          final shifts = {for (final row in state.shifts) row.id: row.name};
          final rows = state.items
              .where((row) =>
                  (!state.onlyActive || row.isActive) &&
                  matchesListSearch(_query, [
                    row.reason,
                    row.scopeLabel,
                    row.scopeType,
                    for (final id in row.shiftIds) shifts[id],
                    for (final id in row.employeeIds) employees[id],
                  ]))
              .toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(
                state: state,
                onCreate: canManage ? () => _openForm(context, cubit) : null,
                onFilter: cubit.filterActive,
              ),
              const SizedBox(height: 12),
              InstitutionalDateRangeField(
                start: cubit.period.start,
                end: cubit.period.end,
                onChanged: (range) => cubit.setPeriod(range.start, range.end),
              ),
              const SizedBox(height: 8),
              SearchableListToolbar(
                  label: 'Motivo o destinatarios',
                  query: _query,
                  onChanged: (query) => setState(() => _query = query),
                  onRefresh: cubit.load,
                  loading: state.loading,
                  count: rows.length),
              const SizedBox(height: 12),
              _Body(
                state: state.copyWith(items: rows),
                cubit: cubit,
                canManage: canManage,
                onEdit: (item) => _openForm(context, cubit, item),
              ),
            ],
          );
        },
      );

  Future<void> _openForm(BuildContext context, MarkJustificationsCubit cubit,
      [MarkJustification? current]) async {
    final saved = await showMarkJustificationForm(
      context,
      current: current,
      shifts: cubit.state.shifts,
      previewCount: cubit.previewRecipientCount,
    );
    if (saved == null) return;
    await cubit.save(
      current: current,
      startsAt: saved.startsAt,
      endsAt: saved.endsAt,
      reason: saved.reason,
      scopeType: saved.scopeType,
      shiftIds: saved.shiftIds,
      employeeIds: saved.employeeIds,
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.state,
    required this.onCreate,
    required this.onFilter,
  });

  final MarkJustificationsState state;
  final VoidCallback? onCreate;
  final void Function(bool onlyActive) onFilter;

  @override
  Widget build(BuildContext context) {
    final title = Text(
      'Justificativos de marcación',
      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
    );
    const subtitle = Text(
      'Justifica omisiones biométricas sin alterar el registro en bruto.',
      style: TextStyle(color: UiColors.textSecondary),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [title, const SizedBox(height: 6), subtitle],
          ),
        ),
        const SizedBox(width: 16),
        Wrap(
          spacing: 10,
          children: [
            FilterChip(
              label: const Text('Solo activos'),
              selected: state.onlyActive,
              onSelected: onFilter,
            ),
            if (onCreate != null)
              FilledButton.icon(
                onPressed: state.loading ? null : onCreate,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Nuevo justificativo'),
              ),
          ],
        ),
      ],
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.state,
    required this.cubit,
    required this.canManage,
    required this.onEdit,
  });

  final MarkJustificationsState state;
  final MarkJustificationsCubit cubit;
  final bool canManage;
  final void Function(MarkJustification item) onEdit;

  @override
  Widget build(BuildContext context) {
    if (state.loading && state.items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.items.isEmpty) {
      return const EmptyState(
        title: 'Sin justificativos',
        message:
            'Registre un justificativo para cubrir omisiones de marcación.',
        icon: Icons.verified_outlined,
      );
    }
    return Column(
      children: [
        for (final item in state.items)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: UiColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: UiColors.borderLight),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.reason,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 14)),
                      Text(
                        formatInstitutionalInterval(item.startsAt, item.endsAt),
                        style: const TextStyle(
                            fontSize: 12, color: UiColors.textSecondary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                          item.recipientCount == null
                              ? item.scopeLabel
                              : '${item.scopeLabel} · ${item.recipientCount} destinatarios al guardar',
                          style: const TextStyle(
                              fontSize: 12, color: UiColors.textMuted)),
                    ],
                  ),
                ),
                if (canManage && item.isActive)
                  Wrap(
                    children: [
                      IconButton(
                        tooltip: 'Editar',
                        onPressed: () => onEdit(item),
                        icon: const Icon(Icons.edit_outlined, size: 19),
                      ),
                      IconButton(
                        tooltip: 'Anular',
                        onPressed: state.saving
                            ? null
                            : () => cubit.voidJustification(item.id),
                        icon: const Icon(Icons.cancel_outlined, size: 19),
                      ),
                      IconButton(
                        tooltip: 'Historial',
                        onPressed: () => _history(context, cubit, item),
                        icon: const Icon(Icons.history_rounded, size: 19),
                      ),
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _history(BuildContext context, MarkJustificationsCubit cubit,
      MarkJustification item) async {
    await cubit.loadHistory(item.id);
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Historial'),
        content: SizedBox(
          width: 420,
          child: state.history.isEmpty
              ? const Text('Sin cambios registrados.')
              : ListView(
                  shrinkWrap: true,
                  children: state.history
                      .map((row) => ListTile(
                            dense: true,
                            title: Text(row.action),
                            subtitle: Text(row.createdAt
                                    ?.toLocal()
                                    .toString()
                                    .substring(0, 16) ??
                                ''),
                          ))
                      .toList(),
                ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cerrar')),
        ],
      ),
    );
    cubit.clearHistory();
  }
}
