import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';
import '../../../shared/widgets/form/schedule_time_field.dart';

/// Datos capturados en el diálogo de jornada institucional.
class SpecialScheduleFormData {
  const SpecialScheduleFormData({
    required this.date,
    required this.reason,
    required this.split,
    required this.entryTime,
    required this.exitTime,
    this.secondEntryTime,
    this.secondExitTime,
    required this.entryTolerance,
    required this.secondEntryTolerance,
    this.shiftIds = const [],
  });

  final DateTime date;
  final String reason;
  final bool split;
  final String entryTime;
  final String exitTime;
  final String? secondEntryTime;
  final String? secondExitTime;
  final int entryTolerance;
  final int secondEntryTolerance;
  final List<String> shiftIds;
}

/// Abre el diálogo de alta/edición de una jornada institucional.
/// Devuelve null si el usuario cancela.
Future<SpecialScheduleFormData?> showSpecialScheduleForm(
  BuildContext context, {
  SpecialSchedule? current,
  List<WorkShift> shifts = const [],
}) =>
    showDialog<SpecialScheduleFormData>(
      context: context,
      builder: (context) =>
          SpecialScheduleFormDialog(current: current, shifts: shifts),
    );

class SpecialScheduleFormDialog extends StatefulWidget {
  const SpecialScheduleFormDialog({this.current, this.shifts = const [], super.key});

  final SpecialSchedule? current;
  final List<WorkShift> shifts;

  @override
  State<SpecialScheduleFormDialog> createState() =>
      _SpecialScheduleFormDialogState();
}

class _SpecialScheduleFormDialogState extends State<SpecialScheduleFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late DateTime _date;
  late TextEditingController _reason;
  late TextEditingController _entry;
  late TextEditingController _exit;
  late TextEditingController _secondEntry;
  late TextEditingController _secondExit;
  late TextEditingController _entryTolerance;
  late TextEditingController _secondEntryTolerance;
  bool _split = false;
  final _shiftIds = <String>{};

  @override
  void initState() {
    super.initState();
    final current = widget.current;
    _date = current?.date ?? DateTime.now();
    _reason = TextEditingController(text: current?.reason ?? '');
    _entry = TextEditingController(text: current?.entryTime ?? '08:00');
    _exit = TextEditingController(text: current?.exitTime ?? '18:00');
    _secondEntry =
        TextEditingController(text: current?.secondEntryTime ?? '14:00');
    _secondExit =
        TextEditingController(text: current?.secondExitTime ?? '18:00');
    _entryTolerance =
        TextEditingController(text: '${current?.entryTolerance ?? 0}');
    _secondEntryTolerance =
        TextEditingController(text: '${current?.secondEntryTolerance ?? 0}');
    _split = current?.isSplit ?? false;
    _shiftIds.addAll(current?.shiftIds ?? const []);
  }

  @override
  void dispose() {
    _reason.dispose();
    _entry.dispose();
    _exit.dispose();
    _secondEntry.dispose();
    _secondExit.dispose();
    _entryTolerance.dispose();
    _secondEntryTolerance.dispose();
    super.dispose();
  }

  String? _validateTime(String? value, String label) {
    final text = (value ?? '').trim();
    if (!RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(text)) {
      return 'Ingrese la $label en formato HH:mm.';
    }
    return null;
  }

  String? _validateTolerance(String? value) {
    final parsed = int.tryParse((value ?? '').trim());
    return parsed == null || parsed < 0 || parsed > 1440
        ? 'Use minutos entre 0 y 1440.'
        : null;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final entry = _entry.text.trim();
    final exit = _exit.text.trim();
    final secondEntry = _split ? _secondEntry.text.trim() : null;
    final secondExit = _split ? _secondExit.text.trim() : null;
    if (entry.compareTo(exit) >= 0) {
      _showError('La salida debe ser posterior al ingreso.');
      return;
    }
    if (_split) {
      if (secondEntry!.compareTo(exit) <= 0) {
        _showError('El segundo ingreso debe ser posterior a la salida.');
        return;
      }
      if (secondExit!.compareTo(secondEntry) <= 0) {
        _showError('La segunda salida debe ser posterior al segundo ingreso.');
        return;
      }
    }
    Navigator.pop(
      context,
      SpecialScheduleFormData(
        date: _date,
        reason: _reason.text.trim(),
        split: _split,
        entryTime: entry,
        exitTime: exit,
        secondEntryTime: secondEntry,
        secondExitTime: secondExit,
        entryTolerance: int.parse(_entryTolerance.text),
        secondEntryTolerance:
            _split ? int.parse(_secondEntryTolerance.text) : 0,
        shiftIds: _shiftIds.toList(),
      ),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.current == null
          ? 'Nueva jornada institucional'
          : 'Editar jornada institucional'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Fecha'),
                  subtitle: Text(
                    '${_date.year.toString().padLeft(4, '0')}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}',
                  ),
                  trailing: const Icon(Icons.calendar_today_outlined, size: 18),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) setState(() => _date = picked);
                  },
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _reason,
                  maxLength: 300,
                  decoration: const InputDecoration(
                    labelText: 'Motivo',
                    helperText:
                        'Motivo institucional de la jornada especial (obligatorio)',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => (value ?? '').trim().isEmpty
                      ? 'El motivo es obligatorio.'
                      : null,
                ),
                const SizedBox(height: 12),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Un turno')),
                    ButtonSegment(value: true, label: Text('Dos turnos')),
                  ],
                  selected: {_split},
                  onSelectionChanged: (values) =>
                      setState(() => _split = values.first),
                ),
                if (widget.shifts.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const Text('Ámbito por turno',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Text(
                    _shiftIds.isEmpty
                        ? 'Sin selección: aplica a todos los turnos.'
                        : 'Solo aplica a los turnos seleccionados.',
                    style: const TextStyle(
                        fontSize: 12, color: UiColors.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final shift in widget.shifts)
                        FilterChip(
                          label: Text(shift.name),
                          selected: _shiftIds.contains(shift.id),
                          onSelected: (selected) => setState(() {
                            if (selected) {
                              _shiftIds.add(shift.id);
                            } else {
                              _shiftIds.remove(shift.id);
                            }
                          }),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                    child: ScheduleTimeField(
                      controller: _entry,
                      label: 'Ingreso',
                      validator: (value) =>
                          _validateTime(value, 'hora de ingreso'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ScheduleTimeField(
                      controller: _exit,
                      label: 'Salida',
                      validator: (value) =>
                          _validateTime(value, 'hora de salida'),
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
                _ToleranceRow(
                  label: 'Tolerancia ingreso',
                  controller: _entryTolerance,
                  validator: _validateTolerance,
                ),
                if (_split) ...[
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: ScheduleTimeField(
                        controller: _secondEntry,
                        label: 'Segundo ingreso',
                        validator: (value) =>
                            _validateTime(value, 'hora de segundo ingreso'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ScheduleTimeField(
                        controller: _secondExit,
                        label: 'Segunda salida',
                        validator: (value) =>
                            _validateTime(value, 'hora de segunda salida'),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  _ToleranceRow(
                    label: 'Tolerancia segundo ingreso',
                    controller: _secondEntryTolerance,
                    validator: _validateTolerance,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Guardar')),
      ],
    );
  }
}

class _ToleranceRow extends StatelessWidget {
  const _ToleranceRow(
      {required this.label, required this.controller, required this.validator});

  final String label;
  final TextEditingController controller;
  final String? Function(String?) validator;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: '$label (min)',
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        validator: validator,
      );
}
