import 'package:flutter/material.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/util/form/controllers/controllers.dart';
import 'package:rrhh_sipe_sipe/core/util/form/models/form_option.dart';
import 'package:rrhh_sipe_sipe/features/administration/basic_data/employees/upsert_employees/helpers/employee_shift_labels.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/form/app_dropdown.dart';

List<FormOption<WorkShift>> shiftRoleWorkShiftOptions(List<WorkShift> catalog) {
  var index = 0;
  return employeeShiftDropdownOptions(catalog: catalog).map((shift) {
    index++;
    final blocks = shift.blocks;
    final hours = blocks.isEmpty
        ? ''
        : '${blocks.first.entry.substring(0, 5)}–${blocks.last.exit.substring(0, 5)}';
    return FormOption<WorkShift>(
      id: index,
      text: shift.name,
      value: shift,
      description: hours.isEmpty ? employeeShiftScheduleSummary(shift) : hours,
      keywords: [shift.name, hours],
    );
  }).toList();
}

FormOption<WorkShift>? shiftRoleOptionForWorkShift(
  List<FormOption<WorkShift>> options,
  WorkShift? shift,
) {
  if (shift == null) return null;
  for (final option in options) {
    if (option.value?.id == shift.id) return option;
  }
  return null;
}

/// ComboBox con búsqueda para un único horario de trabajo.
class ShiftRoleShiftDropdown extends StatelessWidget {
  const ShiftRoleShiftDropdown({
    super.key,
    required this.controller,
    required this.catalog,
    required this.enabled,
    required this.onSelected,
    this.loadError,
    this.loading = false,
    this.onRetry,
    this.legacyMultipleNote,
  });

  final ControllerFieldDropdown<WorkShift> controller;
  final List<WorkShift> catalog;
  final bool enabled;
  final ValueChanged<WorkShift> onSelected;
  final String? loadError;
  final bool loading;
  final VoidCallback? onRetry;
  final String? legacyMultipleNote;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const LinearProgressIndicator();
    }
    if (loadError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(loadError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          if (onRetry != null)
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
        ],
      );
    }

    final options = shiftRoleWorkShiftOptions(catalog);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppDropdown<WorkShift>(
          controller: controller,
          items: options,
          label: 'Horario de trabajo',
          hint: 'Seleccione un horario',
          searchHint: 'Buscar horario',
          emptyItemsMessage: 'No hay horarios en el catálogo.',
          enabled: enabled && options.isNotEmpty,
          onChanged: (option) {
            final shift = option.value;
            if (shift != null) onSelected(shift);
          },
        ),
        if (legacyMultipleNote != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              legacyMultipleNote!,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}