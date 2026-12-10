import 'dart:async';

import 'package:flutter/material.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';
import 'package:rrhh_sipe_sipe/injection/get_it.dart';

/// Búsqueda de funcionario vía `/rrhh/employees-directory`.
class EmployeeDirectoryField extends StatefulWidget {
  const EmployeeDirectoryField({
    super.key,
    this.initial,
    this.onSelected,
    this.enabled = true,
    this.label = 'Funcionario',
  });

  final EmployeeAdmin? initial;
  final ValueChanged<EmployeeAdmin?>? onSelected;
  final bool enabled;
  final String label;

  @override
  State<EmployeeDirectoryField> createState() => _EmployeeDirectoryFieldState();
}

class _EmployeeDirectoryFieldState extends State<EmployeeDirectoryField> {
  final _search = TextEditingController();
  Timer? _debounce;
  EmployeeAdmin? _selected;
  var _options = <EmployeeAdmin>[];
  var _loading = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.initial;
    if (_selected != null) {
      _search.text = _selected!.fullName;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _query(String term) async {
    setState(() => _loading = true);
    final result = await sl<AttendanceRepository>().employeesDirectory(
      page: 1,
      pageSize: 12,
      search: term.trim().isEmpty ? null : term.trim(),
      isActive: true,
    );
    if (!mounted) return;
    result.when(
      ok: (page) => setState(() {
        _options = page.items;
        _loading = false;
      }),
      err: (_) => setState(() {
        _options = const [];
        _loading = false;
      }),
    );
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    if (_selected != null && value != _selected!.fullName) {
      _selected = null;
      widget.onSelected?.call(null);
    }
    _debounce = Timer(const Duration(milliseconds: 320), () {
      if (value.trim().length < 2) {
        setState(() => _options = const []);
        return;
      }
      _query(value);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: _search,
          enabled: widget.enabled,
          decoration: InputDecoration(
            labelText: widget.label,
            border: const OutlineInputBorder(),
            isDense: true,
            suffixIcon: _loading
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : (_selected == null
                    ? const Icon(Icons.search, size: 18)
                    : IconButton(
                        tooltip: 'Quitar selección',
                        onPressed: widget.enabled
                            ? () {
                                _search.clear();
                                setState(() {
                                  _selected = null;
                                  _options = const [];
                                });
                                widget.onSelected?.call(null);
                              }
                            : null,
                        icon: const Icon(Icons.close, size: 18),
                      )),
            helperText: _selected?.documentNumber == null
                ? 'Escriba al menos 2 caracteres para buscar.'
                : 'CI ${_selected!.documentNumber}',
            helperStyle: const TextStyle(color: UiColors.textSecondary, fontSize: 11),
          ),
          validator: (_) =>
              _selected == null ? 'Seleccione un funcionario.' : null,
          onChanged: _onChanged,
        ),
        if (_options.isNotEmpty && _selected == null) ...[
          const SizedBox(height: 6),
          Material(
            elevation: 2,
            borderRadius: BorderRadius.circular(8),
            color: UiColors.surface,
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _options.length,
              separatorBuilder: (_, __) =>
                  const Divider(height: 1, color: UiColors.borderLight),
              itemBuilder: (context, index) {
                final row = _options[index];
                return ListTile(
                  dense: true,
                  title: Text(row.fullName, style: const TextStyle(fontSize: 13)),
                  subtitle: Text(
                    [
                      if (row.documentNumber != null) 'CI ${row.documentNumber}',
                      if (row.unitName != null) row.unitName!,
                    ].join(' · '),
                    style: const TextStyle(fontSize: 11),
                  ),
                  onTap: () {
                    setState(() {
                      _selected = row;
                      _search.text = row.fullName;
                      _options = const [];
                    });
                    widget.onSelected?.call(row);
                  },
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

AttendanceEmployee attendanceEmployeeFromAdmin(EmployeeAdmin admin) =>
    AttendanceEmployee.fromJson({
      'id': admin.id,
      'full_name': admin.fullName,
      'document_number': admin.documentNumber,
      'unit_name': admin.unitName,
      'position_name': admin.positionName,
      'contract_type_name': admin.contractType,
      'is_active': admin.isActive,
    });