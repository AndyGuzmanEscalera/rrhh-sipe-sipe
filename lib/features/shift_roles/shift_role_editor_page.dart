import 'package:flutter/material.dart';
import 'package:rrhh_repository/rrhh_repository.dart';

import '../../core/l10n/rrhh_format.dart';
import '../../core/theme/ui_colors.dart';
import '../../injection/get_it.dart';
import '../../shared/employees/employee_directory_loader.dart';
import '../../shared/employees/employee_search_normalize.dart';
import '../../shared/widgets/searchable_list_toolbar.dart';
import 'shift_role_add_schedule_dialog.dart';
import 'shift_role_editor_state.dart';
import 'shift_role_pdf.dart';
import 'shift_role_planning_grid.dart';
import 'shift_role_schedule_summary.dart';
import 'shift_role_slot_dialog.dart';
import 'shift_role_status_chip.dart';

class ShiftRoleEditorPage extends StatefulWidget {
  const ShiftRoleEditorPage({super.key, this.campaignId});

  final String? campaignId;

  @override
  State<ShiftRoleEditorPage> createState() => _ShiftRoleEditorPageState();
}

class _ShiftRoleEditorPageState extends State<ShiftRoleEditorPage> {
  final _repository = sl<AttendanceRepository>();
  final _unitsRepository = sl<OrganizationalUnitsAdminRepository>();
  ShiftRoleEditorDraft? _draft;
  List<WorkShift> _workShifts = const [];
  List<OrganizationalUnitAdmin> _units = const [];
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
  bool _observationsExpanded = false;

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
    final units = await _loadOrganizationalUnits();
    if (!mounted) return;
    final shifts = shiftsResult.when(ok: (v) => v, err: (_) => <WorkShift>[]);
    final employees = employeesResult.when(ok: (v) => v, err: (_) => <EmployeeAdmin>[]);
    if (shifts.isEmpty) {
      setState(() {
        _loading = false;
        _error =
            'No hay horarios en el catálogo de RRHH. Configure horarios antes de crear un rol de turno.';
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
      draft = ShiftRoleEditorDraft.empty();
    }
    _nameController?.dispose();
    _descriptionController?.dispose();
    _nameController = TextEditingController(text: draft?.name ?? '');
    _descriptionController = TextEditingController(text: draft?.description ?? '');
    setState(() {
      _workShifts = shifts;
      _units = units;
      _employees = {for (final e in employees) e.id: e};
      _draft = draft;
      _campaignId = draft?.campaignId;
      _weekAnchor = draft?.validFrom ?? DateTime.now();
      _loading = false;
    });
  }

  Future<List<OrganizationalUnitAdmin>> _loadOrganizationalUnits() async {
    final collected = <OrganizationalUnitAdmin>[];
    var page = 1;
    while (true) {
      final result = await _unitsRepository.list(page: page, pageSize: 100, isActive: true);
      final failure = result.failureOrNull();
      if (failure != null) break;
      final data = result.valueOrNull()!;
      collected.addAll(data.items);
      if (page >= data.totalPages || data.items.isEmpty) break;
      page++;
    }
    collected.sort((a, b) => a.name.compareTo(b.name));
    return collected;
  }

  void _markDirty() {
    if (!_dirty) setState(() => _dirty = true);
  }

  DateTime _dayOnly(DateTime value) => DateTime(value.year, value.month, value.day);

  void _clampWeekAnchor() {
    final draft = _draft!;
    final from = _dayOnly(draft.validFrom);
    final to = _dayOnly(draft.validTo);
    if (_weekAnchor.isBefore(from) || _weekAnchor.isAfter(to)) {
      _weekAnchor = from;
    }
  }

  void _syncPeriod({DateTime? from, DateTime? to}) {
    final draft = _draft!;
    if (from != null) {
      draft.validFrom = _dayOnly(from);
      if (draft.validFrom.isAfter(draft.validTo)) {
        draft.validTo = draft.validFrom;
      }
    }
    if (to != null) {
      draft.validTo = _dayOnly(to);
      if (draft.validTo.isBefore(draft.validFrom)) {
        draft.validFrom = draft.validTo;
      }
    }
  }

  void _trimMemberExceptionsInPeriod({bool notify = false}) {
    final draft = _draft!;
    var removed = 0;
    for (final member in draft.members) {
      member.validFrom = _dayOnly(draft.validFrom);
      member.validTo = _dayOnly(draft.validTo);
      for (final key in member.exceptions.keys.toList()) {
        final day = _dayOnly(DateTime.parse(key));
        if (day.isBefore(draft.validFrom) || day.isAfter(draft.validTo)) {
          member.exceptions.remove(key);
          removed++;
        }
      }
    }
    if (notify && removed > 0 && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Se quitaron $removed asignaciones fuera del periodo.')),
      );
    }
  }

  Future<void> _onCampaignPeriodChanged({DateTime? from, DateTime? to}) async {
    final draft = _draft!;
    final outside = draft.countExceptionsOutsidePeriod(
      from != null ? _dayOnly(from) : null,
      to != null ? _dayOnly(to) : null,
    );
    if (outside > 0 && mounted) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Ajustar periodo del rol'),
          content: Text(
            'Hay $outside asignación(es) fuera del nuevo periodo. '
            'Se eliminarán al confirmar. Las demás conservan su fecha.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Continuar')),
          ],
        ),
      );
      if (proceed != true) return;
    }
    _syncPeriod(from: from, to: to);
    _trimMemberExceptionsInPeriod(notify: outside > 0);
    if (from != null) {
      _weekAnchor = _dayOnly(from);
    } else {
      _clampWeekAnchor();
    }
    setState(() => _dirty = true);
  }

  String _compactShiftHours(String shiftId) {
    final blocks = _shiftsById[shiftId]?.blocks ?? const [];
    if (blocks.isEmpty) return '';
    String short(String raw) => raw.length >= 5 ? raw.substring(0, 5) : raw;
    return '${short(blocks.first.entry)}–${short(blocks.last.exit)}';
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

  List<DateTime> _allDaysInPeriod() {
    final draft = _draft!;
    final days = <DateTime>[];
    var day = _dayOnly(draft.validFrom);
    final end = _dayOnly(draft.validTo);
    while (!day.isAfter(end)) {
      days.add(day);
      day = day.add(const Duration(days: 1));
    }
    return days;
  }

  void _selectEntirePeriodDays() {
    setState(() {
      _selectedDays
        ..clear()
        ..addAll(
          _allDaysInPeriod().map((d) => d.toIso8601String().split('T').first),
        );
    });
  }

  Future<void> _openAddSchedules() async {
    if (_readOnly || _draft == null) return;
    final draft = _draft!;
    final included = draft.slots.map((s) => s.workShiftId).toSet();
    final picked = await showShiftRoleAddScheduleDialog(
      context: context,
      catalog: _workShifts,
      alreadyIncludedShiftIds: included,
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    setState(() {
      appendShiftsToDraft(draft, picked);
      _dirty = true;
    });
  }

  Future<void> _confirmRemoveSlot(ShiftRoleEditorSlot slot) async {
    if (_readOnly || _draft == null) return;
    final draft = _draft!;
    final affected = draft.members.where((m) => m.slotKey == slot.clientKey).length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Retirar horario'),
        content: Text(
          affected > 0
              ? 'Hay $affected funcionario(s) asignados a este horario. '
                  '¿Desea retirarlo del rol?'
              : '¿Retirar este horario del rol?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Retirar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      draft.slots.removeWhere((s) => s.clientKey == slot.clientKey);
      for (final member in draft.members) {
        if (member.slotKey == slot.clientKey && draft.slots.isNotEmpty) {
          member.slotKey = draft.slots.first.clientKey;
        }
        member.exceptions.removeWhere(
          (_, override) => override.targetSlotKey == slot.clientKey,
        );
      }
      _dirty = true;
    });
  }

  bool _validateBeforeReview() {
    final draft = _draft!;
    if (draft.name.trim().isEmpty) {
      _snack('Indique el nombre del rol.', danger: true);
      return false;
    }
    if (draft.validFrom.isAfter(draft.validTo)) {
      _snack('La fecha de inicio no puede ser posterior a la fecha de finalización.', danger: true);
      return false;
    }
    if (draft.slots.isEmpty) {
      _snack('Agregue al menos un horario de trabajo.', danger: true);
      return false;
    }
    if (draft.members.isEmpty) {
      _snack('Agregue funcionarios al rol.', danger: true);
      return false;
    }
    return true;
  }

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

  Future<void> _reviewAndPublish() async {
    if (!_validateBeforeReview()) return;
    if (_dirty) {
      await _save();
      if (_dirty || !mounted) return;
    }
    final id = _persistedId;
    if (id == null) {
      _snack('Guarde el borrador antes de publicar.', danger: true);
      return;
    }
    setState(() => _busy = true);
    final result = await _repository.validateShiftRole(id);
    if (!mounted) return;
    setState(() => _busy = false);
    result.when(
      ok: (report) {
        final draft = _draft!;
        final summary = draft.planningSummary();
        final warnings = (report['warnings'] as List? ?? const []);
        final errors = (report['errors'] as List? ?? const []);
        final valid = report['valid'] == true;
        return showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Resumen del rol'),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Nombre: ${draft.name}'),
                    Text('Periodo: ${RrhhFormat.periodo(draft.validFrom, draft.validTo)}'),
                    Text('Funcionarios: ${draft.members.length}'),
                    Text('Horarios especiales: ${draft.slots.length}'),
                    Text('Asignaciones especiales: ${summary['special']}'),
                    Text('Descansos explícitos: ${summary['rest']}'),
                    Text(
                      'Advertencias: ${warnings.isEmpty ? 'ninguna' : warnings.length}',
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Los horarios especiales se aplicarán únicamente a los funcionarios y fechas '
                      'seleccionados. Los demás días conservarán el horario habitual, cuando corresponda.',
                    ),
                    if (!valid) ...[
                      const SizedBox(height: 12),
                      const Text(
                        'Corrija lo siguiente antes de publicar:',
                        style: TextStyle(color: UiColors.danger, fontWeight: FontWeight.w600),
                      ),
                      for (final err in errors)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(_formatIssue(err)),
                        ),
                    ],
                    if (warnings.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      const Text('Avisos:', style: TextStyle(color: UiColors.warning)),
                      for (final warn in warnings)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(_formatIssue(warn), style: const TextStyle(color: UiColors.warning)),
                        ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Volver a editar')),
              if (!_readOnly && valid)
                FilledButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _publishAfterSummary();
                  },
                  child: const Text('Confirmar publicación'),
                ),
            ],
          ),
        );
      },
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

  Future<void> _cancelRole() async {
    final id = _persistedId;
    if (id == null || _draft?.status != 'published') return;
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
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final result = await _repository.cancelShiftRole(id);
    if (!mounted) return;
    setState(() => _busy = false);
    result.when(
      ok: (data) {
        setState(() => _draft = ShiftRoleEditorDraft.fromDetail(data));
        _snack('Rol anulado.');
      },
      err: (failure) => _snack(failure.message, danger: true),
    );
  }

  Future<void> _publishAfterSummary() async {
    final id = _persistedId;
    if (id == null) return;
    final draft = _draft!;
    final summary = draft.planningSummary();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar publicación'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${draft.name}\n${RrhhFormat.periodo(draft.validFrom, draft.validTo)}'),
                const SizedBox(height: 8),
                Text('Funcionarios: ${draft.members.length}'),
                Text('Horarios en el rol: ${draft.slots.length}'),
                Text('Asignaciones especiales: ${summary['special']}'),
                Text('Descansos explícitos: ${summary['rest']}'),
                const SizedBox(height: 8),
                const Text(
                  'Al publicar, los horarios especiales afectarán la asistencia biométrica según la planificación.',
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Volver')),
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
    if (draft.slots.isEmpty) {
      _snack('Agregue un horario de trabajo antes de asignar funcionarios.', danger: true);
      return;
    }
    String? targetSlot = draft.slots.first.clientKey;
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
              if (draft.organizationalUnitId != null && employee.unitId != draft.organizationalUnitId) {
                return false;
              }
              if (unitFilter != null && employee.unitName != unitFilter) return false;
              return matchesEmployeeDirectorySearch(query, employee);
            }).toList();
            return AlertDialog(
              title: const Text('Agregar funcionarios'),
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
                      decoration: const InputDecoration(
                        labelText: 'Horario base en el rol',
                        helperText: 'Puede cambiar asignaciones día a día en la cuadrícula.',
                      ),
                      items: [
                        for (final slot in draft.slots)
                          DropdownMenuItem(
                            value: slot.clientKey,
                            child: Text(
                              '${slot.label} · ${_shiftsById[slot.workShiftId]?.name ?? ''}',
                            ),
                          ),
                      ],
                      onChanged: (v) => setLocal(() => targetSlot = v),
                    ),
                    Row(
                      children: [
                        Text(RrhhFormat.plural(selected.length, 'funcionario seleccionado', 'funcionarios seleccionados')),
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
                          draft.assignEmployeesToSlot(selected, targetSlot!);
                          setState(() => _dirty = true);
                          Navigator.pop(context);
                        },
                  child: const Text('Agregar funcionarios'),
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
              subtitle: Text(RrhhFormat.fecha(day)),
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
              leading: const Icon(Icons.schedule_outlined),
              title: const Text('Mantener horario habitual'),
              onTap: () => Navigator.pop(context, 'unplanned'),
            ),
            ListTile(
              leading: const Icon(Icons.replay),
              title: const Text('Quitar asignación especial'),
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
      return Chip(
        label: Text('Descanso', style: TextStyle(fontSize: 10, color: UiColors.textSecondary)),
        backgroundColor: UiColors.textMuted.withOpacity(0.12),
        visualDensity: VisualDensity.compact,
        padding: EdgeInsets.zero,
      );
    }
    if (kind == 'unplanned') {
      return Chip(
        label: Text('Habitual', style: TextStyle(fontSize: 10, color: UiColors.textSecondary)),
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        visualDensity: VisualDensity.compact,
        padding: EdgeInsets.zero,
      );
    }
    final slotKey = _draft!.resolveSlotKeyForCell(member, day);
    final slot = slotKey != null ? _draft!.slotByKey(slotKey) : null;
    final hours = slot != null ? _compactShiftHours(slot.workShiftId) : '';
    final label = hours.isNotEmpty ? hours : (slot?.label ?? 'T');
    final color = slotKey != null ? _slotColor(slotKey) : UiColors.textMuted;
    return Chip(
      label: Text(label, style: const TextStyle(color: Colors.white, fontSize: 10)),
      backgroundColor: color,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
    );
  }

  Widget _editorSection({
    required String title,
    String? subtitle,
    required Widget child,
  }) {
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: UiColors.textSecondary),
              ),
            ],
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }

  Widget _buildSectionInfo(ShiftRoleEditorDraft draft) {
    return _editorSection(
      title: '1 · Información del rol',
      subtitle: 'Periodo: ${RrhhFormat.periodo(draft.validFrom, draft.validTo)}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 12,
            children: [
              SizedBox(
                width: 280,
                child: TextField(
                  readOnly: _readOnly,
                  decoration: const InputDecoration(
                    labelText: 'Nombre del rol *',
                  ),
                  controller: _nameController,
                  onChanged: _readOnly
                      ? null
                      : (v) {
                          draft.name = v;
                          _markDirty();
                        },
                ),
              ),
              _dateField('Fecha de inicio *', draft.validFrom, (v) => _onCampaignPeriodChanged(from: v)),
              _dateField('Fecha de finalización *', draft.validTo, (v) => _onCampaignPeriodChanged(to: v)),
              SizedBox(
                width: 280,
                child: DropdownButtonFormField<String?>(
                  value: draft.organizationalUnitId,
                  decoration: const InputDecoration(labelText: 'Unidad organizacional'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Todas las unidades')),
                    for (final unit in _units)
                      DropdownMenuItem(value: unit.id, child: Text(unit.name)),
                  ],
                  onChanged: _readOnly
                      ? null
                      : (value) {
                          setState(() {
                            draft.organizationalUnitId = value;
                            _markDirty();
                          });
                        },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ShiftRoleStatusChip(statusCode: draft.status),
          if (!_readOnly || (draft.description ?? '').isNotEmpty) ...[
            const SizedBox(height: 4),
            ExpansionTile(
              initiallyExpanded: _observationsExpanded || (draft.description ?? '').isNotEmpty,
              onExpansionChanged: (v) => setState(() => _observationsExpanded = v),
              title: const Text('Observaciones (opcional)'),
              children: [
                TextField(
                  readOnly: _readOnly,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    hintText: 'Notas internas sobre este rol de turno',
                    border: OutlineInputBorder(),
                  ),
                  controller: _descriptionController,
                  onChanged: _readOnly
                      ? null
                      : (v) {
                          draft.description = v;
                          _markDirty();
                        },
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSectionSchedules(ShiftRoleEditorDraft draft) {
    return _editorSection(
      title: '2 · Horarios de trabajo',
      subtitle: draft.slots.isEmpty
          ? null
          : RrhhFormat.plural(draft.slots.length, 'horario seleccionado', 'horarios seleccionados'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (draft.slots.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Seleccione los horarios de trabajo que utilizará en este rol.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: UiColors.textSecondary),
              ),
            )
          else
            for (final slot in draft.slots)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                color: Theme.of(context).colorScheme.surfaceContainerLowest,
                child: ListTile(
                  leading: CircleAvatar(backgroundColor: _slotColor(slot.clientKey), radius: 10),
                  title: Text(slot.label),
                  subtitle: () {
                    final shift = _shiftsById[slot.workShiftId];
                    if (shift == null) return null;
                    return Text(
                      '${turnoResumenHorario(shift)}\n${turnoJornadaEtiqueta(shift)}',
                    );
                  }(),
                  isThreeLine: true,
                  trailing: _readOnly
                      ? null
                      : IconButton(
                          tooltip: 'Retirar horario',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _confirmRemoveSlot(slot),
                        ),
                  onTap: _readOnly
                      ? null
                      : () => showShiftRoleSlotDialog(
                            context: context,
                            slot: slot,
                            workShifts: _workShifts,
                            onChanged: () => setState(() => _dirty = true),
                          ),
                ),
              ),
          if (!_readOnly)
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonalIcon(
                onPressed: _openAddSchedules,
                icon: const Icon(Icons.add),
                label: const Text('Agregar horario'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMassAssignBar(ShiftRoleEditorDraft draft) {
    if (_readOnly) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      color: Theme.of(context).colorScheme.primaryContainer.withOpacity(0.35),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              RrhhFormat.plural(_selectedEmployees.length, 'funcionario', 'funcionarios'),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            Text('· ${_selectedDays.length} días'),
            TextButton(
              onPressed: _selectEntirePeriodDays,
              child: const Text('Seleccionar todo el periodo'),
            ),
            if (draft.slots.isNotEmpty)
              for (final slot in draft.slots)
                FilledButton.tonal(
                  onPressed: _selectedEmployees.isEmpty || _selectedDays.isEmpty
                      ? null
                      : () {
                          setState(() {
                            draft.applySlotToDays(
                              employeeIds: _selectedEmployees,
                              days: _selectedDays.map(DateTime.parse),
                              targetSlotKey: slot.clientKey,
                            );
                            _dirty = true;
                          });
                        },
                  child: Text('Aplicar ${_compactShiftHours(slot.workShiftId)}'),
                ),
            OutlinedButton(
              onPressed: _selectedEmployees.isEmpty || _selectedDays.isEmpty
                  ? null
                  : () {
                      setState(() {
                        draft.applySlotToDays(
                          employeeIds: _selectedEmployees,
                          days: _selectedDays.map(DateTime.parse),
                          unplanned: true,
                        );
                        _dirty = true;
                      });
                    },
              child: const Text('Recuperar habitual'),
            ),
            OutlinedButton(
              onPressed: _selectedEmployees.isEmpty || _selectedDays.isEmpty
                  ? null
                  : () {
                      setState(() {
                        draft.applySlotToDays(
                          employeeIds: _selectedEmployees,
                          days: _selectedDays.map(DateTime.parse),
                          rest: true,
                        );
                        _dirty = true;
                      });
                    },
              child: const Text('Descanso'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlanningContent(ShiftRoleEditorDraft draft, List<DateTime> days) {
    if (draft.slots.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Seleccione un horario de trabajo para comenzar.'),
              if (!_readOnly) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _openAddSchedules,
                  icon: const Icon(Icons.add),
                  label: const Text('Agregar horario'),
                ),
              ],
            ],
          ),
        ),
      );
    }
    if (draft.members.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Agregue los funcionarios que participarán en este rol.'),
              if (!_readOnly) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _openBulkAssign,
                  icon: const Icon(Icons.group_add_outlined),
                  label: const Text('Agregar funcionarios'),
                ),
              ],
            ],
          ),
        ),
      );
    }
    if (days.isEmpty) {
      return const Center(child: Text('Ajuste las fechas del rol para ver la planificación.'));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Semana anterior',
                onPressed: () => setState(() {
                  _weekAnchor = _weekAnchor.subtract(const Duration(days: 7));
                  _clampWeekAnchor();
                }),
                icon: const Icon(Icons.chevron_left),
              ),
              Text(
                days.isEmpty
                    ? 'Sin días visibles'
                    : RrhhFormat.periodo(days.first, days.last),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              IconButton(
                tooltip: 'Semana siguiente',
                onPressed: () => setState(() {
                  _weekAnchor = _weekAnchor.add(const Duration(days: 7));
                  _clampWeekAnchor();
                }),
                icon: const Icon(Icons.chevron_right),
              ),
              const Spacer(),
              Wrap(
                spacing: 6,
                children: [
                  Chip(
                    label: Text(RrhhFormat.plural(draft.members.length, 'funcionario', 'funcionarios')),
                    visualDensity: VisualDensity.compact,
                  ),
                  const Chip(label: Text('Habitual · horario especial · Descanso'), visualDensity: VisualDensity.compact),
                ],
              ),
            ],
          ),
        ),
        if (_selectedEmployees.isNotEmpty) _buildMassAssignBar(draft),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: ShiftRolePlanningGrid(
              members: draft.members,
              days: days,
              employeesById: _employees,
              readOnly: _readOnly,
              selectedEmployees: _selectedEmployees,
              selectedDays: _selectedDays,
              horizontalController: _hScroll,
              buildCell: _cellChip,
              onToggleEmployee: (id, selected) => setState(() {
                if (selected) {
                  _selectedEmployees.add(id);
                } else {
                  _selectedEmployees.remove(id);
                }
              }),
              onToggleDay: (day) => setState(() {
                final key = day.toIso8601String().split('T').first;
                if (_selectedDays.contains(key)) {
                  _selectedDays.remove(key);
                } else {
                  _selectedDays.add(key);
                }
              }),
              onCellTap: _editCell,
            ),
          ),
        ),
      ],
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
          title: Text(
            _readOnly
                ? (draft.status == 'published' ? 'Consultar rol publicado' : 'Consultar rol')
                : (_persistedId == null ? 'Nuevo rol de turno' : 'Editar borrador'),
          ),
          actions: [
            if (_busy)
              const Padding(
                padding: EdgeInsets.all(16),
                child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
              ),
            if (_persistedId != null)
              IconButton(
                tooltip: 'Exportar PDF',
                onPressed: _exportPdf,
                icon: const Icon(Icons.picture_as_pdf_outlined),
              ),
            if (draft.status == 'published')
              TextButton(onPressed: _busy ? null : _cancelRole, child: const Text('Anular rol')),
          ],
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 1080;
                  final topSections = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 12),
                      _buildSectionInfo(draft),
                      _buildSectionSchedules(draft),
                      if (!wide)
                        _editorSection(
                          title: '3 · Funcionarios y planificación',
                          subtitle: draft.members.isEmpty
                              ? null
                              : RrhhFormat.plural(
                                  draft.members.length,
                                  'funcionario en la cuadrícula',
                                  'funcionarios en la cuadrícula',
                                ),
                          child: Row(
                            children: [
                              if (!_readOnly && draft.slots.isNotEmpty)
                                FilledButton.icon(
                                  onPressed: _openBulkAssign,
                                  icon: const Icon(Icons.group_add_outlined),
                                  label: const Text('Agregar funcionarios'),
                                ),
                              if (!_readOnly && _selectedEmployees.isNotEmpty) ...[
                                const SizedBox(width: 8),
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
                            ],
                          ),
                        ),
                    ],
                  );
                  if (wide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 420,
                          child: SingleChildScrollView(child: topSections),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _editorSection(
                                title: '3 · Funcionarios y planificación',
                                subtitle: draft.members.isEmpty
                                    ? 'Seleccione los días en los que se aplicará el horario especial.'
                                    : RrhhFormat.plural(
                                        draft.members.length,
                                        'funcionario',
                                        'funcionarios',
                                      ),
                                child: Row(
                                  children: [
                                    if (!_readOnly && draft.slots.isNotEmpty)
                                      FilledButton.icon(
                                        onPressed: _openBulkAssign,
                                        icon: const Icon(Icons.group_add_outlined),
                                        label: const Text('Agregar funcionarios'),
                                      ),
                                    if (!_readOnly && _selectedEmployees.isNotEmpty) ...[
                                      const SizedBox(width: 8),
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
                                  ],
                                ),
                              ),
                              Expanded(child: _buildPlanningContent(draft, days)),
                            ],
                          ),
                        ),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Flexible(child: SingleChildScrollView(child: topSections)),
                      Expanded(child: _buildPlanningContent(draft, days)),
                    ],
                  );
                },
              ),
            ),
            if (!_readOnly)
              Material(
                elevation: 6,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Row(
                      children: [
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () async {
                                  if (await _confirmDiscard() && context.mounted) {
                                    Navigator.pop(context);
                                  }
                                },
                          child: const Text('Cancelar'),
                        ),
                        const Spacer(),
                        OutlinedButton(
                          onPressed: _busy ? null : _save,
                          child: const Text('Guardar borrador'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: _busy ? null : _reviewAndPublish,
                          child: const Text('Revisar y publicar'),
                        ),
                      ],
                    ),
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
                    locale: const Locale('es', 'BO'),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                    initialDate: value,
                  );
                  if (picked != null) onChanged(picked);
                },
          child: Text(RrhhFormat.fecha(value)),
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