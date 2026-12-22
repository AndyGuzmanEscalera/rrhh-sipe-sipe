import 'package:flutter/material.dart';
import 'package:rrhh_repository/rrhh_repository.dart';

import '../../core/l10n/rrhh_format.dart';
import '../../core/theme/ui_colors.dart';
import '../../injection/get_it.dart';
import '../../shared/employees/employee_directory_loader.dart';
import '../../shared/employees/employee_search_normalize.dart';
import '../../shared/widgets/searchable_list_toolbar.dart';
import 'shift_role_catalog_picker.dart';
import 'shift_role_editor_state.dart';
import 'shift_role_pdf.dart';
import 'shift_role_planning_grid.dart';
import 'shift_role_slot_dialog.dart';

class ShiftRoleEditorPage extends StatefulWidget {
  const ShiftRoleEditorPage({
    super.key,
    this.campaignId,
    this.embeddedInDialog = false,
  });

  final String? campaignId;
  /// Si es true, el editor vive dentro de [showShiftRoleEditorDialog] (sin ruta aparte).
  final bool embeddedInDialog;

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
  bool _observationsExpanded = false;
  String? _catalogLoadError;
  bool _catalogLoading = false;

  bool get _readOnly => _draft?.status != 'draft';
  bool get _canPublishDraft {
    final draft = _draft;
    if (draft == null || _readOnly) return false;
    if (draft.name.trim().isEmpty || draft.slots.isEmpty || draft.members.isEmpty) {
      return false;
    }
    return true;
  }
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
    String? catalogError;
    final shifts = shiftsResult.when(
      ok: (v) => v,
      err: (failure) {
        catalogError = failure.message;
        return <WorkShift>[];
      },
    );
    final employees = employeesResult.when(ok: (v) => v, err: (_) => <EmployeeAdmin>[]);
    ShiftRoleEditorDraft? draft;
    if (widget.campaignId != null) {
      final detail = await _repository.shiftRoleDetail(widget.campaignId!);
      detail.when(
        ok: (data) => draft = ShiftRoleEditorDraft.fromDetail(data),
        err: (failure) => _error = failure.message,
      );
      if (draft == null) {
        setState(() => _loading = false);
        return;
      }
    } else {
      draft = ShiftRoleEditorDraft.empty();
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
      _catalogLoadError = catalogError ??
          (shifts.isEmpty ? 'No hay horarios disponibles en el catálogo.' : null);
    });
  }

  Future<void> _reloadCatalog() async {
    setState(() => _catalogLoading = true);
    final result = await _repository.workShifts();
    if (!mounted) return;
    result.when(
      ok: (shifts) {
        setState(() {
          _workShifts = shifts;
          _catalogLoadError =
              shifts.isEmpty ? 'No hay horarios disponibles en el catálogo.' : null;
          _catalogLoading = false;
        });
      },
      err: (failure) {
        setState(() {
          _catalogLoadError = failure.message;
          _catalogLoading = false;
        });
      },
    );
  }

  Future<T?> _overlayDialog<T>(WidgetBuilder builder) => showDialog<T>(
        context: context,
        useRootNavigator: true,
        builder: builder,
      );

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
      final proceed = await _overlayDialog<bool>(
        (context) => AlertDialog(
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

  Future<void> _confirmRemoveSlot(ShiftRoleEditorSlot slot) async {
    if (_readOnly || _draft == null) return;
    final draft = _draft!;
    final affected = draft.members.where((m) => m.slotKey == slot.clientKey).length;
    final ok = await _overlayDialog<bool>(
      (context) => AlertDialog(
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
    final leave = await _overlayDialog<bool>(
      (context) => AlertDialog(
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

  Future<bool> _save({bool closeOnSuccess = true}) async {
    if (_busy) return false;
    final draft = _draft!;
    if (draft.name.trim().isEmpty) {
      _snack('Indique el nombre del rol.', danger: true);
      return false;
    }
    setState(() => _busy = true);
    final payload = draft.toPayload();
    final result = _persistedId == null
        ? await _repository.saveShiftRole(payload)
        : await _repository.updateShiftRole(_persistedId!, payload);
    if (!mounted) return false;
    setState(() => _busy = false);
    var saved = false;
    result.when(
      ok: (data) {
        saved = true;
        setState(() {
          _dirty = false;
          _campaignId = data['id'] as String?;
          _draft = ShiftRoleEditorDraft.fromDetail(data);
        });
        if (widget.embeddedInDialog && closeOnSuccess) {
          Navigator.of(context).pop(true);
        } else {
          _snack('Rol guardado.');
        }
      },
      err: (failure) => _snack(failure.message, danger: true),
    );
    return saved;
  }

  Future<void> _reviewAndPublish() async {
    if (!_validateBeforeReview()) return;
    if (_dirty) {
      final saved = await _save(closeOnSuccess: false);
      if (!saved || !mounted) return;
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
        return _overlayDialog<void>(
          (context) => AlertDialog(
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
    final ok = await _overlayDialog<bool>(
      (context) => AlertDialog(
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
    final ok = await _overlayDialog<bool>(
      (context) => AlertDialog(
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
    if (_dirty) {
      final saved = await _save(closeOnSuccess: false);
      if (!saved || !mounted) return;
    }
    if (_busy) return;
    setState(() => _busy = true);
    final result = await _repository.publishShiftRole(id);
    if (!mounted) return;
    setState(() => _busy = false);
    result.when(
      ok: (data) {
        setState(() {
          _dirty = false;
          _draft = ShiftRoleEditorDraft.fromDetail(data);
        });
        if (widget.embeddedInDialog) {
          Navigator.of(context).pop(true);
        } else {
          _snack('Rol publicado.');
        }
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
    await _overlayDialog<void>(
      (context) {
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: UiColors.textSecondary)),
          ],
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }

  Widget _buildSectionInfo(ShiftRoleEditorDraft draft) {
    return _editorSection(
      title: 'Información del rol',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 260,
                child: TextField(
                  readOnly: _readOnly,
                  decoration: const InputDecoration(
                    isDense: true,
                    labelText: 'Nombre',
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
              _dateField('Desde', draft.validFrom, (v) => _onCampaignPeriodChanged(from: v)),
              _dateField('Hasta', draft.validTo, (v) => _onCampaignPeriodChanged(to: v)),
            ],
          ),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            initiallyExpanded: _observationsExpanded || (draft.description ?? '').isNotEmpty,
            onExpansionChanged: (v) => setState(() => _observationsExpanded = v),
            title: const Text('Observaciones', style: TextStyle(fontSize: 14)),
            children: [
              TextField(
                readOnly: _readOnly,
                minLines: 1,
                maxLines: 3,
                decoration: const InputDecoration(
                  isDense: true,
                  hintText: 'Opcional',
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
      ),
    );
  }

  Widget _buildSectionSchedules(ShiftRoleEditorDraft draft) {
    return _editorSection(
      title: 'Horarios',
      child: ShiftRoleCatalogPicker(
        catalog: _workShifts,
        draft: draft,
        readOnly: _readOnly,
        loading: _catalogLoading,
        loadError: _catalogLoadError,
        onRetry: _readOnly ? null : _reloadCatalog,
        slotColor: _slotColor,
        onChanged: () => setState(() => _dirty = true),
        onRemoveSlot: _readOnly ? null : _confirmRemoveSlot,
        onEditSlot: _readOnly
            ? null
            : (slot) => showShiftRoleSlotDialog(
                  context: context,
                  slot: slot,
                  workShifts: _workShifts,
                  onChanged: () => setState(() => _dirty = true),
                ),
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
      return const Padding(
        padding: EdgeInsets.all(8),
        child: Text('Agregue horarios en la sección anterior para habilitar la cuadrícula.'),
      );
    }
    if (draft.members.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(8),
        child: Text('Agregue funcionarios para planificar fechas en la cuadrícula.'),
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

  String get _titleLabel {
    final draft = _draft;
    if (draft == null) return 'Rol de turno';
    if (_readOnly) {
      return draft.status == 'published' ? 'Consultar rol publicado' : 'Consultar rol';
    }
    return _persistedId == null ? 'Nuevo rol de turno' : 'Editar borrador';
  }

  Widget _buildHeaderBar() {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(child: Text(_titleLabel, style: Theme.of(context).textTheme.titleMedium)),
                  if (_draft != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      '· ${RrhhFormat.estadoRolTurno(_draft!.status)}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: UiColors.textSecondary),
                    ),
                  ],
                ],
              ),
            ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.all(12),
                child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
              ),
            if (_persistedId != null && _draft != null)
              IconButton(
                tooltip: 'Exportar PDF',
                onPressed: _busy ? null : _exportPdf,
                icon: const Icon(Icons.picture_as_pdf_outlined),
              ),
            if (_draft?.status == 'published')
              TextButton(onPressed: _busy ? null : _cancelRole, child: const Text('Anular rol')),
            if (widget.embeddedInDialog)
              IconButton(
                tooltip: 'Cerrar',
                onPressed: _busy
                    ? null
                    : () async {
                        if (!_dirty) {
                          Navigator.of(context).pop(false);
                          return;
                        }
                        if (await _confirmDiscard() && mounted) {
                          Navigator.of(context).pop(false);
                        }
                      },
                icon: const Icon(Icons.close),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmployeesToolbar(ShiftRoleEditorDraft draft) {
    return _editorSection(
      title: 'Funcionarios',
      subtitle: draft.members.isEmpty
          ? null
          : RrhhFormat.plural(draft.members.length, 'funcionario', 'funcionarios'),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (!_readOnly && draft.slots.isNotEmpty)
            FilledButton.icon(
              onPressed: _busy ? null : _openBulkAssign,
              icon: const Icon(Icons.group_add_outlined),
              label: const Text('Agregar funcionarios'),
            ),
          if (draft.members.isNotEmpty)
            Text(
              RrhhFormat.plural(draft.members.length, 'funcionario en el rol', 'funcionarios en el rol'),
            ),
          if (!_readOnly && _selectedEmployees.isNotEmpty)
            TextButton(
              onPressed: _busy
                  ? null
                  : () {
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
    );
  }

  Widget _buildMainColumn(ShiftRoleEditorDraft draft, List<DateTime> days) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionInfo(draft),
        const Divider(height: 1),
        _buildSectionSchedules(draft),
        const Divider(height: 1),
        _buildEmployeesToolbar(draft),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
          child: Text('Planificación', style: Theme.of(context).textTheme.titleSmall),
        ),
        Expanded(child: _buildPlanningContent(draft, days)),
      ],
    );
  }

  Widget _buildFooterActions() {
    return Material(
      elevation: 4,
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
                        if (!_dirty) {
                          Navigator.of(context).pop(false);
                          return;
                        }
                        if (await _confirmDiscard() && mounted) {
                          Navigator.of(context).pop(false);
                        }
                      },
                child: const Text('Cancelar'),
              ),
              const Spacer(),
              OutlinedButton(
                onPressed: _busy ? null : () => _save(),
                child: const Text('Guardar borrador'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: (_busy || !_canPublishDraft) ? null : _reviewAndPublish,
                child: const Text('Revisar y publicar'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEditorBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _draft == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _bootstrap,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }
    final draft = _draft!;
    final days = _visibleDays;
    return _buildMainColumn(draft, days);
  }

  @override
  Widget build(BuildContext context) {
    final editor = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.embeddedInDialog) _buildHeaderBar(),
        Expanded(child: _buildEditorBody()),
        if (!_readOnly && _draft != null && !_loading) _buildFooterActions(),
      ],
    );

    final wrapped = PopScope(
      canPop: !_dirty,
      onPopInvoked: (didPop) async {
        if (didPop) return;
        if (await _confirmDiscard() && context.mounted) {
          Navigator.pop(context, false);
        }
      },
      child: editor,
    );

    if (widget.embeddedInDialog) {
      return wrapped;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_titleLabel),
        actions: [
          if (_persistedId != null && _draft != null)
            IconButton(
              tooltip: 'Exportar PDF',
              onPressed: _exportPdf,
              icon: const Icon(Icons.picture_as_pdf_outlined),
            ),
        ],
      ),
      body: wrapped,
    );
  }

  Widget _dateField(String label, DateTime value, ValueChanged<DateTime> onChanged) {
    return SizedBox(
      width: 132,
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