import 'package:flutter/material.dart';
import 'package:rrhh_repository/rrhh_repository.dart';

import 'shift_role_editor_state.dart';
import 'shift_role_weekdays.dart';

Future<void> showShiftRoleSlotDialog({
  required BuildContext context,
  required ShiftRoleEditorSlot slot,
  required List<WorkShift> workShifts,
  required VoidCallback onChanged,
}) =>
    showDialog<void>(
      context: context,
      useRootNavigator: true,
      builder: (context) => _ShiftRoleSlotDialog(
        slot: slot,
        workShifts: workShifts,
        onChanged: onChanged,
      ),
    );

class _ShiftRoleSlotDialog extends StatefulWidget {
  const _ShiftRoleSlotDialog({
    required this.slot,
    required this.workShifts,
    required this.onChanged,
  });

  final ShiftRoleEditorSlot slot;
  final List<WorkShift> workShifts;
  final VoidCallback onChanged;

  @override
  State<_ShiftRoleSlotDialog> createState() => _ShiftRoleSlotDialogState();
}

class _ShiftRoleSlotDialogState extends State<_ShiftRoleSlotDialog> {
  late final TextEditingController _labelController;
  late String _workShiftId;
  late int _workingMask;
  late int _restMask;

  @override
  void initState() {
    super.initState();
    _labelController = TextEditingController(text: widget.slot.label);
    _workShiftId = widget.slot.workShiftId;
    _workingMask = widget.slot.workingWeekdays;
    _restMask = widget.slot.restWeekdays;
  }

  @override
  void dispose() {
    _labelController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shifts = widget.workShifts;
    if (!shifts.any((s) => s.id == _workShiftId)) {
      _workShiftId = shifts.first.id;
    }
    return AlertDialog(
      title: const Text('Horario en el rol'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                decoration: const InputDecoration(labelText: 'Nombre visible en la cuadrícula'),
                controller: _labelController,
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: _workShiftId,
                decoration: const InputDecoration(labelText: 'Horario (catálogo RRHH)'),
                items: [
                  for (final shift in shifts)
                    DropdownMenuItem(
                      value: shift.id,
                      child: Text(
                        '${shift.name} · ${shift.blocks.map((b) => b.hours).join(', ')}',
                      ),
                    ),
                ],
                onChanged: (v) => setState(() {
                  _workShiftId = v ?? _workShiftId;
                  final shift = shifts.firstWhere((s) => s.id == _workShiftId);
                  if (_labelController.text.trim().isEmpty) {
                    _labelController.text = shift.name;
                  }
                }),
              ),
              const SizedBox(height: 8),
              ExpansionTile(
                title: const Text('Repetir horario semanalmente'),
                subtitle: const Text(
                  'Opcional. Sin días seleccionados, planifique fecha por fecha en la cuadrícula.',
                ),
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Días laborables del patrón'),
                  ),
                  Wrap(
                    spacing: 4,
                    children: [
                      for (var index = 0; index < 7; index++)
                        FilterChip(
                          label: Text(shiftRoleWeekdayShort[index]),
                          selected: (_workingMask & (1 << index)) != 0,
                          onSelected: (on) => setState(() {
                            _workingMask = toggleWeekdayMask(_workingMask, index, on);
                            if (on) _restMask = toggleWeekdayMask(_restMask, index, false);
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Descansos del patrón'),
                  ),
                  Wrap(
                    spacing: 4,
                    children: [
                      for (var index = 0; index < 7; index++)
                        FilterChip(
                          label: Text(shiftRoleWeekdayShort[index]),
                          selected: (_restMask & (1 << index)) != 0,
                          onSelected: (on) => setState(() {
                            _restMask = toggleWeekdayMask(_restMask, index, on);
                            if (on) _workingMask = toggleWeekdayMask(_workingMask, index, false);
                          }),
                        ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () {
            final label = _labelController.text.trim();
            widget.slot.label = label.isEmpty ? widget.slot.label : label;
            widget.slot.workShiftId = _workShiftId;
            widget.slot.workingWeekdays = _workingMask;
            widget.slot.restWeekdays = _restMask;
            widget.onChanged();
            Navigator.pop(context);
          },
          child: const Text('Aplicar'),
        ),
      ],
    );
  }
}