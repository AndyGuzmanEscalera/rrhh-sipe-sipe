import 'package:flutter/material.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/l10n/rrhh_format.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';
import 'package:rrhh_sipe_sipe/features/administration/basic_data/employees/upsert_employees/helpers/employee_shift_labels.dart';

import 'shift_role_editor_state.dart';

/// Agrega un horario del catálogo al borrador del rol (misma entidad que usa la API).
void addCatalogShiftToDraft(ShiftRoleEditorDraft draft, WorkShift shift) {
  if (draft.slots.any((s) => s.workShiftId == shift.id)) return;
  draft.slots.add(
    ShiftRoleEditorSlot(
      clientKey: draft.newSlotKey(),
      workShiftId: shift.id,
      label: shift.name,
    ),
  );
}

/// Selector de horarios embebido en el diálogo principal (sin ventanas adicionales).
class ShiftRoleCatalogPicker extends StatefulWidget {
  const ShiftRoleCatalogPicker({
    super.key,
    required this.catalog,
    required this.draft,
    required this.readOnly,
    required this.onChanged,
    this.loadError,
    this.loading = false,
    this.onRetry,
    this.onRemoveSlot,
    this.onEditSlot,
    this.slotColor,
  });

  final List<WorkShift> catalog;
  final ShiftRoleEditorDraft draft;
  final bool readOnly;
  final VoidCallback onChanged;
  final String? loadError;
  final bool loading;
  final VoidCallback? onRetry;
  final void Function(ShiftRoleEditorSlot slot)? onRemoveSlot;
  final void Function(ShiftRoleEditorSlot slot)? onEditSlot;
  final Color Function(String slotClientKey)? slotColor;

  @override
  State<ShiftRoleCatalogPicker> createState() => _ShiftRoleCatalogPickerState();
}

class _ShiftRoleCatalogPickerState extends State<ShiftRoleCatalogPicker> {
  String _query = '';

  Set<String> get _includedIds =>
      widget.draft.slots.map((s) => s.workShiftId).toSet();

  List<WorkShift> get _available {
    final base = employeeShiftDropdownOptions(catalog: widget.catalog)
        .where((s) => !_includedIds.contains(s.id));
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return base.toList();
    return base
        .where((s) {
          final haystack =
              '${s.name} ${employeeShiftScheduleSummary(s)}'.toLowerCase();
          return haystack.contains(q);
        })
        .toList();
  }

  void _add(WorkShift shift) {
    addCatalogShiftToDraft(widget.draft, shift);
    widget.onChanged();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (widget.loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: LinearProgressIndicator(),
      );
    }

    if (widget.loadError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.loadError!, style: const TextStyle(color: UiColors.danger)),
          if (widget.onRetry != null)
            TextButton.icon(
              onPressed: widget.onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar carga de horarios'),
            ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.draft.slots.isNotEmpty) ...[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final slot in widget.draft.slots)
                InputChip(
                  avatar: CircleAvatar(
                    radius: 8,
                    backgroundColor: widget.slotColor?.call(slot.clientKey) ??
                        Theme.of(context).colorScheme.primary,
                  ),
                  label: Text(slot.label, overflow: TextOverflow.ellipsis),
                  onPressed: widget.readOnly ? null : () => widget.onEditSlot?.call(slot),
                  deleteIcon: widget.readOnly ? null : const Icon(Icons.close, size: 18),
                  onDeleted: widget.readOnly
                      ? null
                      : () => widget.onRemoveSlot?.call(slot),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            RrhhFormat.plural(
              widget.draft.slots.length,
              'horario en el rol',
              'horarios en el rol',
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
        ],
        if (!widget.readOnly) ...[
          TextField(
            decoration: const InputDecoration(
              isDense: true,
              labelText: 'Buscar horario',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 8),
          if (widget.catalog.isEmpty)
            const Text('No hay horarios en el catálogo de RRHH.')
          else if (_available.isEmpty)
            const Text('Todos los horarios del catálogo ya están en este rol.')
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 160),
              child: Material(
                type: MaterialType.transparency,
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _available.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final shift = _available[index];
                    return ListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      title: Text(shift.name, style: const TextStyle(fontSize: 14)),
                      subtitle: Text(
                        employeeShiftScheduleSummary(shift),
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: TextButton(
                        onPressed: () => _add(shift),
                        child: const Text('Agregar'),
                      ),
                      onTap: () => _add(shift),
                    );
                  },
                ),
              ),
            ),
        ] else if (widget.draft.slots.isEmpty)
          const Text('Sin horarios en este rol.'),
      ],
    );
  }
}