import 'package:flutter/material.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';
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
  final _fieldController = TextEditingController();
  final _focusNode = FocusNode();
  EmployeeAdmin? _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.value;
    if (_selected != null) {
      _fieldController.text = _selected!.fullName;
    }
  }

  @override
  void dispose() {
    _fieldController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant EmployeeSearchDropdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value?.id != _selected?.id) {
      _selected = widget.value;
      final text = _selected?.fullName ?? '';
      if (_fieldController.text != text) {
        _fieldController.text = text;
      }
    }
  }

  void _clear(FormFieldState<EmployeeAdmin> state) {
    setState(() => _selected = null);
    _fieldController.clear();
    state.didChange(null);
    widget.onChanged?.call(null);
  }

  @override
  Widget build(BuildContext context) {
    final blocked = !widget.enabled || (widget.loading && widget.employees.isEmpty);
    return FormField<EmployeeAdmin>(
      initialValue: _selected,
      validator: widget.validator ??
          (_) => _selected == null ? 'Seleccione un funcionario.' : null,
      builder: (state) {
        return RawAutocomplete<EmployeeAdmin>(
          textEditingController: _fieldController,
          focusNode: _focusNode,
          optionsBuilder: (query) {
            if (widget.loadError?.isNotEmpty == true) {
              return const Iterable<EmployeeAdmin>.empty();
            }
            if (blocked) return const Iterable<EmployeeAdmin>.empty();
            return filterAndSortEmployees(widget.employees, query.text);
          },
          displayStringForOption: (option) => option.fullName,
          onSelected: (option) {
            setState(() {
              _selected = option;
              _fieldController.text = option.fullName;
            });
            state.didChange(option);
            widget.onChanged?.call(option);
          },
          fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
            return TextFormField(
              controller: controller,
              focusNode: focusNode,
              enabled: !blocked,
              decoration: InputDecoration(
                labelText: widget.label,
                border: const OutlineInputBorder(),
                isDense: true,
                errorText: state.errorText,
                suffixIcon: widget.loading && widget.employees.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : (_selected == null
                        ? const Icon(Icons.arrow_drop_down, size: 22)
                        : IconButton(
                            tooltip: 'Quitar selección',
                            onPressed:
                                blocked ? null : () => _clear(state),
                            icon: const Icon(Icons.close, size: 18),
                          )),
                helperText: _helperText(),
                helperMaxLines: 2,
                helperStyle: const TextStyle(
                  color: UiColors.textSecondary,
                  fontSize: 11,
                ),
              ),
              onChanged: (text) {
                if (_selected != null && text != _selected!.fullName) {
                  setState(() => _selected = null);
                  state.didChange(null);
                  widget.onChanged?.call(null);
                }
              },
            );
          },
          optionsViewBuilder: (context, onSelected, options) {
            if (widget.loadError?.isNotEmpty == true) {
              return _optionsPanel(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.loadError!,
                        style: const TextStyle(
                          color: UiColors.danger,
                          fontSize: 12,
                        ),
                      ),
                      if (widget.onRefresh != null)
                        TextButton.icon(
                          onPressed: widget.onRefresh,
                          icon: const Icon(Icons.refresh, size: 16),
                          label: const Text('Actualizar listado'),
                        ),
                    ],
                  ),
                ),
              );
            }
            final list = options.toList();
            if (list.isEmpty) {
              return _optionsPanel(
                child: const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    'Sin coincidencias.',
                    style: TextStyle(fontSize: 12, color: UiColors.textMuted),
                  ),
                ),
              );
            }
            return _optionsPanel(
              child: Scrollbar(
                thumbVisibility: list.length > 6,
                child: ListView.builder(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  itemCount: list.length,
                  itemBuilder: (context, index) {
                    final row = list[index];
                    return ListTile(
                      dense: true,
                      title: Text(
                        row.fullName,
                        style: const TextStyle(fontSize: 13),
                      ),
                      subtitle: Text(
                        [
                          if (row.documentNumber != null)
                            'CI ${row.documentNumber}',
                          if (row.positionName != null) row.positionName!,
                        ].join(' · '),
                        style: const TextStyle(fontSize: 11),
                      ),
                      onTap: () => onSelected(row),
                    );
                  },
                ),
              ),
            );
          },
        );
      },
    );
  }

  String? _helperText() {
    if (widget.loading && widget.employees.isEmpty) {
      return 'Cargando funcionarios…';
    }
    if (widget.loadError?.isNotEmpty == true) {
      return 'No se pudo cargar el directorio.';
    }
    if (_selected?.documentNumber != null) {
      final parts = <String>['CI ${_selected!.documentNumber}'];
      if (_selected!.positionName != null) {
        parts.add(_selected!.positionName!);
      }
      return parts.join(' · ');
    }
    if (widget.employees.isEmpty && !widget.loading) {
      return 'No hay funcionarios disponibles.';
    }
    return '${widget.employees.length} funcionarios · escriba para filtrar.';
  }

  Widget _optionsPanel({required Widget child}) {
    return Align(
      alignment: Alignment.topLeft,
      child: Material(
        elevation: 4,
        color: UiColors.surface,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 260, maxWidth: 420),
          child: child,
        ),
      ),
    );
  }
}