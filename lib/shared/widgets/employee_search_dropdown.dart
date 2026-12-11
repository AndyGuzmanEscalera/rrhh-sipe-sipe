import 'package:flutter/material.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/shared/employees/employee_search_normalize.dart';

/// Selector compacto con buscador y filtrado local (sin peticiones por tecla).
class EmployeeSearchDropdown extends StatefulWidget {
  const EmployeeSearchDropdown({
    required this.employees,
    this.loading = false,
    this.loadError,
    this.onRefresh,
    this.value,
    this.onChanged,
    this.enabled = true,
    this.label = 'Funcionario',
    this.validator,
    super.key,
  });

  final List<EmployeeAdmin> employees;
  final bool loading;
  final String? loadError;
  final VoidCallback? onRefresh;
  final EmployeeAdmin? value;
  final ValueChanged<EmployeeAdmin?>? onChanged;
  final bool enabled;
  final String label;
  final FormFieldValidator<EmployeeAdmin>? validator;

  @override
  State<EmployeeSearchDropdown> createState() => _EmployeeSearchDropdownState();
}

class _EmployeeSearchDropdownState extends State<EmployeeSearchDropdown> {
  final _menu = MenuController();
  final _query = TextEditingController();
  EmployeeAdmin? _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.value;
  }

  @override
  void didUpdateWidget(covariant EmployeeSearchDropdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value?.id != oldWidget.value?.id) _selected = widget.value;
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _select(FormFieldState<EmployeeAdmin> field, EmployeeAdmin? value) {
    _menu.close();
    setState(() => _selected = value);
    field.didChange(value);
    widget.onChanged?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final failed = widget.loadError?.isNotEmpty == true;
    return FormField<EmployeeAdmin>(
      initialValue: _selected,
      validator: (_) => (widget.validator ??
          (value) =>
              value == null ? 'Seleccione un funcionario.' : null)(_selected),
      builder: (field) => LayoutBuilder(builder: (context, constraints) {
        final width = constraints.maxWidth.clamp(0.0, 420.0).toDouble();
        return MenuAnchor(
          controller: _menu,
          onClose: _query.clear,
          style: const MenuStyle(
            maximumSize: WidgetStatePropertyAll(Size.fromWidth(420)),
          ),
          menuChildren: [
            SizedBox(
              width: width,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.loading) const LinearProgressIndicator(),
                    if (failed) ...[
                      const Text(
                          'No se pudo cargar la información de funcionarios.'),
                    ],
                    if (failed &&
                        widget.employees.isEmpty &&
                        widget.onRefresh != null)
                      IconButton(
                          tooltip: 'Recargar listado',
                          onPressed: widget.loading ? null : widget.onRefresh,
                          icon: const Icon(Icons.refresh)),
                    if (!widget.loading &&
                        (widget.employees.isNotEmpty || !failed)) ...[
                      TextField(
                        controller: _query,
                        autofocus: true,
                        decoration: InputDecoration(
                          suffixIcon: widget.onRefresh == null
                              ? null
                              : IconButton(
                                  tooltip: 'Recargar listado',
                                  onPressed: widget.onRefresh,
                                  icon: const Icon(Icons.refresh),
                                ),
                          labelText: 'Buscar por nombre, apellido o CI',
                          prefixIcon: const Icon(Icons.search),
                        ),
                        onSubmitted: (query) {
                          final matches =
                              filterAndSortEmployees(widget.employees, query);
                          if (matches.isNotEmpty) _select(field, matches.first);
                        },
                      ),
                      ValueListenableBuilder(
                        valueListenable: _query,
                        builder: (context, value, _) {
                          final rows = filterAndSortEmployees(
                              widget.employees, value.text);
                          if (rows.isEmpty) {
                            return const Padding(
                              padding: EdgeInsets.all(12),
                              child: Text('Sin coincidencias.'),
                            );
                          }
                          return SizedBox(
                            height: (rows.length * 56.0)
                                .clamp(56.0, 224.0)
                                .toDouble(),
                            child: ListView.builder(
                              primary: false,
                              itemCount: rows.length,
                              itemBuilder: (context, index) {
                                final row = rows[index];
                                return MenuItemButton(
                                  onPressed: () => _select(field, row),
                                  child: SizedBox(
                                      width: (width - 56)
                                          .clamp(0.0, width)
                                          .toDouble(),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(row.fullName,
                                              overflow: TextOverflow.ellipsis),
                                          Text(
                                              [
                                                if (row.documentNumber != null)
                                                  'CI ${row.documentNumber}',
                                                if (row.positionName != null)
                                                  row.positionName!,
                                              ].join(' · '),
                                              overflow: TextOverflow.ellipsis),
                                        ],
                                      )),
                                );
                              },
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
          builder: (context, controller, _) => InputDecorator(
            decoration: InputDecoration(
                labelText: widget.label, errorText: field.errorText),
            child: Row(
              children: [
                Expanded(
                  child: TextButton(
                    style:
                        TextButton.styleFrom(alignment: Alignment.centerLeft),
                    onPressed: widget.enabled
                        ? () => controller.isOpen
                            ? controller.close()
                            : controller.open()
                        : null,
                    child: Row(children: [
                      Expanded(
                          child: Text(
                              _selected?.fullName ??
                                  'Seleccione un funcionario',
                              overflow: TextOverflow.ellipsis)),
                      const Icon(Icons.arrow_drop_down),
                    ]),
                  ),
                ),
                if (_selected != null)
                  IconButton(
                    tooltip: 'Quitar selección',
                    onPressed:
                        widget.enabled ? () => _select(field, null) : null,
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
          ),
        );
      }),
    );
  }
}
