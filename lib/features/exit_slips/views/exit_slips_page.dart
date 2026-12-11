import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:rrhh_sipe_sipe/core/auth/permission_guard.dart';
import 'package:rrhh_sipe_sipe/core/auth/permissions.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';
import 'package:rrhh_sipe_sipe/features/app/cubit/app_session_cubit.dart';
import 'package:rrhh_sipe_sipe/features/attendance/widgets/exit_slip_sheets.dart';
import 'package:rrhh_sipe_sipe/features/exit_slips/cubit/exit_slips_cubit.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/empty_state.dart';

class ExitSlipsPage extends StatelessWidget {
  const ExitSlipsPage({super.key});

  @override
  Widget build(BuildContext context) => const PermissionGuard(
        permission: Permissions.attendanceRead,
        child: _ExitSlipsCatalog(),
      );
}

class _ExitSlipsCatalog extends StatefulWidget {
  const _ExitSlipsCatalog();

  @override
  State<_ExitSlipsCatalog> createState() => _ExitSlipsCatalogState();
}

class _ExitSlipsCatalogState extends State<_ExitSlipsCatalog> {
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ExitSlipsCubit>().initialize();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<ExitSlipsCubit, ExitSlipsState>(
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
            context.read<ExitSlipsCubit>().clearNotice();
          }
        },
        builder: (context, state) {
          final cubit = context.read<ExitSlipsCubit>();
          final canManage = hasPermission(
              context.watch<AppSessionCubit>().state.userSession,
              Permissions.attendanceManage);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(
                state: state,
                search: _search,
                onRefresh: cubit.load,
                onSearch: () => cubit.setFilters(search: _search.text.trim()),
                onCreate: canManage
                    ? () async {
                        final saved = await showAddExitSlipSheetDialog(
                          context,
                          adminMode: true,
                        );
                        if (saved == true) cubit.load();
                      }
                    : null,
                onFilterChanged: cubit.setFilters,
              ),
              const SizedBox(height: 18),
              _Body(state: state, cubit: cubit, canManage: canManage),
            ],
          );
        },
      );
}

class _Header extends StatelessWidget {
  const _Header({
    required this.state,
    required this.search,
    required this.onSearch,
    required this.onRefresh,
    required this.onCreate,
    required this.onFilterChanged,
  });

  final ExitSlipsState state;
  final TextEditingController search;
  final VoidCallback onSearch;
  final VoidCallback onRefresh;
  final VoidCallback? onCreate;
  final void Function({
    String? search,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? reasonCode,
    String? contractType,
    bool? includeVoided,
  }) onFilterChanged;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 900;
    final title = Text(
      'Hojas de salida',
      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
    );
    const subtitle = Text(
      'Registro institucional de papeletas y permisos de salida.',
      style: TextStyle(color: UiColors.textSecondary),
    );
    final actions = [
      SizedBox(
        width: compact ? double.infinity : 240,
        child: TextField(
          controller: search,
          decoration: InputDecoration(
            isDense: true,
            hintText: 'Funcionario, CI o motivo',
            prefixIcon: const Icon(Icons.search, size: 18),
            suffixIcon: IconButton(
              onPressed: onSearch,
              icon: const Icon(Icons.search, size: 18),
            ),
            border: const OutlineInputBorder(),
          ),
          onSubmitted: (_) => onSearch(),
        ),
      ),
      IconButton(
          tooltip: 'Actualizar papeletas',
          onPressed: state.loading ? null : onRefresh,
          icon: const Icon(Icons.refresh)),
      FilterChip(
        label: const Text('Incluir anuladas'),
        selected: state.includeVoided,
        onSelected: (value) => onFilterChanged(includeVoided: value),
      ),
      if (onCreate != null)
        FilledButton.icon(
          onPressed: state.loading ? null : onCreate,
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Nueva papeleta'),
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
          ),
        ),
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
    required this.canManage,
  });

  final ExitSlipsState state;
  final ExitSlipsCubit cubit;
  final bool canManage;

  @override
  Widget build(BuildContext context) {
    if (state.loading && state.items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.items.isEmpty) {
      return const EmptyState(
        title: 'Sin papeletas',
        message: 'No hay hojas de salida que coincidan con los filtros.',
        icon: Icons.receipt_long_outlined,
      );
    }
    final fmt = DateFormat('dd/MM/yyyy HH:mm');
    return Column(
      children: [
        for (final slip in state.items)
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
                      Text(
                        slip.employeeName ?? slip.employeeId,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                      if (slip.employeeCi != null)
                        Text('CI ${slip.employeeCi}',
                            style: const TextStyle(
                                fontSize: 12, color: UiColors.textSecondary)),
                      const SizedBox(height: 6),
                      Text(slip.reason,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(
                        '${fmt.format(slip.authorizedFrom)} → ${fmt.format(slip.authorizedTo)}',
                        style: const TextStyle(
                            fontSize: 12, color: UiColors.textSecondary),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        children: [
                          _Tag(
                            label: slip.isActive ? 'Activa' : 'Anulada',
                            color: slip.isActive
                                ? UiColors.success
                                : UiColors.textMuted,
                          ),
                          if (slip.contractType != null)
                            _Tag(
                                label: slip.contractType!,
                                color: UiColors.info),
                        ],
                      ),
                    ],
                  ),
                ),
                if (canManage && slip.isActive)
                  Wrap(
                    spacing: 4,
                    children: [
                      IconButton(
                        tooltip: 'Editar',
                        onPressed: () async {
                          final saved = await showAddExitSlipSheetDialog(
                            context,
                            adminMode: true,
                            adminExisting: slip,
                          );
                          if (saved == true) cubit.load();
                        },
                        icon: const Icon(Icons.edit_outlined, size: 19),
                      ),
                      IconButton(
                        tooltip: 'Anular',
                        onPressed:
                            state.saving ? null : () => cubit.voidSlip(slip.id),
                        icon: const Icon(Icons.cancel_outlined, size: 19),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Text('${state.total} registros',
                style: const TextStyle(color: UiColors.textSecondary)),
            const Spacer(),
            IconButton(
              onPressed: state.page <= 1 || state.loading
                  ? null
                  : () => cubit.load(page: state.page - 1),
              icon: const Icon(Icons.chevron_left),
            ),
            Text('Página ${state.page} / ${state.totalPages}'),
            IconButton(
              onPressed: state.page >= state.totalPages || state.loading
                  ? null
                  : () => cubit.load(page: state.page + 1),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ],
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
        child: Text(label,
            style: TextStyle(
                fontSize: 11, fontWeight: FontWeight.w700, color: color)),
      );
}
