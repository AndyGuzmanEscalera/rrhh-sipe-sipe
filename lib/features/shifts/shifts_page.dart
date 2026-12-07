import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:rrhh_repository/rrhh_repository.dart';

import '../../core/auth/permission_guard.dart';
import '../../core/auth/permissions.dart';
import '../../injection/get_it.dart';
import '../../shared/widgets/app_surface.dart';
import '../../shared/widgets/form/schedule_time_field.dart';
import '../app/cubit/app_session_cubit.dart';
import '../attendance/widgets/attendance_common.dart';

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
  bool _busy = true;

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
      ok: (_) => _load(),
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
    final visible = _shifts.where((shift) =>
        '${shift.name} ${shift.description ?? ''}'
            .toLowerCase()
            .contains(_query));
    return AppSurface(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                  width: 300,
                  child: TextField(
                    onChanged: (value) =>
                        setState(() => _query = value.trim().toLowerCase()),
                    decoration: const InputDecoration(
                        labelText: 'Buscar turno',
                        prefixIcon: Icon(Icons.search)),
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
                          Text('${shift.blocks.length} jornada(s)'),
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
  late int _count = widget.shift?.blocks.length == 2 ? 2 : 1;
  late final _nextEntry =
      List.generate(2, (i) => _block(i)?.startsNextDay ?? false);
  late final _nextExit =
      List.generate(2, (i) => _block(i)?.endsNextDay ?? false);
  bool _saving = false;
  String? _error;

  ShiftBlock? _block(int index) {
    final blocks = widget.shift?.blocks ?? const [];
    return index < blocks.length ? blocks[index] : null;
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
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final blocks = [
      for (var i = 0; i < _count; i++)
        ShiftBlock(_entries[i].text, _exits[i].text,
            int.parse(_tolerances[i].text.trim()),
            startsNextDay: _nextEntry[i], endsNextDay: _nextExit[i]),
    ];
    String key(String clock, bool nextDay) => '${nextDay ? 1 : 0}$clock';
    if (blocks.any((block) =>
            key(block.entry, block.startsNextDay)
                .compareTo(key(block.exit, block.endsNextDay)) >=
            0) ||
        (_count == 2 &&
            key(blocks.first.exit, blocks.first.endsNextDay).compareTo(
                    key(blocks.last.entry, blocks.last.startsNextDay)) >=
                0) ||
        (blocks.last.endsNextDay &&
            blocks.last.exit.compareTo(blocks.first.entry) >= 0)) {
      setState(() =>
          _error = 'Ingrese las entradas y salidas en orden cronológico.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await widget.repository.saveShift(widget.shift?.id, {
      'name': _name.text.trim(),
      'description':
          _description.text.trim().isEmpty ? null : _description.text.trim(),
      'blocks': blocks.map((block) => block.toJson()).toList(),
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
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.shift == null ? 'Nuevo turno' : 'Editar turno'),
        scrollable: true,
        content: SizedBox(
            width: 440,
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
                          decoration:
                              const InputDecoration(labelText: 'Nombre'),
                          validator: (value) => value!.trim().isEmpty
                              ? 'Ingrese el nombre.'
                              : null),
                      TextFormField(
                          controller: _description,
                          maxLength: 500,
                          decoration: const InputDecoration(
                              labelText: 'Descripción (opcional)')),
                      DropdownButtonFormField<int>(
                        value: _count,
                        decoration:
                            const InputDecoration(labelText: 'Tipo de jornada'),
                        items: const [
                          DropdownMenuItem(
                              value: 1, child: Text('Una jornada')),
                          DropdownMenuItem(
                              value: 2, child: Text('Dos jornadas')),
                        ],
                        onChanged: (value) => setState(() => _count = value!),
                      ),
                      for (var i = 0; i < _count; i++) ...[
                        const SizedBox(height: 14),
                        if (_count == 2)
                          Text(i == 0 ? 'Primera jornada' : 'Segunda jornada'),
                        Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                  child: ScheduleTimeField(
                                      controller: _entries[i],
                                      label: 'Entrada',
                                      validator: (value) => value!.isEmpty
                                          ? 'Seleccione la hora.'
                                          : null)),
                              const SizedBox(width: 12),
                              Expanded(
                                  child: ScheduleTimeField(
                                      controller: _exits[i],
                                      label: 'Salida',
                                      validator: (value) => value!.isEmpty
                                          ? 'Seleccione la hora.'
                                          : null)),
                            ]),
                        if (i > 0)
                          CheckboxListTile(
                            title: const Text('Entrada al día siguiente'),
                            value: _nextEntry[i],
                            onChanged: (value) =>
                                setState(() => _nextEntry[i] = value!),
                          ),
                        CheckboxListTile(
                          title: const Text('Salida al día siguiente'),
                          value: _nextExit[i],
                          onChanged: (value) =>
                              setState(() => _nextExit[i] = value!),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _tolerances[i],
                          decoration: const InputDecoration(
                              labelText: 'Tolerancia de entrada',
                              suffixText: 'min',
                              isDense: true,
                              border: OutlineInputBorder()),
                          keyboardType: TextInputType.number,
                          validator: (value) {
                            final minutes = int.tryParse(value!.trim());
                            return minutes == null ||
                                    minutes < 0 ||
                                    minutes > 1440
                                ? 'Ingrese de 0 a 1440 minutos.'
                                : null;
                          },
                        ),
                      ],
                      if (_error != null)
                        AttendanceNotice(_error!, error: true),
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
