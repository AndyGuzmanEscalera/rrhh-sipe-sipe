import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';
import 'package:rrhh_sipe_sipe/injection/get_it.dart';
import 'package:rrhh_sipe_sipe/shared/employees/employee_directory_service.dart';

import '../../../shared/widgets/employee_directory_field.dart';
import '../../../shared/widgets/pickers/institutional_single_date_picker.dart';
import '../../../shared/widgets/pickers/institutional_time_picker.dart';
import '../models/exit_slip_reasons.dart';

Future<bool?> showAddExitSlipSheetDialog(
  BuildContext context, {
  AttendanceEmployee? employee,
  ServerExitAuthorization? existing,
  AdminExitSlip? adminExisting,
  bool adminMode = false,
}) =>
    showDialog<bool>(
      context: context,
      builder: (_) => _ExitSlipFormDialog(
        employee: employee ??
            (adminExisting == null
                ? null
                : AttendanceEmployee.fromJson({
                    'id': adminExisting.employeeId,
                    'full_name':
                        adminExisting.employeeName ?? adminExisting.employeeId,
                    'document_number': adminExisting.employeeCi,
                    'contract_type_name': adminExisting.contractType,
                    'is_active': true,
                  })),
        existing: existing ??
            (adminExisting == null
                ? null
                : ServerExitAuthorization.fromJson({
                    'id': adminExisting.id,
                    'authorized_from':
                        adminExisting.authorizedFrom.toIso8601String(),
                    'authorized_to':
                        adminExisting.authorizedTo.toIso8601String(),
                    'reason': adminExisting.reason,
                    'reason_code': adminExisting.reasonCode,
                    'modality': adminExisting.modality,
                    'detail': adminExisting.detail,
                    'sheet_number': adminExisting.sheetNumber,
                    'is_active': adminExisting.isActive,
                    'observation': adminExisting.observation,
                  })),
        adminMode: adminMode,
        adminAuthorizationId: adminExisting?.id,
        adminEmployeeId: adminExisting?.employeeId,
        adminExisting: adminExisting,
      ),
    );

Future<bool?> showExitSlipHistoryDialog(
  BuildContext context, {
  required String employeeId,
  required AttendanceEmployee employee,
}) =>
    showDialog<bool>(
      context: context,
      builder: (_) =>
          _ExitSlipHistoryDialog(employeeId: employeeId, employee: employee),
    );

class _ExitSlipFormDialog extends StatefulWidget {
  const _ExitSlipFormDialog({
    this.employee,
    this.existing,
    this.adminMode = false,
    this.adminAuthorizationId,
    this.adminEmployeeId,
    this.adminExisting,
  });
  final AttendanceEmployee? employee;
  final ServerExitAuthorization? existing;
  final bool adminMode;
  final String? adminAuthorizationId;
  final String? adminEmployeeId;
  final AdminExitSlip? adminExisting;

  @override
  State<_ExitSlipFormDialog> createState() => _ExitSlipFormDialogState();
}

class _ExitSlipFormDialogState extends State<_ExitSlipFormDialog> {
  final _form = GlobalKey<FormState>();
  final _detail = TextEditingController();
  AttendanceEmployee? _employee;
  late DateTime _startDate;
  late DateTime _endDate;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  String _reasonCode = exitSlipReasons.first.code;
  String _modality = 'hours';
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _employee = widget.employee;
    final existing = widget.existing;
    final now = DateTime.now();
    _startDate =
        existing?.authorizedFrom ?? DateTime(now.year, now.month, now.day);
    _endDate = existing?.authorizedTo ?? _startDate;
    _startTime = TimeOfDay.fromDateTime(
        existing?.authorizedFrom ?? _startDate.add(const Duration(hours: 9)));
    _endTime = TimeOfDay.fromDateTime(
        existing?.authorizedTo ?? _startDate.add(const Duration(hours: 17)));
    _reasonCode = existing?.reasonCode ?? exitSlipReasons.first.code;
    _modality = existing?.modality ?? 'hours';
    _detail.text = existing?.detail ?? '';
  }

  @override
  void dispose() {
    _detail.dispose();
    super.dispose();
  }

  DateTime _combine(DateTime date, TimeOfDay time) =>
      DateTime(date.year, date.month, date.day, time.hour, time.minute);

  DateTime get _from => _combine(_startDate, _startTime);

  DateTime get _to {
    var end = _combine(_endDate, _endTime);
    if (!end.isAfter(_from)) {
      if (_modality == 'days') {
        end = end.add(const Duration(days: 1));
      } else if (_endDate == _startDate) {
        end = end.add(const Duration(days: 1));
      }
    }
    return end;
  }

  final _startDateKey = GlobalKey();
  final _endDateKey = GlobalKey();

  Future<void> _pickDate(bool start) async {
    final initial = start ? _startDate : _endDate;
    final key = start ? _startDateKey : _endDateKey;
    final result = await showInstitutionalSingleDatePicker(
      context: context,
      anchorKey: key,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      title: start ? 'Fecha inicial' : 'Fecha final',
    );
    if (result == null || result.cleared || result.date == null || !mounted) {
      return;
    }
    final value = result.date!;
    setState(() {
      if (start) {
        _startDate = value;
        if (_endDate.isBefore(_startDate)) _endDate = value;
      } else {
        _endDate = value;
      }
    });
  }

  Future<void> _pickTime(bool start) async {
    final initial = start ? _startTime : _endTime;
    final text =
        '${initial.hour.toString().padLeft(2, '0')}:${initial.minute.toString().padLeft(2, '0')}';
    final picked = await showInstitutionalTimePicker(
      context: context,
      initialValue: text,
      title: start ? 'Hora inicial' : 'Hora final',
    );
    if (picked == null || !mounted) return;
    final parts = picked.split(':');
    setState(() {
      final time =
          TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
      if (start) {
        _startTime = time;
      } else {
        _endTime = time;
      }
    });
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final employee = _employee;
    if (employee == null) {
      setState(() => _error = 'Seleccione un funcionario.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final repo = sl<AttendanceRepository>();
    final result = widget.adminMode
        ? await repo.saveAdminExitSlip(
            employeeId: employee.id,
            authorizedFrom: _from,
            authorizedTo: _to,
            reasonCode: _reasonCode,
            modality: _modality,
            detail: _detail.text.trim(),
            authorizationId: widget.adminAuthorizationId ?? widget.existing?.id,
          )
        : await repo.saveExitSlip(
            employee.id,
            authorizedFrom: _from,
            authorizedTo: _to,
            reasonCode: _reasonCode,
            modality: _modality,
            detail: _detail.text.trim(),
            authorizationId: widget.existing?.id,
          );
    if (!mounted) return;
    result.when(
      ok: (_) => Navigator.pop(context, true),
      err: (failure) => setState(() {
        _error = failure.message;
        _saving = false;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reason = exitSlipReasonByCode(_reasonCode);
    final showTimes = _modality == 'hours';
    final duration = formatExitSlipDuration(_from, _to);
    return AlertDialog(
      title: Text(widget.existing == null
          ? 'Agregar hoja de salida'
          : 'Editar hoja de salida'),
      scrollable: true,
      content: SizedBox(
        width: 520,
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.adminMode && widget.adminEmployeeId == null)
                EmployeeDirectoryField(
                  enabled: !_saving,
                  includeEmployees: widget.adminExisting == null
                      ? const []
                      : [employeeAdminFromExitSlip(widget.adminExisting!)],
                  onSelected: (value) => setState(() {
                    _employee = value == null
                        ? null
                        : attendanceEmployeeFromAdmin(value);
                  }),
                )
              else if (_employee != null) ...[
                Text(_employee!.name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 14)),
                if (_employee!.document?.isNotEmpty == true)
                  Text('CI ${_employee!.document}',
                      style: const TextStyle(
                          fontSize: 12, color: UiColors.textSecondary)),
                if (widget.adminExisting != null &&
                    !sl<EmployeeDirectoryService>()
                        .catalog
                        .items
                        .any((row) => row.id == _employee!.id))
                  const Text(
                    'Funcionario no activo en el directorio actual.',
                    style: TextStyle(fontSize: 11, color: UiColors.textMuted),
                  ),
              ],
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _reasonCode,
                decoration: const InputDecoration(
                    labelText: 'Motivo del permiso',
                    border: OutlineInputBorder(),
                    isDense: true),
                items: [
                  for (final item in exitSlipReasons)
                    DropdownMenuItem(
                        value: item.code,
                        child: Text(item.label,
                            style: const TextStyle(fontSize: 13))),
                ],
                onChanged:
                    _saving ? null : (v) => setState(() => _reasonCode = v!),
              ),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'hours', label: Text('Por horas')),
                  ButtonSegment(value: 'days', label: Text('Por días')),
                ],
                selected: {_modality},
                onSelectionChanged:
                    _saving ? null : (v) => setState(() => _modality = v.first),
              ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                    child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Fecha de inicio',
                      style: TextStyle(fontSize: 12)),
                  subtitle: Text(DateFormat('dd/MM/yyyy').format(_startDate)),
                  trailing: IconButton(
                      key: _startDateKey,
                      onPressed: _saving ? null : () => _pickDate(true),
                      icon:
                          const Icon(Icons.calendar_today_outlined, size: 18)),
                )),
                if (showTimes)
                  Expanded(
                      child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Hora de inicio',
                        style: TextStyle(fontSize: 12)),
                    subtitle: Text(_startTime.format(context)),
                    trailing: IconButton(
                        onPressed: _saving ? null : () => _pickTime(true),
                        icon: const Icon(Icons.schedule_outlined, size: 18)),
                  )),
              ]),
              Row(children: [
                Expanded(
                    child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Fecha de finalización',
                      style: TextStyle(fontSize: 12)),
                  subtitle: Text(DateFormat('dd/MM/yyyy').format(_endDate)),
                  trailing: IconButton(
                      key: _endDateKey,
                      onPressed: _saving ? null : () => _pickDate(false),
                      icon:
                          const Icon(Icons.calendar_today_outlined, size: 18)),
                )),
                if (showTimes)
                  Expanded(
                      child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Hora de finalización',
                        style: TextStyle(fontSize: 12)),
                    subtitle: Text(_endTime.format(context)),
                    trailing: IconButton(
                        onPressed: _saving ? null : () => _pickTime(false),
                        icon: const Icon(Icons.schedule_outlined, size: 18)),
                  )),
              ]),
              TextFormField(
                controller: _detail,
                decoration: const InputDecoration(
                  labelText: 'Detalle o justificación',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                maxLines: 2,
                validator: (value) {
                  if (!(reason?.detailRequired ?? false)) return null;
                  if (value == null || value.trim().isEmpty) {
                    return 'El detalle es obligatorio para este motivo.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: UiColors.primarySoft,
                    borderRadius: BorderRadius.circular(10)),
                child: Text('Duración total: $duration',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 13)),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: const TextStyle(color: UiColors.danger)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Cancelar')),
        FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Guardando…' : 'Guardar')),
      ],
    );
  }
}

class _ExitSlipHistoryDialog extends StatefulWidget {
  const _ExitSlipHistoryDialog(
      {required this.employeeId, required this.employee});
  final String employeeId;
  final AttendanceEmployee employee;

  @override
  State<_ExitSlipHistoryDialog> createState() => _ExitSlipHistoryDialogState();
}

class _ExitSlipHistoryDialogState extends State<_ExitSlipHistoryDialog> {
  var _rows = <ServerExitAuthorization>[];
  var _loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() => _loading = true);
    final result = await sl<AttendanceRepository>()
        .listExitSlips(widget.employeeId, includeVoided: true);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _rows = result.when(ok: (value) => value, err: (_) => []);
    });
  }

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('dd/MM/yyyy HH:mm');
    return AlertDialog(
      title: const Text('Hojas de salida del funcionario'),
      content: SizedBox(
        width: 620,
        child: Builder(builder: (context) {
          if (_loading) {
            return const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()));
          }
          final rows = _rows;
          if (rows.isEmpty) {
            return const Text('No hay papeletas registradas.');
          }
          return SingleChildScrollView(
            child: Column(
              children: [
                Text(widget.employee.name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 14)),
                const SizedBox(height: 10),
                for (final row in rows) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      border: Border.all(color: UiColors.border),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(row.reason,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 13)),
                        Text(
                            '${fmt.format(row.authorizedFrom)} → ${fmt.format(row.authorizedTo)}',
                            style: const TextStyle(fontSize: 12)),
                        Text(
                            'Duración: ${formatExitSlipDuration(row.authorizedFrom, row.authorizedTo)}',
                            style: const TextStyle(fontSize: 12)),
                        Text(
                            row.isActive ? 'Estado: Activa' : 'Estado: Anulada',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: row.isActive
                                    ? UiColors.primary
                                    : UiColors.textSecondary)),
                        if (row.isActive)
                          Row(children: [
                            TextButton(
                              onPressed: () async {
                                final saved = await showAddExitSlipSheetDialog(
                                    context,
                                    employee: widget.employee,
                                    existing: row);
                                if (saved == true) _reload();
                              },
                              child: const Text('Editar'),
                            ),
                            TextButton(
                              onPressed: () async {
                                final ok = await sl<AttendanceRepository>()
                                    .voidExitAuthorizationById(
                                        widget.employeeId, row.id);
                                ok.when(ok: (_) => _reload(), err: (_) {});
                              },
                              child: const Text('Anular'),
                            ),
                          ]),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          );
        }),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cerrar')),
      ],
    );
  }
}
