import 'package:flutter/material.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/auth/permission_guard.dart';
import 'package:rrhh_sipe_sipe/core/auth/permissions.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';
import 'package:rrhh_sipe_sipe/features/app/cubit/app_session_cubit.dart';
import 'package:rrhh_sipe_sipe/features/shift_roles/shift_role_editor_page.dart';
import 'package:rrhh_sipe_sipe/injection/get_it.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/app_surface.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/empty_state.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/searchable_list_toolbar.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ShiftRolesPage extends StatelessWidget {
  const ShiftRolesPage({super.key});

  @override
  Widget build(BuildContext context) => const PermissionGuard(
        permission: Permissions.attendanceRead,
        child: _ShiftRolesCatalog(),
      );
}

class _ShiftRolesCatalog extends StatefulWidget {
  const _ShiftRolesCatalog();

  @override
  State<_ShiftRolesCatalog> createState() => _ShiftRolesCatalogState();
}

class _ShiftRolesCatalogState extends State<_ShiftRolesCatalog> {
  final _repository = sl<AttendanceRepository>();
  List<Map<String, dynamic>> _rows = const [];
  String _query = '';
  String? _status;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await _repository.shiftRoles(status: _status);
    if (!mounted) return;
    setState(() {
      _busy = false;
      result.when(
        ok: (rows) => _rows = rows,
        err: (failure) => _error = failure.message,
      );
    });
  }

  bool get _canManage => hasPermission(
      context.read<AppSessionCubit>().state.userSession, Permissions.attendanceManage);

  List<Map<String, dynamic>> get _filtered => _rows
      .where((row) =>
          matchesListSearch(_query, [row['name'], row['status'], row['valid_from']]))
      .toList();

  Future<void> _openEditor({String? campaignId}) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ShiftRoleEditorPage(campaignId: campaignId),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return AppSurface(
        child: Column(children: [
          Text(_error!, style: const TextStyle(color: UiColors.danger)),
          TextButton(onPressed: _load, child: const Text('Reintentar')),
        ]),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('Roles de turno', style: Theme.of(context).textTheme.titleLarge),
            const Spacer(),
            if (_canManage)
              FilledButton.icon(
                onPressed: _busy ? null : () => _openEditor(),
                icon: const Icon(Icons.add),
                label: const Text('Nuevo rol'),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            FilterChip(
              label: const Text('Todos'),
              selected: _status == null,
              onSelected: (_) {
                _status = null;
                _load();
              },
            ),
            for (final value in ['draft', 'published', 'cancelled'])
              FilterChip(
                label: Text(value),
                selected: _status == value,
                onSelected: (_) {
                  _status = value;
                  _load();
                },
              ),
          ],
        ),
        const SizedBox(height: 8),
        SearchableListToolbar(
          label: 'Buscar rol',
          query: _query,
          onChanged: (value) => setState(() => _query = value),
          onRefresh: _load,
          loading: _busy,
          count: _filtered.length,
        ),
        const SizedBox(height: 12),
        if (_filtered.isEmpty && !_busy)
          const EmptyState(
            title: 'Sin roles',
            message: 'No hay roles de turno en el periodo.',
          )
        else
          ..._filtered.map((row) => _RoleCard(
                row: row,
                canManage: _canManage,
                onAction: () => _load(),
                onOpen: () => _openEditor(campaignId: row['id'] as String),
                repository: _repository,
              )),
      ],
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.row,
    required this.canManage,
    required this.onAction,
    required this.onOpen,
    required this.repository,
  });

  final Map<String, dynamic> row;
  final bool canManage;
  final VoidCallback onAction;
  final VoidCallback onOpen;
  final AttendanceRepository repository;

  Future<void> _duplicateWithDates(BuildContext context) async {
    final fromCtl = TextEditingController(
      text: (row['valid_from'] as String?) ?? '',
    );
    final toCtl = TextEditingController(text: (row['valid_to'] as String?) ?? '');
    final nameCtl = TextEditingController(text: '${row['name']} (copia)');
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Duplicar planificación'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtl, decoration: const InputDecoration(labelText: 'Nombre')),
            TextField(controller: fromCtl, decoration: const InputDecoration(labelText: 'Vigencia desde')),
            TextField(controller: toCtl, decoration: const InputDecoration(labelText: 'Vigencia hasta')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Duplicar')),
        ],
      ),
    );
    if (saved != true || !context.mounted) return;
    final result = await repository.duplicateShiftRole(
      row['id'] as String,
      options: {
        'name': nameCtl.text.trim(),
        'valid_from': fromCtl.text.trim(),
        'valid_to': toCtl.text.trim(),
      },
    );
    if (!context.mounted) return;
    result.when(
      ok: (_) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Rol duplicado como borrador')),
        );
        onAction();
      },
      err: (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message), backgroundColor: UiColors.danger),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final id = row['id'] as String;
    final status = row['status'] as String? ?? '';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        title: Text(row['name'] as String? ?? ''),
        subtitle: Text(
          '${row['valid_from']} — ${row['valid_to']} · '
          '${row['slot_count']} turnos · ${row['member_count']} funcionarios · $status',
        ),
        trailing: canManage
            ? PopupMenuButton<String>(
                onSelected: (action) async {
                  if (action == 'duplicate') {
                    await _duplicateWithDates(context);
                    return;
                  }
                  final result = switch (action) {
                    'publish' => await repository.publishShiftRole(id),
                    'cancel' => await repository.cancelShiftRole(id),
                    _ => null,
                  };
                  if (result == null || !context.mounted) return;
                  result.when(
                    ok: (_) => onAction(),
                    err: (failure) => ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(failure.message)),
                    ),
                  );
                },
                itemBuilder: (context) => [
                  if (status == 'draft')
                    const PopupMenuItem(value: 'publish', child: Text('Publicar')),
                  const PopupMenuItem(value: 'duplicate', child: Text('Duplicar semana')),
                  if (status == 'published')
                    const PopupMenuItem(value: 'cancel', child: Text('Anular')),
                ],
              )
            : null,
        onTap: onOpen,
      ),
    );
  }
}