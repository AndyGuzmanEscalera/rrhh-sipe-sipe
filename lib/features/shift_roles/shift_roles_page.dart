import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/auth/permission_guard.dart';
import 'package:rrhh_sipe_sipe/core/auth/permissions.dart';
import 'package:rrhh_sipe_sipe/core/l10n/rrhh_format.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';
import 'package:rrhh_sipe_sipe/features/app/cubit/app_session_cubit.dart';
import 'package:rrhh_sipe_sipe/features/shift_roles/shift_role_editor_dialog.dart';
import 'package:rrhh_sipe_sipe/features/shift_roles/shift_role_status_chip.dart';
import 'package:rrhh_sipe_sipe/injection/get_it.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/app_surface.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/empty_state.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/searchable_list_toolbar.dart';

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
      .where((row) => matchesListSearch(
            _query,
            [
              row['name'],
              RrhhFormat.estadoRolTurno(row['status'] as String?),
              row['valid_from'],
            ],
          ))
      .toList();

  Future<void> _openEditor({String? campaignId, bool amendPublished = false}) async {
    final saved = await showShiftRoleEditorDialog(
      context,
      campaignId: campaignId,
      amendPublished: amendPublished,
    );
    if (!mounted) return;
    await _load();
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            amendPublished
                ? 'La modificación del rol publicado se aplicó correctamente.'
                : 'El rol se guardó o publicó correctamente.',
          ),
        ),
      );
    }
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Roles de turno', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 4),
                  Text(
                    'Organice los horarios especiales de los funcionarios durante un periodo determinado.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: UiColors.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            if (_canManage)
              FilledButton.icon(
                onPressed: _busy ? null : () => _openEditor(),
                icon: const Icon(Icons.add),
                label: const Text('Nuevo rol'),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          children: [
            FilterChip(
              label: const Text('Todos'),
              selected: _status == null,
              onSelected: (_) {
                setState(() => _status = null);
                _load();
              },
            ),
            FilterChip(
              label: const Text('Borradores'),
              selected: _status == 'draft',
              onSelected: (_) {
                setState(() => _status = 'draft');
                _load();
              },
            ),
            FilterChip(
              label: const Text('Publicados'),
              selected: _status == 'published',
              onSelected: (_) {
                setState(() => _status = 'published');
                _load();
              },
            ),
            FilterChip(
              label: const Text('Anulados'),
              selected: _status == 'cancelled',
              onSelected: (_) {
                setState(() => _status = 'cancelled');
                _load();
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        SearchableListToolbar(
          label: 'Buscar por nombre',
          query: _query,
          onChanged: (value) => setState(() => _query = value),
          onRefresh: _load,
          loading: _busy,
          count: _filtered.length,
        ),
        const SizedBox(height: 12),
        if (_busy && _filtered.isEmpty)
          const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
        else if (_filtered.isEmpty)
          const EmptyState(
            title: 'Sin roles de turno',
            message: 'Cree un nuevo rol o cambie los filtros de búsqueda.',
          )
        else
          ..._filtered.map((row) => _RoleCard(
                row: row,
                canManage: _canManage,
                onAction: _load,
                onOpen: () => _openEditor(campaignId: row['id'] as String),
                onAmendPublished: () => _openEditor(
                  campaignId: row['id'] as String,
                  amendPublished: true,
                ),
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
    required this.onAmendPublished,
    required this.repository,
  });

  final Map<String, dynamic> row;
  final bool canManage;
  final VoidCallback onAction;
  final VoidCallback onOpen;
  final VoidCallback onAmendPublished;
  final AttendanceRepository repository;

  Future<void> _duplicateWithDates(BuildContext context) async {
    final fromCtl = TextEditingController(text: row['valid_from'] as String? ?? '');
    final toCtl = TextEditingController(text: row['valid_to'] as String? ?? '');
    final nameCtl = TextEditingController(text: '${row['name']} (copia)');
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Duplicar rol'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtl,
              decoration: const InputDecoration(labelText: 'Nombre del rol'),
            ),
            TextField(
              controller: fromCtl,
              decoration: InputDecoration(
                labelText: 'Fecha de inicio',
                helperText: row['valid_from'] != null
                    ? 'Actual: ${RrhhFormat.fechaDesdeIso(row['valid_from'] as String?)}'
                    : null,
              ),
            ),
            TextField(
              controller: toCtl,
              decoration: InputDecoration(
                labelText: 'Fecha de finalización',
                helperText: row['valid_to'] != null
                    ? 'Actual: ${RrhhFormat.fechaDesdeIso(row['valid_to'] as String?)}'
                    : null,
              ),
            ),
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

  Future<void> _confirmPublish(BuildContext context, String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Publicar rol'),
        content: const Text(
          'El rol aplicará horarios especiales en asistencia según la planificación. ¿Desea publicar?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Publicar')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final result = await repository.publishShiftRole(id);
    if (!context.mounted) return;
    result.when(
      ok: (_) => onAction(),
      err: (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      ),
    );
  }

  Future<void> _confirmCancel(BuildContext context, String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Anular rol'),
        content: const Text('El rol dejará de aplicarse en asistencia. ¿Continuar?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Anular')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final result = await repository.cancelShiftRole(id);
    if (!context.mounted) return;
    result.when(
      ok: (_) => onAction(),
      err: (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final id = row['id'] as String;
    final status = row['status'] as String? ?? '';
    final slotCount = row['slot_count'] as int? ?? 0;
    final memberCount = row['member_count'] as int? ?? 0;
    final unitName = row['organizational_unit_name'] as String?;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row['name'] as String? ?? 'Sin nombre',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Periodo: ${RrhhFormat.periodoDesdeIso(row['valid_from'] as String?, row['valid_to'] as String?)}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    if (unitName != null && unitName.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text('Unidad: $unitName', style: Theme.of(context).textTheme.bodyMedium),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      '${RrhhFormat.plural(slotCount, 'horario', 'horarios')} · '
                      '${RrhhFormat.plural(memberCount, 'funcionario', 'funcionarios')}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: UiColors.textSecondary),
                    ),
                    const SizedBox(height: 8),
                    ShiftRoleStatusChip(statusCode: status),
                  ],
                ),
              ),
              Column(
                children: [
                  TextButton(onPressed: onOpen, child: const Text('Ver detalle')),
                  if (canManage)
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert),
                      onSelected: (action) async {
                        switch (action) {
                          case 'edit':
                            onOpen();
                          case 'publish':
                            await _confirmPublish(context, id);
                          case 'cancel':
                            await _confirmCancel(context, id);
                          case 'duplicate':
                            await _duplicateWithDates(context);
                          case 'amend':
                            onAmendPublished();
                        }
                      },
                      itemBuilder: (context) => [
                        if (status == 'draft') ...[
                          const PopupMenuItem(value: 'edit', child: Text('Editar')),
                          const PopupMenuItem(value: 'publish', child: Text('Publicar')),
                        ],
                        const PopupMenuItem(value: 'duplicate', child: Text('Duplicar')),
                        if (status == 'published') ...[
                          const PopupMenuItem(
                            value: 'amend',
                            child: Text('Modificar rol publicado'),
                          ),
                          const PopupMenuItem(value: 'cancel', child: Text('Anular rol')),
                        ],
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}