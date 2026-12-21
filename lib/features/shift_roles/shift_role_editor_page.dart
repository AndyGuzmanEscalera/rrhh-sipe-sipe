import 'package:flutter/material.dart';
import 'package:rrhh_repository/rrhh_repository.dart';

import '../../core/theme/ui_colors.dart';
import '../../injection/get_it.dart';
import '../../shared/employees/employee_directory_loader.dart';
import '../../shared/employees/employee_search_normalize.dart';
import '../../shared/widgets/searchable_list_toolbar.dart';
import 'shift_role_editor_state.dart';
import 'shift_role_pdf.dart';
import 'shift_role_weekdays.dart';

class ShiftRoleEditorPage extends StatefulWidget {
  const ShiftRoleEditorPage({super.key, this.campaignId});

  final String? campaignId;

  @override
  State<ShiftRoleEditorPage> createState() => _ShiftRoleEditorPageState();
}

class _ShiftRoleEditorPageState extends State<ShiftRoleEditorPage> {
  final _repository = sl<AttendanceRepository>();
  ShiftRoleEditorDraft? _draft;
  List<WorkShift> _workShifts = const [];
  Map<String, EmployeeAdmin> _employees = {};
  bool _loading = true;
  bool _busy = false;
  String? _error;
  bool _dirty = false;
  DateTime _weekAnchor = DateTime.now();
  final Set<String> _selectedEmployees = {};
  final Set<String> _selectedDays = {};
  final ScrollController _hScroll = ScrollController();
  TextEditingController? _nameController;
  TextEditingController? _descriptionController;
  String? _campaignId;

  bool get _readOnly => _draft?.status != 'draft';
  String? get _persistedId => _campaignId ?? widget.campaignId;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  @override
  void dispose() {
    _hScroll.dispose();
    _nameController?.dispose();
    _descriptionController?.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final shiftsResult = await _repository.workShifts();
    final employeesResult = await loadActiveEmployeeDirectory(_repository);
    if (!mounted) return;
    final shifts = shiftsResult.when(ok: (v) => v, err: (_) => <WorkShift>[]);
    final employees = employeesResult.when(ok: (v) => v, err: (_) => <EmployeeAdmin>[]);
    if (shifts.isEmpty) {
      setState(() {
        _loading = false;
        _error = 'No hay turnos en el catálogo RRHH.';
      });
      return;
    }
    ShiftRoleEditorDraft? draft;
    if (widget.campaignId != null) {
      final detail = await _repository.shiftRoleDetail(widget.campaignId!);
      detail.when(
        ok: (data) => draft = ShiftRoleEditorDraft.fromDetail(data),
        err: (failure) => _error = failure.message,
      );
    } else {
      final first = ShiftRoleEditorSlot(
        clientKey: 'slot-${DateTime.now().microsecondsSinceEpoch}',
        workShiftId: shifts.first.id,
        label: 'Turno 1',
      );
      draft = ShiftRoleEditorDraft.empty(slots: [first]);
    }
    _nameController?.dispose();
    _descriptionController?.dispose();
    _nameController = TextEditingController(text: draft?.name ?? '');
    _descriptionController = TextEditingController(text: draft?.description ?? '');
    setState(() {
      _workShifts = shifts;
      _employees = {for (final e in employees) e.id: e};
      _draft = draft;
      _campaignId = draft?.campaignId;
      _weekAnchor = draft?.validFrom ?? DateTime.now();
      _loading = false;
    });
  }

  void _markDirty() {
    if (!_dirty) setState(() => _dirty = true);
  }

  List<DateTime> get _visibleDays {
    final draft = _draft!;
    final start = _startOfWeek(_weekAnchor);
    final days = <DateTime>[];
    for (var i = 0; i < 7; i++) {
      final day = start.add(Duration(days: i));
      if (!day.isBefore(draft.validFrom) && !day.isAfter(draft.validTo)) {
        days.add(day);
      }
    }
    return days;
  }

  DateTime _startOfWeek(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    return d.subtract(Duration(days: d.weekday - 1));
  }

  Map<String, WorkShift> get _shiftsById =>
      {for (final s in _workShifts) s.id: s};

  Color _slotColor(String slotKey) {
    final index = _draft!.slots.indexWhere((s) => s.clientKey == slotKey);
    final palette = [
      UiColors.primary,
      Colors.indigo,
      Colors.deepOrange,
      Colors.teal,
      Colors.purple,
    ];
    return palette[index < 0 ? 0 : index % palette.length];
  }

  Future<bool> _confirmDiscard() async {
    if (!_dirty) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cambios sin guardar'),
        content: const Text('¿Salir sin guardar?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Seguir editando')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Salir')),
        ],
      ),
    );
    return leave == true;
  }

  Future<void> _save() async {
    final draft = _draft!;
    if (draft.name.trim().isEmpty) {
      _snack('Indique el nombre del rol.', danger: true);
      return;
    }
    setState(() => _busy = true);
    final payload = draft.toPayload();
    final result = _persistedId == null
        ? await _repository.saveShiftRole(payload)
        : await _repository.updateShiftRole(_persistedId!, payload);
    if (!mounted) return;
    setState(() => _busy = false);
    result.when(
      ok: (data) {
        setState(() {
          _dirty = false;
          _campaignId = data['id'] as String?;
          _draft = ShiftRoleEditorDraft.fromDetail(data);
        });
        _snack('Rol guardado.');
      },
      err: (failure) => _snack(failure.message, danger: true),
    );
  }

  Future<void> _preview() async {
    if (_dirty) {
      await _save();
      if (_dirty || !mounted) return;
    }
    final id = _persistedId;
    if (id == null) return;
    setState(() => _busy = true);
    final result = await _repository.validateShiftRole(id);
    if (!mounted) return;
    setState(() => _busy = false);
    result.when(
      ok: (report) => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Vista previa'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${_draft!.name} · ${_draft!.validFrom.toIso8601String().split('T').first} — '
                      '${_draft!.validTo.toIso8601String().split('T').first}'),
                  Text('Funcionarios: ${_draft!.members.length}'),
                  Text('Turnos: ${_draft!.slots.length}'),
                  const SizedBox(height: 8),
                  if (report['valid'] == true)
                    const Text('Listo para publicar.', style: TextStyle(color: UiColors.success))
                  else
                    const Text('Revise los conflictos:', style: TextStyle(color: UiColors.danger)),
                  for (final err in (report['errors'] as List? ?? const []))
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(_formatIssue(err)),
                    ),
                  for (final warn in (report['warnings'] as List? ?? const []))
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(_formatIssue(warn), style: const TextStyle(color: UiColors.warning)),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Volver al editor')),
            if (!_readOnly && report['valid'] == true)
              FilledButton(
                onPressed: () {
                  Navigator.pop(context);
                  _publish();
                },
                child: const Text('Publicar'),
              ),
          ],
        ),
      ),
      err: (failure) => _snack(failure.message, danger: true),
    );
  }

  String _formatIssue(dynamic raw) {
    final map = Map<String, dynamic>.from(raw as Map);
    final msg = map['message'] as String? ?? '';
    final emp = map['employee_id'] as String?;
    final date = map['date'] as String?;
    final empName = emp != null ? (_employees[emp]?.fullName ?? emp) : null;
    return [msg, if (empName != null) empName, if (date != null) date].join(' · ');
  }

  Future<void> _publish() async {
    final id = _persistedId;
    if (id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Publicar rol'),
        content: const Text(
          'El rol publicado sustituirá horarios de asistencia en el periodo planificado. ¿Continuar?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Publicar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (_dirty) await _save();
    setState(() => _busy = true);
    final result = await _repository.publishShiftRole(id);
    if (!mounted) return;
    setState(() => _busy = false);
    result.when(
      ok: (data) {
        setState(() => _draft = ShiftRoleEditorDraft.fromDetail(data));
        _snack('Rol publicado.');
      },
      err: (failure) => _snack(failure.message, danger: true),
    );
  }

  Future<void> _exportPdf() async {
    final draft = _draft;
    if (draft == null) return;
    try {
      await downloadShiftRolePdf(
        draft: draft,
        employeesById: _employees,
        shiftsById: _shiftsById,
      );
    } catch (error) {
      _snack('$error', danger: true);
    }
  }

  void _snack(String message, {bool danger = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: danger ? UiColors.danger : null,
      ),
    );
  }

  Future<void> _openBulkAssign() async {
    if (_readOnly || _draft == null) return;
    final draft = _draft!;
    String query = '';
    String? unitFilter;
    final selected = <String>{};
    final slotKey = draft.slots.isNotEmpty ? draft.slots.first.clientKey : null;
    String? targetSlot = slotKey;
    await showDialog<void>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setLocal) {
            final units = _employees.values
                .map((e) => e.unitName)
                .whereType<String>()
                .toSet()
                .toList()
              ..sort();
            final filtered = _employees.values.where((employee) {
              if (unitFilter != null && employee.unitName != unitFilter) return false;
              return matchesEmployeeDirectorySearch(query, employee);
            }).toList();
            return AlertDialog(
              title: const Text('Asignación masiva'),
              content: SizedBox(
                width: 640,
                height: 480,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SearchableListToolbar(
                      label: 'Buscar funcionario',
                      query: query,
                      onChanged: (v) => setLocal(() => query = v),
                      onRefresh: () {},
                      loading: false,
                      count: filtered.length,
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        FilterChip(
                          label: const Text('Todas las UO'),
                          selected: unitFilter == null,
                          onSelected: (_) => setLocal(() => unitFilter = null),
                        ),
                        for (final unit in units.take(12))
                          FilterChip(
                            label: Text(unit, overflow: TextOverflow.ellipsis),
                            selected: unitFilter == unit,
                            onSelected: (_) => setLocal(() => unitFilter = unit),
                          ),
                      ],
                    ),
                    DropdownButtonFormField<String>(
                      value: targetSlot,
                      decoration: const InputDecoration(labelText: 'Turno destino'),
                      items: [
                        for (final slot in draft.slots)
                          DropdownMenuItem(value: slot.clientKey, child: Text(slot.label)),
                      ],
                      onChanged: (v) => setLocal(() => targetSlot = v),
                    ),
                    Row(
                      children: [
                        Text('Seleccionados: ${selected.length}'),
                        const Spacer(),
                        TextButton(
                          onPressed: () => setLocal(() {
                            selected
                              ..clear()
                              ..addAll(filtered.map((e) => e.id));
                          }),
                          child: const Text('Seleccionar filtrados'),
                        ),
                      ],
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final employee = filtered[index];
                          final checked = selected.contains(employee.id);
                          return CheckboxListTile(
                            value: checked,
                            onChanged: (v) => setLocal(() {
                              if (v == true) {
                                selected.add(employee.id);
                              } else {
                                selected.remove(employee.id);
                              }
                            }),
                            title: Text(employee.fullName),
                            subtitle: Text(
                              [employee.documentNumber, employee.unitName]
                                  .whereType<String>()
                                  .join(' · '),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
                FilledButton(
                  onPressed: targetSlot == null || selected.isEmpty
                      ? null
                      : () {
                          draft.addEmployeesToSlot(selected, targetSlot!);
                          setState(() => _dirty = true);
                          Navigator.pop(context);
                        },
                  child: const Text('Agregar al turno'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _editCell(ShiftRoleEditorMember member, DateTime day) async {
    if (_readOnly) return;
    final draft = _draft!;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(_employees[member.employeeId]?.fullName ?? member.employeeId),
              subtitle: Text(day.toIso8601String().split('T').first),
            ),
            for (final slot in draft.slots)
              ListTile(
                leading: CircleAvatar(backgroundColor: _slotColor(slot.clientKey), radius: 8),
                title: Text(slot.label),
                subtitle: Text(_shiftsById[slot.workShiftId]?.name ?? ''),
                onTap: () => Navigator.pop(context, 'slot:${slot.clientKey}'),
              ),
            ListTile(
              leading: const Icon(Icons.hotel),
              title: const Text('Descanso'),
              onTap: () => Navigator.pop(context, 'rest'),
            ),
            ListTile(
              leading: const Icon(Icons.remove_circle_outline),
              title: const Text('Sin planificación (horario habitual)'),
              onTap: () => Navigator.pop(context, 'unplanned'),
            ),
            ListTile(
              leading: const Icon(Icons.replay),
              title: const Text('Usar patrón del turno'),
              onTap: () => Navigator.pop(context, 'default'),
            ),
          ],
        ),
      ),
    );
    if (action == null) return;
    setState(() {
      if (action == 'rest') {
        draft.setCell(employeeId: member.employeeId, day: day, rest: true);
      } else if (action == 'unplanned') {
        draft.setCell(employeeId: member.employeeId, day: day, unplanned: true);
      } else if (action == 'default') {
        draft.setCell(employeeId: member.employeeId, day: day, clear: true);
      } else if (action.startsWith('slot:')) {
        draft.setCell(
          employeeId: member.employeeId,
          day: day,
          targetSlotKey: action.substring(5),
        );
      }
      _dirty = true;
    });
  }

  Widget _cellChip(ShiftRoleEditorMember member, DateTime day) {
    final kind = _draft!.resolveCellKind(member, day);
    if (kind == 'rest') {
      return const Chip(label: Text('D'), visualDensity: VisualDensity.compact);
    }
    if (kind == 'unplanned') {
      return const Chip(
        label: Text('—'),
        visualDensity: VisualDensity.compact,
      );
    }
    final slotKey = _draft!.resolveSlotKeyForCell(member, day);
    final slot = slotKey != null ? _draft!.slotByKey(slotKey) : null;
    final label = slot?.label ?? 'T';
    final color = slotKey != null ? _slotColor(slotKey) : UiColors.textMuted;
    return Chip(
      label: Text(label, style: const TextStyle(color: Colors.white, fontSize: 11)),
      backgroundColor: color,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null || _draft == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Rol de turno')),
        body: Center(child: Text(_error ?? 'Sin datos')),
      );
    }
    final draft = _draft!;
    final days = _visibleDays;
    return PopScope(
      canPop: !_dirty,
      onPopInvoked: (didPop) async {
        if (didPop) return;
        if (await _confirmDiscard() && context.mounted) {
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(draft.name.isEmpty ? 'Nuevo rol de turno' : draft.name),
          actions: [
            if (_busy)
              const Padding(
                padding: EdgeInsets.all(16),
                child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
              ),
            IconButton(
              tooltip: 'PDF',
              onPressed: _exportPdf,
              icon: const Icon(Icons.picture_as_pdf_outlined),
            ),
            if (!_readOnly) ...[
              TextButton(onPressed: _busy ? null : _preview, child: const Text('Vista previa')),
              TextButton(onPressed: _busy ? null : _save, child: const Text('Guardar')),
              FilledButton(onPressed: _busy ? null : _publish, child: const Text('Publicar')),
            ],
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 220,
                    child: TextField(
                      readOnly: _readOnly,
                      decoration: const InputDecoration(labelText: 'Nombre'),
                      controller: _nameController,
                      onChanged: _readOnly
                          ? null
                          : (v) {
                              draft.name = v;
                              _markDirty();
                            },
                    ),
                  ),
                  SizedBox(
                    width: 280,
                    child: TextField(
                      readOnly: _readOnly,
                      decoration: const InputDecoration(labelText: 'Observaciones'),
                      controller: _descriptionController,
                      onChanged: _readOnly
                          ? null
                          : (v) {
                              draft.description = v;
                              _markDirty();
                            },
                    ),
                  ),
                  _dateField('Desde', draft.validFrom, (v) {
                    draft.validFrom = v;
                    _weekAnchor = v;
                    _markDirty();
                  }),
                  _dateField('Hasta', draft.validTo, (v) {
                    draft.validTo = v;
                    _markDirty();
                  }),
                  Chip(label: Text(draft.status)),
                  if (!_readOnly)
                    OutlinedButton.icon(
                      onPressed: _openBulkAssign,
                      icon: const Icon(Icons.group_add_outlined),
                      label: Text('Asignar funcionarios (${draft.members.length})'),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Semana anterior',
                    onPressed: () => setState(() {
                      _weekAnchor = _weekAnchor.subtract(const Duration(days: 7));
                    }),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text(
                    days.isEmpty
                        ? 'Sin días en esta semana'
                        : '${days.first.toIso8601String().split('T').first} — '
                            '${days.last.toIso8601String().split('T').first}',
                  ),
                  IconButton(
                    tooltip: 'Semana siguiente',
                    onPressed: () => setState(() {
                      _weekAnchor = _weekAnchor.add(const Duration(days: 7));
                    }),
                    icon: const Icon(Icons.chevron_right),
                  ),
                  const Spacer(),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final slot in draft.slots)
                        Chip(
                          avatar: CircleAvatar(backgroundColor: _slotColor(slot.clientKey)),
                          label: Text(
                            '${slot.label} · ${_shiftsById[slot.workShiftId]?.blocks.map((b) => b.hours).join(', ') ?? ''}',
                          ),
                        ),
                      const Chip(label: Text('D = descanso')),
                      const Chip(label: Text('— = sin planificación')),
                    ],
                  ),
                ],
              ),
            ),
            if (!_readOnly && _selectedEmployees.isNotEmpty && _selectedDays.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 8,
                  children: [
                    Text('${_selectedEmployees.length} funcionarios · ${_selectedDays.length} días'),
                    for (final slot in draft.slots)
                      ActionChip(
                        label: Text('Aplicar ${slot.label}'),
                        onPressed: () {
                          setState(() {
                            draft.applySlotToDays(
                              employeeIds: _selectedEmployees,
                              days: _selectedDays.map(DateTime.parse).toList(),
                              targetSlotKey: slot.clientKey,
                            );
                            _dirty = true;
                          });
                        },
                      ),
                    ActionChip(
                      label: const Text('Descanso'),
                      onPressed: () {
                        setState(() {
                          draft.applySlotToDays(
                            employeeIds: _selectedEmployees,
                            days: _selectedDays.map(DateTime.parse).toList(),
                            rest: true,
                          );
                          _dirty = true;
                        });
                      },
                    ),
                  ],
                ),
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: draft.members.isEmpty
                    ? const Center(child: Text('Agregue funcionarios con «Asignar funcionarios».'))
                    : Scrollbar(
                        controller: _hScroll,
                        thumbVisibility: true,
                        child: SingleChildScrollView(
                          controller: _hScroll,
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            headingRowHeight: 36,
                            dataRowMinHeight: 40,
                            columns: [
                              const DataColumn(label: Text('Funcionario')),
                              ...days.map(
                                (day) => DataColumn(
                                  label: InkWell(
                                    onTap: _readOnly
                                        ? null
                                        : () => setState(() {
                                              final key = day.toIso8601String().split('T').first;
                                              if (_selectedDays.contains(key)) {
                                                _selectedDays.remove(key);
                                              } else {
                                                _selectedDays.add(key);
                                              }
                                            }),
                                    child: Text(
                                      '${shiftRoleWeekdayShort[day.weekday - 1]}\n${day.day}',
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            rows: [
                              for (final member in draft.members)
                                DataRow(
                                  selected: _selectedEmployees.contains(member.employeeId),
                                  onSelectChanged: _readOnly
                                      ? null
                                      : (selected) => setState(() {
                                            if (selected == true) {
                                              _selectedEmployees.add(member.employeeId);
                                            } else {
                                              _selectedEmployees.remove(member.employeeId);
                                            }
                                          }),
                                  cells: [
                                    DataCell(Text(
                                      _employees[member.employeeId]?.fullName ?? member.employeeId,
                                    )),
                                    ...days.map(
                                      (day) => DataCell(
                                        InkWell(
                                          onTap: () => _editCell(member, day),
                                          child: _cellChip(member, day),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
              ),
            ),
            if (!_readOnly)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () {
                          final shift = _workShifts.firstWhere(
                            (s) => !draft.slots.any((slot) => slot.workShiftId == s.id),
                            orElse: () => _workShifts.first,
                          );
                          setState(() {
                            draft.slots.add(ShiftRoleEditorSlot(
                              clientKey: draft.newSlotKey(),
                              workShiftId: shift.id,
                              label: 'Turno ${draft.slots.length + 1}',
                            ));
                            _dirty = true;
                          });
                        },
                        icon: const Icon(Icons.add),
                        label: const Text('Agregar turno del catálogo'),
                      ),
                      if (_selectedEmployees.isNotEmpty)
                        TextButton(
                          onPressed: () {
                            setState(() {
                              draft.removeMembers(_selectedEmployees);
                              _selectedEmployees.clear();
                              _dirty = true;
                            });
                          },
                          child: const Text('Retirar seleccionados'),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _dateField(String label, DateTime value, ValueChanged<DateTime> onChanged) {
    return SizedBox(
      width: 150,
      child: InputDecorator(
        decoration: InputDecoration(labelText: label),
        child: InkWell(
          onTap: _readOnly
              ? null
              : () async {
                  final picked = await showDatePicker(
                    context: context,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                    initialDate: value,
                  );
                  if (picked != null) onChanged(picked);
                },
          child: Text(value.toIso8601String().split('T').first),
        ),
      ),
    );
  }
}

bool matchesEmployeeDirectorySearch(String query, EmployeeAdmin employee) {
  if (query.trim().isEmpty) return true;
  final normalized = normalizeEmployeeSearchText(query);
  return normalizeEmployeeSearchText(employee.fullName).contains(normalized) ||
      (employee.documentNumber != null &&
          normalizeEmployeeSearchText(employee.documentNumber!).contains(normalized));
}