import 'package:flutter/material.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/l10n/rrhh_format.dart';
import 'package:rrhh_sipe_sipe/shared/employees/employee_search_normalize.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/form/app_form_field_style.dart';

/// ComboBox con búsqueda y selección múltiple de funcionarios (sin filtro por unidad).
class ShiftRoleEmployeeMultiField extends StatefulWidget {
  const ShiftRoleEmployeeMultiField({
    super.key,
    required this.employees,
    required this.selectedIds,
    required this.onSelectionChanged,
    required this.enabled,
    this.requiresShiftMessage,
  });

  final List<EmployeeAdmin> employees;
  final Set<String> selectedIds;
  final ValueChanged<Set<String>> onSelectionChanged;
  final bool enabled;
  final String? requiresShiftMessage;

  @override
  State<ShiftRoleEmployeeMultiField> createState() => _ShiftRoleEmployeeMultiFieldState();
}

class _ShiftRoleEmployeeMultiFieldState extends State<ShiftRoleEmployeeMultiField> {
  final _menu = MenuController();
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  List<EmployeeAdmin> get _sorted =>
      List<EmployeeAdmin>.of(widget.employees)..sort(
          (a, b) => normalizeEmployeeSearchText(a.fullName)
              .compareTo(normalizeEmployeeSearchText(b.fullName)),
        );

  void _toggle(String id, bool on) {
    final next = Set<String>.of(widget.selectedIds);
    if (on) {
      next.add(id);
    } else {
      next.remove(id);
    }
    widget.onSelectionChanged(next);
  }

  EmployeeAdmin? _byId(String id) {
    for (final e in widget.employees) {
      if (e.id == id) return e;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final blocked = widget.requiresShiftMessage != null;
    final matches = filterAndSortEmployees(_sorted, _query.text);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MenuAnchor(
          controller: _menu,
          onClose: () => _query.clear(),
          style: MenuStyle(
            maximumSize: WidgetStatePropertyAll(
              Size(MediaQuery.sizeOf(context).width.clamp(280, 480), 360),
            ),
          ),
          menuChildren: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: _query,
                    autofocus: true,
                    decoration: const InputDecoration(
                      isDense: true,
                      labelText: 'Buscar por nombre, apellido o CI',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 260,
                    width: 420,
                    child: matches.isEmpty
                        ? const Center(child: Text('Sin resultados'))
                        : ListView.builder(
                            primary: false,
                            itemCount: matches.length,
                            itemBuilder: (context, index) {
                              final employee = matches[index];
                              final checked = widget.selectedIds.contains(employee.id);
                              return CheckboxListTile(
                                dense: true,
                                value: checked,
                                onChanged: (v) => _toggle(employee.id, v == true),
                                title: Text(employee.fullName),
                                subtitle: Text(
                                  [
                                    employee.documentNumber,
                                    employee.unitName,
                                  ].whereType<String>().join(' · '),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ],
          builder: (context, controller, child) {
            return InkWell(
              onTap: blocked
                  ? null
                  : () {
                      if (controller.isOpen) {
                        controller.close();
                      } else {
                        controller.open();
                      }
                    },
              borderRadius: BorderRadius.circular(12),
              child: InputDecorator(
                decoration: AppFormFieldStyle.dropdownDecoration(
                  label: 'Funcionarios',
                ).copyWith(
                  enabled: widget.enabled && !blocked,
                  suffixIcon: const Icon(Icons.search_rounded),
                  helperText: blocked ? widget.requiresShiftMessage : null,
                ),
                child: Text(
                  widget.selectedIds.isEmpty
                      ? 'Buscar y seleccionar funcionarios'
                      : RrhhFormat.plural(
                          widget.selectedIds.length,
                          'funcionario seleccionado',
                          'funcionarios seleccionados',
                        ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppFormFieldStyle.fieldText.copyWith(
                    color: widget.selectedIds.isEmpty
                        ? AppFormFieldStyle.fieldText.color?.withOpacity(0.55)
                        : AppFormFieldStyle.fieldText.color,
                  ),
                ),
              ),
            );
          },
        ),
        if (widget.selectedIds.isNotEmpty)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 72),
            child: SingleChildScrollView(
              child: Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (final id in widget.selectedIds)
                    InputChip(
                      label: Text(
                        _byId(id)?.fullName ?? id,
                        overflow: TextOverflow.ellipsis,
                      ),
                      visualDensity: VisualDensity.compact,
                      onDeleted: widget.enabled
                          ? () => _toggle(id, false)
                          : null,
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}