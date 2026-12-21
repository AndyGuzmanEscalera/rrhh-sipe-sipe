import 'package:flutter/material.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/auth/permission_guard.dart';
import 'package:rrhh_sipe_sipe/core/auth/permissions.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';
import 'package:rrhh_sipe_sipe/features/app/cubit/app_session_cubit.dart';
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
                onPressed: _busy ? null : () => _openEditor(context),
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
                repository: _repository,
              )),
      ],
    );
  }

  Future<void> _openEditor(BuildContext context) async {
    final shifts = (await _repository.workShifts()).when(
      ok: (items) => items,
      err: (_) => <WorkShift>[],
    );
    if (shifts.isEmpty || !context.mounted) return;
    final name = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nuevo rol de turno'),
        content: TextField(controller: name, decoration: const InputDecoration(labelText: 'Nombre')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(context, name.text.trim().isNotEmpty),
            child: const Text('Guardar borrador'),
          ),
        ],
      ),
    );
    if (saved != true || !context.mounted) return;
    final today = DateTime.now();
    final from = DateTime(today.year, today.month, today.day);
    final to = from.add(const Duration(days: 13));
    final payload = {
      'name': name.text.trim(),
      'valid_from': from.toIso8601String().split('T').first,
      'valid_to': to.toIso8601String().split('T').first,
      'slots': [
        {
          'work_shift_id': shifts.first.id,
          'label': 'Turno 1',
          'working_weekdays': 62,
          'rest_weekdays': 65,
          'members': [],
        }
      ],
    };
    final result = await _repository.saveShiftRole(payload);
  if (!context.mounted) return;
    result.when(
      ok: (_) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Rol guardado como borrador')),
        );
        _load();
      },
      err: (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message), backgroundColor: UiColors.danger),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.row,
    required this.canManage,
    required this.onAction,
    required this.repository,
  });

  final Map<String, dynamic> row;
  final bool canManage;
  final VoidCallback onAction;
  final AttendanceRepository repository;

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
                  final result = switch (action) {
                    'publish' => await repository.publishShiftRole(id),
                    'duplicate' => await repository.duplicateShiftRole(id),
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
                  const PopupMenuItem(value: 'duplicate', child: Text('Duplicar')),
                  if (status == 'published')
                    const PopupMenuItem(value: 'cancel', child: Text('Anular')),
                ],
              )
            : null,
        onTap: () async {
          final detail = await repository.shiftRoleDetail(id);
          if (!context.mounted) return;
          detail.when(
            ok: (data) => showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                title: Text(data['name'] as String? ?? 'Rol'),
                content: SingleChildScrollView(
                  child: Text(
                    'Estado: ${data['status']}\n'
                    'Turnos: ${(data['slots'] as List?)?.length ?? 0}',
                  ),
                ),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
                ],
              ),
            ),
            err: (failure) => ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(failure.message)),
            ),
          );
        },
      ),
    );
  }
}