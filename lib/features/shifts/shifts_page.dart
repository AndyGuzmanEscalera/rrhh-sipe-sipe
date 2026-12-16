import 'package:rrhh_sipe_sipe/shared/widgets/searchable_list_toolbar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:rrhh_repository/rrhh_repository.dart';

import '../../core/auth/permission_guard.dart';
import '../../core/auth/permissions.dart';
import '../../core/theme/ui_colors.dart';
import '../../injection/get_it.dart';
import '../../shared/widgets/app_surface.dart';
import '../../shared/widgets/form/schedule_time_field.dart';
import '../app/cubit/app_session_cubit.dart';
import '../attendance/widgets/attendance_common.dart';
import 'shift_schedule_logic.dart';

class ShiftsPage extends StatelessWidget {
  const ShiftsPage({super.key});

  @override
  Widget build(BuildContext context) => const PermissionGuard(
        permission: Permissions.attendanceRead,
        child: _ShiftCatalog(),
      );
}

class _ShiftCatalog extends StatefulWidget {
  const _ShiftCatalog();

  @override
  State<_ShiftCatalog> createState() => _ShiftsPageState();
}

class _ShiftsPageState extends State<_ShiftCatalog> {
  final _repository = sl<AttendanceRepository>();
  List<WorkShift> _shifts = const [];
  String _query = '';
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await _repository.workShifts();
    if (!mounted) return;
    setState(() {
      _busy = false;
      result.when(
          ok: (shifts) => _shifts = shifts,
          err: (failure) => _error = failure.message);
    });
  }

  Future<void> _edit([WorkShift? shift]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ShiftForm(repository: _repository, shift: shift),
    );
    if (mounted && saved == true) await _load();
  }

  Future<void> _toggle(WorkShift shift) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await _repository.setShiftActive(shift.id, !shift.active);
    if (!mounted) return;
    await result.when(
      ok: (_) async {
        _busy = false;
        await _load();
      },
      err: (failure) async => setState(() {
        _busy = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canManage = hasPermission(
        context.watch<AppSessionCubit>().state.userSession,
        Permissions.attendanceManage);
    final visible = _shifts
        .where((shift) =>
            matchesListSearch(_query, [shift.name, shift.description]))
        .toList();
    return AppSurface(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                  width: 420,
                  child: SearchableListToolbar(
                    label: 'Buscar turno',
                    query: _query,
                    onChanged: (value) => setState(() => _query = value),
                    onRefresh: _load,
                    loading: _busy,
                    count: visible.length,
                  )),
              if (canManage)
                FilledButton.icon(
                    onPressed: _busy ? null : () => _edit(),
                    icon: const Icon(Icons.add),
                    label: const Text('Nuevo turno')),
            ]),
        const SizedBox(height: 12),
        if (_busy) const LinearProgressIndicator(),
        if (_error != null)
          AttendanceNotice(_error!, error: true, onRetry: _load),
        if (!_busy && visible.isEmpty && _error == null)
          const AttendanceNotice('No se encontraron turnos.'),
        if (visible.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: [
                for (final title in [
                  'Turno',
                  'Jornada y tolerancia de entrada',
                  'Estado'
                ])
                  DataColumn(label: Text(title)),
                if (canManage) const DataColumn(label: Text('Acciones')),
              ],
              dataRowMinHeight: 54,
              dataRowMaxHeight: double.infinity,
              rows: [
                for (final shift in visible)
                  DataRow(cells: [
                    DataCell(SizedBox(
                        width: 220,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(shift.name,
                                style: Theme.of(context).textTheme.titleSmall),
                            if (shift.description?.isNotEmpty == true)
                              Text(shift.description!),
                          ],
                        ))),
                    DataCell(Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(shift.blocks.length == 2
                              ? 'Horario dividido'
                              : 'Horario continuo'),
                          for (final block in shift.blocks)
                            Text(
                                '${block.hours} · ${block.tolerance == null ? 'Tolerancia general' : '${block.tolerance} min'}'),
                        ])),
                    DataCell(Text(shift.active ? 'Activo' : 'Inactivo')),
                    if (canManage)
                      DataCell(Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                            tooltip: 'Editar turno',
                            onPressed: _busy ? null : () => _edit(shift),
                            icon: const Icon(Icons.edit_outlined)),
                        TextButton(
                            onPressed: _busy ? null : () => _toggle(shift),
                            child:
                                Text(shift.active ? 'Desactivar' : 'Activar')),
                      ])),
                  ]),
              ],
            ),
          ),
      ]),
    );
  }
}

class _ShiftForm extends StatefulWidget {
  const _ShiftForm({required this.repository, this.shift});
  final AttendanceRepository repository;
  final WorkShift? shift;

  @override
  State<_ShiftForm> createState() => _ShiftFormState();
}

class _ShiftFormState extends State<_ShiftForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.shift?.name);
  late final _description =
      TextEditingController(text: widget.shift?.description);
  late final _entries =
      List.generate(2, (i) => TextEditingController(text: _block(i)?.entry));
  late final _exits =
      List.generate(2, (i) => TextEditingController(text: _block(i)?.exit));
  late final _tolerances = List.generate(
      2, (i) => TextEditingController(text: '${_block(i)?.tolerance ?? 0}'));
  late ShiftScheduleKind _kind = widget.shift?.blocks.length == 2
      ? ShiftScheduleKind.split
      : ShiftScheduleKind.continuous;
  late final List<bool> _exitEndsNextDay = List.generate(
    2,
    (i) => _block(i)?.endsNextDay ?? false,
  );
  late final List<bool> _exitEndsNextDayManual = List.generate(
    2,
    (i) => _block(i) != null,
  );
  bool _saving = false;
  String? _error;
  static const _weekdayLabels = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
  late Set<int> _workingWeekdays = Set<int>.from(widget.shift?.workingWeekdays ?? const [1, 2, 3, 4, 5]);

  ShiftBlock? _block(int index) {
    final blocks = widget.shift?.blocks ?? const [];
    return index < blocks.length ? blocks[index] : null;
  }

  @override
  void initState() {
    super.initState();
    for (final controller in [..._entries, ..._exits, ..._tolerances]) {
      controller.addListener(_refreshPreview);
    }
  }

  void _refreshPreview() {
    final count = _kind == ShiftScheduleKind.continuous ? 1 : 2;
    final tolerances = <int>[];
    for (var i = 0; i < count; i++) {
      final value = int.tryParse(_tolerances[i].text.trim());
      if (value == null) {
        setState(() {});
        return;
      }
      tolerances.add(value);
    }
    final auto = resolveShiftBlocks(
      kind: _kind,
      entries: _entries.map((c) => c.text).toList(),
      exits: _exits.map((c) => c.text).toList(),
      tolerances: tolerances,
    );
    if (auto != null) {
      for (var i = 0; i < count; i++) {
        if (!_exitEndsNextDayManual[i]) {
          _exitEndsNextDay[i] = auto[i].endsNextDay;
        }
      }
    }
    setState(() {});
  }

  List<ResolvedShiftBlock>? _resolved() {
    final count = _kind == ShiftScheduleKind.continuous ? 1 : 2;
    final tolerances = <int>[];
    for (var i = 0; i < count; i++) {
      final value = int.tryParse(_tolerances[i].text.trim());
      if (value == null) return null;
      tolerances.add(value);
    }
    return resolveShiftBlocks(
      kind: _kind,
      entries: _entries.map((c) => c.text).toList(),
      exits: _exits.map((c) => c.text).toList(),
      tolerances: tolerances,
      exitEndsNextDay: _exitEndsNextDay,
    );
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _description,
      ..._entries,
      ..._exits,
      ..._tolerances
    ]) {
      controller.removeListener(_refreshPreview);
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final resolved = _resolved();
    if (resolved == null) {
      setState(() => _error =
          'Revise las horas de ingreso y salida; deben seguir un orden válido.');
      return;
    }
    final validation = validateResolvedBlocks(resolved);
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    if (_workingWeekdays.isEmpty) {
      setState(() => _error = 'Seleccione al menos un día laborable del turno.');
      return;
    }
    final result = await widget.repository.saveShift(widget.shift?.id, {
      'name': _name.text.trim(),
      'description':
          _description.text.trim().isEmpty ? null : _description.text.trim(),
      'working_weekdays': _workingWeekdays.toList()..sort(),
      'blocks': resolved.map((block) => block.toShiftBlock().toJson()).toList(),
    });
    if (!mounted) return;
    result.when(
      ok: (_) => Navigator.pop(context, true),
      err: (failure) => setState(() {
        _saving = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final resolved = _resolved();
    final preview = resolved == null ? null : buildShiftSummary(resolved);
    final blockCount = _kind == ShiftScheduleKind.continuous ? 1 : 2;
    return AlertDialog(
      title: Text(widget.shift == null ? 'Nuevo turno' : 'Editar turno'),
      scrollable: true,
      content: SizedBox(
          width: 500,
          child: Form(
            key: _form,
            child: AbsorbPointer(
                absorbing: _saving,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                        controller: _name,
                        maxLength: 200,
                        decoration: const InputDecoration(labelText: 'Nombre'),
                        validator: (value) => value!.trim().isEmpty
                            ? 'Ingrese el nombre.'
                            : null),
                    TextFormField(
                        controller: _description,
                        maxLength: 500,
                        decoration: const InputDecoration(
                            labelText: 'Descripción (opcional)')),
                    const SizedBox(height: 12),
                    Text('Días laborables del turno',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: UiColors.textPrimary)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (var i = 1; i <= 7; i++)
                          FilterChip(
                            label: Text(_weekdayLabels[i - 1]),
                            selected: _workingWeekdays.contains(i),
                            onSelected: (value) => setState(() {
                              if (value) {
                                _workingWeekdays.add(i);
                              } else {
                                _workingWeekdays.remove(i);
                              }
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text('Tipo de horario',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: UiColors.textPrimary)),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(
                          child: _ScheduleKindCard(
                        title: 'Horario continuo',
                        description:
                            'Un solo bloque de ingreso y salida, incluso si cruza la medianoche.',
                        selected: _kind == ShiftScheduleKind.continuous,
                        onTap: () => setState(() {
                          _kind = ShiftScheduleKind.continuous;
                          _exitEndsNextDayManual[1] = false;
                        }),
                      )),
                      const SizedBox(width: 10),
                      Expanded(
                          child: _ScheduleKindCard(
                        title: 'Horario dividido',
                        description:
                            'Dos bloques en el día, por ejemplo mañana y tarde, con descanso intermedio.',
                        selected: _kind == ShiftScheduleKind.split,
                        onTap: () =>
                            setState(() => _kind = ShiftScheduleKind.split),
                      )),
                    ]),
                    for (var i = 0; i < blockCount; i++) ...[
                      const SizedBox(height: 12),
                      _ShiftBlockCard(
                        title: blockCount == 1
                            ? 'Jornada'
                            : (i == 0 ? 'Primera jornada' : 'Segunda jornada'),
                        entryController: _entries[i],
                        exitController: _exits[i],
                        toleranceController: _tolerances[i],
                        exitEndsNextDay: _exitEndsNextDay[i],
                        onExitEndsNextDayChanged: (value) => setState(() {
                          _exitEndsNextDay[i] = value;
                          _exitEndsNextDayManual[i] = true;
                        }),
                      ),
                    ],
                    if (preview != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: UiColors.primarySoft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: UiColors.primaryMuted),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Así será el horario de trabajo',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        color: UiColors.primary)),
                            const SizedBox(height: 8),
                            for (final line in preview.lines)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(line,
                                    style: const TextStyle(
                                        fontSize: 13,
                                        color: UiColors.textSecondary)),
                              ),
                            Text(
                                'Total horas laborales: ${formatTotalHours(preview.totalMinutes)}',
                                style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: UiColors.textPrimary)),
                            if (preview.crossesMidnight) ...[
                              const SizedBox(height: 6),
                              const Text(
                                'El funcionario comienza a trabajar un día y termina al día siguiente.',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: UiColors.primary),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      AttendanceNotice(_error!, error: true),
                    ],
                  ],
                )),
          )),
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

class _ScheduleKindCard extends StatelessWidget {
  const _ScheduleKindCard({
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  final String title, description;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? UiColors.primarySoft : UiColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
              color: selected ? UiColors.primary : UiColors.border,
              width: selected ? 1.5 : 1),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: selected
                            ? UiColors.primary
                            : UiColors.textPrimary)),
                const SizedBox(height: 4),
                Text(description,
                    style: const TextStyle(
                        fontSize: 11,
                        color: UiColors.textSecondary,
                        height: 1.25)),
              ],
            ),
          ),
        ),
      );
}

class _ShiftBlockCard extends StatelessWidget {
  const _ShiftBlockCard({
    required this.title,
    required this.entryController,
    required this.exitController,
    required this.toleranceController,
    required this.exitEndsNextDay,
    required this.onExitEndsNextDayChanged,
  });

  final String title;
  final TextEditingController entryController,
      exitController,
      toleranceController;
  final bool exitEndsNextDay;
  final ValueChanged<bool> onExitEndsNextDayChanged;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: UiColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: UiColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: UiColors.textPrimary)),
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                  child: ScheduleTimeField(
                      controller: entryController,
                      label: 'Hora de ingreso',
                      validator: (value) =>
                          value!.isEmpty ? 'Seleccione la hora.' : null)),
              const SizedBox(width: 12),
              Expanded(
                  child: ScheduleTimeField(
                      controller: exitController,
                      label: 'Hora de salida',
                      validator: (value) =>
                          value!.isEmpty ? 'Seleccione la hora.' : null)),
            ]),
            const SizedBox(height: 8),
            Text('La salida corresponde a',
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: UiColors.textSecondary)),
            const SizedBox(height: 4),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Mismo día')),
                ButtonSegment(value: true, label: Text('Día siguiente')),
              ],
              selected: {exitEndsNextDay},
              style: ButtonStyle(
                visualDensity: VisualDensity.compact,
                textStyle: const WidgetStatePropertyAll(
                    TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
              ),
              onSelectionChanged: (value) =>
                  onExitEndsNextDayChanged(value.first),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: toleranceController,
              decoration: const InputDecoration(
                  labelText: 'Tolerancia de ingreso',
                  suffixText: 'min',
                  isDense: true,
                  border: OutlineInputBorder()),
              keyboardType: TextInputType.number,
              validator: (value) {
                final minutes = int.tryParse(value!.trim());
                return minutes == null || minutes < 0 || minutes > 1440
                    ? 'Ingrese de 0 a 1440 minutos.'
                    : null;
              },
            ),
          ],
        ),
      );
}
