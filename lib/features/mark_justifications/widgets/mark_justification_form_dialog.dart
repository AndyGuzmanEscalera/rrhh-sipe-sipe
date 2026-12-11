import 'package:flutter/material.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/datetime/institutional_clock.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';
import 'package:rrhh_sipe_sipe/injection/get_it.dart';
import 'package:rrhh_sipe_sipe/shared/employees/employee_directory_service.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/employee_directory_field.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/pickers/institutional_datetime.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/pickers/institutional_datetime_interval_section.dart';

class MarkJustificationFormData {
  const MarkJustificationFormData({
    required this.startsAt,
    required this.endsAt,
    required this.reason,
    required this.scopeType,
    required this.shiftIds,
    required this.employeeIds,
  });

  final DateTime startsAt;
  final DateTime endsAt;
  final String reason;
  final String scopeType;
  final List<String> shiftIds;
  final List<String> employeeIds;
}

Future<MarkJustificationFormData?> showMarkJustificationForm(
  BuildContext context, {
  MarkJustification? current,
  required List<WorkShift> shifts,
  required Future<int?> Function({
    required String scopeType,
    List<String> shiftIds,
    List<String> employeeIds,
  }) previewCount,
}) =>
    showDialog<MarkJustificationFormData>(
      context: context,
      builder: (_) => MarkJustificationFormDialog(
        current: current,
        shifts: shifts,
        previewCount: previewCount,
      ),
    );

class MarkJustificationFormDialog extends StatefulWidget {
  const MarkJustificationFormDialog({
    super.key,
    this.current,
    required this.shifts,
    required this.previewCount,
  });

  final MarkJustification? current;
  final List<WorkShift> shifts;
  final Future<int?> Function({
    required String scopeType,
    List<String> shiftIds,
    List<String> employeeIds,
  }) previewCount;

  @override
  State<MarkJustificationFormDialog> createState() =>
      _MarkJustificationFormDialogState();
}

class _MarkJustificationFormDialogState
    extends State<MarkJustificationFormDialog> {
  final _form = GlobalKey<FormState>();
  final _reason = TextEditingController();
  late DateTime _start;
  late DateTime _end;
  late InstitutionalIntervalMode _intervalMode;
  String _scope = 'all_active';
  final _shiftIds = <String>{};
  final _employeeIds = <String>{};
  final _employeeLabels = <String, String>{};
  int? _preview;
  var _previewing = false;
  int _previewRequest = 0;

  @override
  void initState() {
    super.initState();
    final current = widget.current;
    final today = InstitutionalClock.today();
    _start =
        current?.startsAt ?? DateTime(today.year, today.month, today.day, 8);
    _end = current?.endsAt ?? DateTime(today.year, today.month, today.day, 18);
    _intervalMode = isInstitutionalFullDay(_start, _end)
        ? InstitutionalIntervalMode.fullDay
        : InstitutionalIntervalMode.specific;
    _scope = current?.scopeType ?? 'all_active';
    _reason.text = current?.reason ?? '';
    _shiftIds.addAll(current?.shiftIds ?? const []);
    _employeeIds.addAll(current?.employeeIds ?? const []);
    _resolveEmployeeLabels();
    sl<EmployeeDirectoryService>().ensureLoaded(sl<AttendanceRepository>());
    _refreshPreview();
  }

  void _resolveEmployeeLabels() {
    final catalog = sl<EmployeeDirectoryService>().catalog.items;
    for (final id in _employeeIds) {
      final match = catalog.where((row) => row.id == id);
      if (match.isNotEmpty) {
        _employeeLabels[id] = match.first.fullName;
      } else {
        _employeeLabels.putIfAbsent(id, () => 'Funcionario ($id)');
      }
    }
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _refreshPreview() async {
    final request = ++_previewRequest;
    setState(() => _previewing = true);
    final count = await widget.previewCount(
      scopeType: _scope,
      shiftIds: _shiftIds.toList(),
      employeeIds: _employeeIds.toList(),
    );
    if (!mounted || request != _previewRequest) return;
    setState(() {
      _preview = count;
      _previewing = false;
    });
  }

  Future<void> _pickEmployee() async {
    EmployeeAdmin? selected;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Agregar funcionario'),
        content: SizedBox(
          width: 420,
          child: EmployeeDirectoryField(
            onSelected: (value) => selected = value,
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Agregar'),
          ),
        ],
      ),
    );
    if (selected == null) return;
    setState(() {
      _employeeIds.add(selected!.id);
      _employeeLabels[selected!.id] = selected!.fullName;
    });
    _refreshPreview();
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    if (!_end.isAfter(_start)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('La fecha y hora final debe ser posterior al inicio.'),
      ));
      return;
    }
    if (_scope == 'shifts' && _shiftIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Seleccione al menos un turno.'),
      ));
      return;
    }
    if (_scope == 'employees' && _employeeIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Seleccione al menos un funcionario.'),
      ));
      return;
    }
    Navigator.pop(
      context,
      MarkJustificationFormData(
        startsAt: _start,
        endsAt: _end,
        reason: _reason.text.trim(),
        scopeType: _scope,
        shiftIds: _shiftIds.toList(),
        employeeIds: _employeeIds.toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.current == null
          ? 'Nuevo justificativo'
          : 'Editar justificativo'),
      scrollable: true,
      content: SizedBox(
        width: 520,
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InstitutionalDateTimeIntervalSection(
                mode: _intervalMode,
                onModeChanged: (mode) => setState(() => _intervalMode = mode),
                start: _start,
                end: _end,
                onIntervalChanged: (start, end) {
                  setState(() {
                    _start = start;
                    _end = end;
                  });
                  _refreshPreview();
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _reason,
                decoration: const InputDecoration(
                  labelText: 'Motivo',
                  border: OutlineInputBorder(),
                ),
                maxLength: 500,
                validator: (value) => (value ?? '').trim().isEmpty
                    ? 'El motivo es obligatorio.'
                    : null,
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: _scope,
                decoration: const InputDecoration(
                    labelText: 'Ámbito', border: OutlineInputBorder()),
                items: const [
                  DropdownMenuItem(
                      value: 'all_active',
                      child: Text('Todos los funcionarios activos')),
                  DropdownMenuItem(value: 'shifts', child: Text('Por turnos')),
                  DropdownMenuItem(
                      value: 'employees', child: Text('Por funcionarios')),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _scope = value);
                  _refreshPreview();
                },
              ),
              if (_scope == 'shifts') ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final shift in widget.shifts)
                      FilterChip(
                        label: Text(shift.name),
                        selected: _shiftIds.contains(shift.id),
                        onSelected: (selected) {
                          setState(() {
                            if (selected) {
                              _shiftIds.add(shift.id);
                            } else {
                              _shiftIds.remove(shift.id);
                            }
                          });
                          _refreshPreview();
                        },
                      ),
                  ],
                ),
              ],
              if (_scope == 'employees') ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final id in _employeeIds)
                      Chip(
                        label: Text(_employeeLabels[id] ?? id),
                        onDeleted: () {
                          setState(() => _employeeIds.remove(id));
                          _refreshPreview();
                        },
                      ),
                    ActionChip(
                      avatar: const Icon(Icons.person_add_outlined, size: 18),
                      label: const Text('Agregar'),
                      onPressed: _pickEmployee,
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: UiColors.primarySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: _previewing
                    ? const Text('Calculando destinatarios…')
                    : Text(
                        _preview == null
                            ? 'No se pudo consultar el directorio para estimar los destinatarios.'
                            : 'Funcionarios alcanzados (estimación): $_preview',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar')),
        FilledButton(onPressed: _submit, child: const Text('Guardar')),
      ],
    );
  }
}
