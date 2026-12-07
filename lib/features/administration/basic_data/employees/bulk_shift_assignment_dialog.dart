import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';
import 'package:rrhh_sipe_sipe/features/administration/basic_data/employees/list_employees/cubit/employees_cubit.dart';
import 'package:rrhh_sipe_sipe/features/administration/basic_data/employees/upsert_employees/helpers/employee_shift_labels.dart';
import 'package:rrhh_sipe_sipe/injection/get_it.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/app_form_dialog.dart';

Future<bool?> showBulkShiftAssignmentDialog(
  BuildContext context, {
  required EmployeesCubit listCubit,
}) =>
    showDialog<bool>(
      context: context,
      builder: (_) => _BulkShiftAssignmentDialog(listCubit: listCubit),
    );

class _BulkShiftAssignmentDialog extends StatefulWidget {
  const _BulkShiftAssignmentDialog({required this.listCubit});
  final EmployeesCubit listCubit;

  @override
  State<_BulkShiftAssignmentDialog> createState() =>
      _BulkShiftAssignmentDialogState();
}

class _BulkShiftAssignmentDialogState extends State<_BulkShiftAssignmentDialog> {
  final _search = TextEditingController();
  final _selected = <String>{};
  List<EmployeeAdmin> _rows = const [];
  List<WorkShift> _shifts = const [];
  String _shiftTarget = employeeShiftNoneValue;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final shifts = await sl<AttendanceRepository>().workShifts();
    try {
      final employees = await widget.listCubit.employeesMatchingFilters();
      if (!mounted) return;
      shifts.when(
        ok: (catalog) {
          _shifts = catalog.where((shift) => shift.active).toList();
          _rows = employees;
          _loading = false;
        },
        err: (failure) {
          _error = failure.message;
          _loading = false;
        },
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  List<EmployeeAdmin> get _filtered {
    final term = _search.text.trim().toLowerCase();
    if (term.isEmpty) return _rows;
    return _rows
        .where((row) =>
            row.fullName.toLowerCase().contains(term) ||
            (row.documentNumber ?? '').toLowerCase().contains(term))
        .toList();
  }

  WorkShift? get _targetShift {
    if (_shiftTarget == employeeShiftNoneValue) return null;
    for (final shift in _shifts) {
      if (shift.id == _shiftTarget) return shift;
    }
    return null;
  }

  int get _changingCount => _selected.where((id) {
        final row = _rows.where((item) => item.id == id).firstOrNull;
        if (row == null) return false;
        if (_shiftTarget == employeeShiftNoneValue) {
          return row.assignedShiftId != null;
        }
        return row.assignedShiftId != _shiftTarget;
      }).length;

  String get _effectiveFromLabel {
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    return DateFormat('dd/MM/yyyy').format(tomorrow);
  }

  Future<void> _confirm() async {
    if (_selected.isEmpty) {
      setState(() => _error = 'Seleccione al menos un funcionario.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmar asignación masiva'),
        content: Text(
          'Funcionarios seleccionados: ${_selected.length}\n'
          'Turno: ${_targetShift?.name ?? 'Sin turno asignado'}\n'
          'Cambiarán de turno: $_changingCount\n'
          'Entrada en vigencia: desde mañana ($_effectiveFromLabel) para quienes ya tenían turno.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirmar')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await sl<AttendanceRepository>().bulkChangeShift(
      employeeIds: _selected.toList(),
      shiftId:
          _shiftTarget == employeeShiftNoneValue ? null : _shiftTarget,
    );
    if (!mounted) return;
    result.when(
      ok: (summary) async {
        final buffer = StringBuffer(
          'Actualizados: ${summary.successCount} · Fallidos: ${summary.failedCount}',
        );
        if (summary.failed.isNotEmpty) {
          buffer.write('\n');
          for (final item in summary.failed.take(5)) {
            buffer.write('\n• ${item.employeeId}: ${item.message}');
          }
        }
        await widget.listCubit.get();
        if (!mounted) return;
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(buffer.toString())));
      },
      err: (failure) => setState(() {
        _error = failure.message;
        _saving = false;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = _filtered;
    return AppFormDialog(
      title: 'Asignar turnos',
      subtitle: 'Seleccione funcionarios y el turno a aplicar',
      maxWidth: 720,
      isLoading: _loading || _saving,
      submitLabel: 'Guardar asignación',
      onSubmit: _saving ? null : _confirm,
      child: _loading
          ? const SizedBox(
              height: 120,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _search,
                  decoration: const InputDecoration(
                    labelText: 'Buscar por nombre o CI',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 8),
                Row(children: [
                  TextButton(
                    onPressed: () => setState(() {
                      _selected
                        ..clear()
                        ..addAll(visible.map((row) => row.id));
                    }),
                    child: const Text('Seleccionar visibles'),
                  ),
                  TextButton(
                    onPressed: () => setState(_selected.clear),
                    child: const Text('Limpiar'),
                  ),
                  const Spacer(),
                  Text('${_selected.length} seleccionados',
                      style: const TextStyle(
                          fontSize: 12, color: UiColors.textSecondary)),
                ]),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _shiftTarget,
                  decoration: const InputDecoration(
                    labelText: 'Turno a asignar',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: employeeShiftNoneValue,
                      child: Text('Sin turno asignado'),
                    ),
                    for (final shift in _shifts)
                      DropdownMenuItem(
                        value: shift.id,
                        child: Text(shift.name),
                      ),
                  ],
                  onChanged:
                      _saving ? null : (v) => setState(() => _shiftTarget = v!),
                ),
                if (_targetShift != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: UiColors.primarySoft,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: UiColors.primaryMuted),
                    ),
                    child: Text(
                      employeeShiftScheduleSummary(_targetShift!),
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: UiColors.primary),
                    ),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(_error!,
                      style: const TextStyle(color: UiColors.danger)),
                ],
                const SizedBox(height: 8),
                SizedBox(
                  height: 280,
                  child: ListView.separated(
                    itemCount: visible.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final row = visible[index];
                      final current = row.assignedShiftName?.trim().isNotEmpty ==
                              true
                          ? row.assignedShiftName!
                          : 'Sin turno asignado';
                      return CheckboxListTile(
                        dense: true,
                        value: _selected.contains(row.id),
                        onChanged: _saving
                            ? null
                            : (value) => setState(() {
                                  if (value == true) {
                                    _selected.add(row.id);
                                  } else {
                                    _selected.remove(row.id);
                                  }
                                }),
                        title: Text(row.fullName,
                            style: const TextStyle(fontSize: 13)),
                        subtitle: Text(
                          'CI ${row.documentNumber ?? '—'} · Turno actual: $current',
                          style: const TextStyle(fontSize: 11),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}