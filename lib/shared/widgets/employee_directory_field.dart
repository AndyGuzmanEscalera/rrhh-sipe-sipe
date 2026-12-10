import 'package:flutter/material.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/injection/get_it.dart';
import 'package:rrhh_sipe_sipe/shared/employees/employee_directory_service.dart';

import 'employee_search_dropdown.dart';

/// Campo de selección de funcionario con filtrado local.
class EmployeeDirectoryField extends StatefulWidget {
  const EmployeeDirectoryField({
    super.key,
    this.initial,
    this.onSelected,
    this.enabled = true,
    this.label = 'Funcionario',
    this.includeEmployees = const [],
    this.onRefresh,
    this.directory,
  });

  final EmployeeAdmin? initial;
  final ValueChanged<EmployeeAdmin?>? onSelected;
  final bool enabled;
  final String label;
  final List<EmployeeAdmin> includeEmployees;
  final VoidCallback? onRefresh;
  final EmployeeDirectoryService? directory;

  @override
  State<EmployeeDirectoryField> createState() => _EmployeeDirectoryFieldState();
}

class _EmployeeDirectoryFieldState extends State<EmployeeDirectoryField> {
  EmployeeDirectoryService get _directory =>
      widget.directory ?? sl<EmployeeDirectoryService>();

  @override
  void initState() {
    super.initState();
    _directory.ensureLoaded(sl<AttendanceRepository>());
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _directory.catalog,
      builder: (context, _) => EmployeeSearchDropdown(
        employees: _directory.itemsIncluding(widget.includeEmployees),
        loading: _directory.catalog.loading,
        loadError:
            _directory.catalog.error.isEmpty ? null : _directory.catalog.error,
        onRefresh: widget.onRefresh ??
            () => _directory.refresh(sl<AttendanceRepository>()),
        value: widget.initial,
        enabled: widget.enabled,
        label: widget.label,
        onChanged: widget.onSelected,
      ),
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

EmployeeAdmin employeeAdminFromAttendance(AttendanceEmployee employee) {
  final parts = employee.name.trim().split(RegExp(r'\s+'));
  final first = parts.isNotEmpty ? parts.first : employee.name;
  final last = parts.length > 1 ? parts.sublist(1).join(' ') : '';
  final now = DateTime.now();
  return EmployeeAdmin(
    id: employee.id,
    firstName: first,
    lastName: last,
    documentNumber: employee.document,
    isActive: employee.isActive,
    createdAt: now,
    updatedAt: now,
  );
}

EmployeeAdmin employeeAdminFromExitSlip(AdminExitSlip slip) {
  final parts = (slip.employeeName ?? '').trim().split(RegExp(r'\s+'));
  final first = parts.isNotEmpty ? parts.first : (slip.employeeName ?? slip.employeeId);
  final last = parts.length > 1 ? parts.sublist(1).join(' ') : '';
  final now = DateTime.now();
  return EmployeeAdmin(
    id: slip.employeeId,
    firstName: first,
    lastName: last,
    documentNumber: slip.employeeCi,
    contractType: slip.contractType,
    isActive: false,
    createdAt: now,
    updatedAt: now,
  );
}