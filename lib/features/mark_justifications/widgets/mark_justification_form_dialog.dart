import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/employee_directory_field.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/pickers/institutional_single_date_picker.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/pickers/institutional_time_picker.dart';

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

class _MarkJustificationFormDialogState extends State<MarkJustificationFormDialog> {
  final _form = GlobalKey<FormState>();
  final _reason = TextEditingController();
  late DateTime _start;
  late DateTime _end;
  String _scope = 'all_active';
  final _shiftIds = <String>{};
  final _employeeIds = <String>{};
  final _employeeLabels = <String, String>{};
  int? _preview;
  var _previewing = false;
  final _startDateKey = GlobalKey();
  final _endDateKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    final current = widget.current;
    final now = DateTime.now();
    _start = current?.startsAt ?? DateTime(now.year, now.month, now.day, 8);
    _end = current?.endsAt ?? DateTime(now.year, now.month, now.day, 18);
    _scope = current?.scopeType ?? 'all_active';
    _reason.text = current?.reason ?? '';
    _shiftIds.addAll(current?.shiftIds ?? const []);
    _employeeIds.addAll(current?.employeeIds ?? const []);
    _refreshPreview();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _refreshPreview() async {
    setState(() => _previewing = true);
    final count = await widget.previewCount(
      scopeType: _scope,
      shiftIds: _shiftIds.toList(),
      employeeIds: _employeeIds.toList(),
    );
    if (!mounted) return;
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
    final fmt = DateFormat('dd/MM/yyyy HH:mm');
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
              ListTile(
                key: _startDateKey,
                contentPadding: EdgeInsets.zero,
                title: const Text('Desde'),
                subtitle: Text(fmt.format(_start)),
                trailing: const Icon(Icons.calendar_today_outlined, size: 18),
                onTap: () async {
                  final dateResult = await showInstitutionalSingleDatePicker(
                    context: context,
                    anchorKey: _startDateKey,
                    initialDate: _start,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                    title: 'Fecha inicial',
                  );
                  if (dateResult == null ||
                      dateResult.cleared ||
                      dateResult.date == null) {
                    return;
                  }
                  if (!context.mounted) return;
                  final time = await showInstitutionalTimePicker(
                    context: context,
                    initialValue:
                        '${_start.hour.toString().padLeft(2, '0')}:${_start.minute.toString().padLeft(2, '0')}',
                    title: 'Hora inicial',
                  );
                  if (time == null) return;
                  final parts = time.split(':');
                  final date = dateResult.date!;
                  setState(() => _start = DateTime(date.year, date.month,
                      date.day, int.parse(parts[0]), int.parse(parts[1])));
                  _refreshPreview();
                },
              ),
              ListTile(
                key: _endDateKey,
                contentPadding: EdgeInsets.zero,
                title: const Text('Hasta'),
                subtitle: Text(fmt.format(_end)),
                trailing: const Icon(Icons.calendar_today_outlined, size: 18),
                onTap: () async {
                  final dateResult = await showInstitutionalSingleDatePicker(
                    context: context,
                    anchorKey: _endDateKey,
                    initialDate: _end,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                    title: 'Fecha final',
                  );
                  if (dateResult == null ||
                      dateResult.cleared ||
                      dateResult.date == null) {
                    return;
                  }
                  if (!context.mounted) return;
                  final time = await showInstitutionalTimePicker(
                    context: context,
                    initialValue:
                        '${_end.hour.toString().padLeft(2, '0')}:${_end.minute.toString().padLeft(2, '0')}',
                    title: 'Hora final',
                  );
                  if (time == null) return;
                  final parts = time.split(':');
                  final date = dateResult.date!;
                  setState(() => _end = DateTime(date.year, date.month,
                      date.day, int.parse(parts[0]), int.parse(parts[1])));
                  _refreshPreview();
                },
              ),
              TextFormField(
                controller: _reason,
                decoration: const InputDecoration(
                  labelText: 'Motivo',
                  border: OutlineInputBorder(),
                ),
                maxLength: 500,
                validator: (value) =>
                    (value ?? '').trim().isEmpty ? 'El motivo es obligatorio.' : null,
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
                        'Funcionarios alcanzados: ${_preview ?? '—'}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: _submit, child: const Text('Guardar')),
      ],
    );
  }
}