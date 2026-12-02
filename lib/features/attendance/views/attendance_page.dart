import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/auth/permission_guard.dart';
import 'package:rrhh_sipe_sipe/core/auth/permissions.dart';
import 'package:rrhh_sipe_sipe/core/routes.dart';
import 'package:rrhh_sipe_sipe/injection/get_it.dart';
import '../widgets/attendance_common.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/employee_photo_avatar.dart';
import 'employee_attendance_report.dart';

class AttendancePage extends StatelessWidget {
  const AttendancePage({this.employeeId, super.key});
  final String? employeeId;

  @override
  Widget build(BuildContext context) => PermissionGuard(
      permission: Permissions.attendanceRead,
      child: employeeId == null
          ? const AttendanceEmployeeList()
          : EmployeeAttendanceReport(
              key: ValueKey(employeeId), employeeId: employeeId!));
}

/// Listado compacto que usa únicamente el catálogo paginado de Correspondencia.
class AttendanceEmployeeList extends StatefulWidget {
  const AttendanceEmployeeList({super.key});

  @override
  State<AttendanceEmployeeList> createState() => _AttendanceEmployeeListState();
}

class _AttendanceEmployeeListState extends State<AttendanceEmployeeList> {
  static const _pageSize = 20;
  static const _sourcePageSize = 100;
  final List<EmployeeAdmin> _employees = [];
  String _query = '';
  String? _contractType;
  String? _shift;
  String? _unit;
  bool? _active;
  List<WorkShift> _shifts = const [];
  List<EmployeeShiftAssignment> _assignments = const [];
  late DateTimeRange _period;
  final _iso = DateFormat('yyyy-MM-dd');
  String? _error;
  int _request = 0;
  int _page = 1;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _period = DateTimeRange(
        start: DateTime(now.year, now.month),
        end: DateTime(now.year, now.month + 1, 0));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final query = GoRouter.maybeOf(context) == null
          ? const <String, String>{}
          : GoRouterState.of(context).uri.queryParameters;
      final from = DateTime.tryParse(query['desde'] ?? '');
      final to = DateTime.tryParse(query['hasta'] ?? '');
      if (from != null &&
          to != null &&
          !from.isAfter(to) &&
          from.year >= 1901 &&
          to.year <= 9998 &&
          to.difference(from).inDays <= 366) {
        _period = DateTimeRange(start: from, end: to);
      }
      _load();
    });
  }

  Future<void> _load({bool reloadEmployees = true}) async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    final loaded = <EmployeeAdmin>[if (!reloadEmployees) ..._employees];
    final attendance = sl<AttendanceRepository>();
    final shiftsRequest = attendance.workShifts();
    final assignmentsRequest = attendance.shiftAssignments(
        from: _iso.format(_period.start), to: _iso.format(_period.end));
    String? error;
    var totalPages = 1;
    if (reloadEmployees) {
      final repository = sl<EmployeesAdminRepository>();
      final first = await repository.list(page: 1, pageSize: _sourcePageSize);
      first.when(
        ok: (value) {
          loaded.addAll(value.items);
          totalPages = value.totalPages;
        },
        err: (failure) => error = failure.message,
      );
      for (var page = 2; error == null && page <= totalPages; page++) {
        final response =
            await repository.list(page: page, pageSize: _sourcePageSize);
        response.when(
          ok: (value) => loaded.addAll(value.items),
          err: (failure) => error = failure.message,
        );
      }
    }
    final shifts = await shiftsRequest;
    final assignments = await assignmentsRequest;
    if (error == null) {
      shifts.when(ok: (_) {}, err: (failure) => error = failure.message);
      assignments.when(ok: (_) {}, err: (failure) => error = failure.message);
    }
    if (!mounted || request != _request) return;
    setState(() {
      _loading = false;
      _error = error;
      if (error == null) {
        _shifts = shifts.valueOrNull()!;
        _assignments = assignments.valueOrNull()!;
        _employees
          ..clear()
          ..addAll(loaded);
      }
    });
  }

  Future<void> _pickPeriod() async {
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: _period,
      firstDate: DateTime(1901),
      lastDate: DateTime(9998, 12, 31),
      helpText: 'Periodo de consulta',
    );
    if (picked == null || !mounted) return;
    if (DateTime.utc(picked.end.year, picked.end.month, picked.end.day)
            .difference(DateTime.utc(
                picked.start.year, picked.start.month, picked.start.day))
            .inDays >
        366) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Seleccione un periodo de hasta 367 días.')));
      return;
    }
    setState(() {
      _period = picked;
      _page = 1;
    });
    await _load(reloadEmployees: false);
  }

  void _search(String input) {
    final query = input.trim();
    if (query == _query) return;
    setState(() {
      _query = query;
      _page = 1;
    });
  }

  String _normalize(String value) => value
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ü', 'u')
      .replaceAll('ñ', 'n');

  bool _matches(EmployeeAdmin employee, String query) {
    final fields = [
      employee.firstName,
      employee.lastName,
      employee.fullName,
      employee.documentNumber ?? '',
      employee.positionName ?? '',
      employee.unitName ?? '',
    ];
    return fields.any((value) => _normalize(value).contains(query));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _normalize(_query);
    final shiftsByEmployee = <String, Set<String>>{};
    final assigned = <String, List<EmployeeShiftAssignment>>{};
    for (final item in _assignments) {
      shiftsByEmployee.putIfAbsent(item.employeeId, () => {}).add(item.shiftId);
      assigned.putIfAbsent(item.employeeId, () => []).add(item);
    }
    final units = {
      for (final employee in _employees)
        if (employee.unitId != null)
          employee.unitId!: employee.unitName ?? employee.unitId!,
    };
    bool hasUnassignedDays(String id) {
      final rows = (assigned[id] ?? []).toList()
        ..sort((a, b) => a.from.compareTo(b.from));
      var cursor = _period.start;
      for (final row in rows) {
        if (row.from.isAfter(cursor)) return true;
        final end = row.to;
        if (end == null || !end.isBefore(_period.end)) return false;
        if (!end.isBefore(cursor)) {
          cursor = DateTime(end.year, end.month, end.day + 1);
        }
      }
      return true;
    }

    final filtered = (query.isEmpty
            ? _employees
            : _employees.where((item) => _matches(item, query)).toList())
        .where((item) =>
            _contractType == null ||
            (_contractType == 'UNSPECIFIED'
                ? item.contractType == null
                : item.contractType == _contractType))
        .where((item) =>
            (_unit == null || item.unitId == _unit) &&
            (_active == null || item.isActive == _active))
        .where((item) =>
            _shift == null ||
            (_shift == 'unassigned'
                ? hasUnassignedDays(item.id)
                : shiftsByEmployee[item.id]?.contains(_shift) == true))
        .toList();
    final pages = (filtered.length / _pageSize).ceil();
    final current = pages == 0 ? 1 : _page.clamp(1, pages);
    final visible = filtered.skip((current - 1) * _pageSize).take(_pageSize);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Asistencia', style: theme.textTheme.headlineSmall),
      const SizedBox(height: 16),
      Wrap(spacing: 10, runSpacing: 8, children: [
        SizedBox(
            width: 200,
            child: DropdownButtonFormField<String?>(
              isExpanded: true,
              value: _contractType,
              decoration: const InputDecoration(labelText: 'Tipo de contrato'),
              items: const [
                DropdownMenuItem(
                    value: null, child: Text('Todos los contratos')),
                DropdownMenuItem(value: 'PLANTA', child: Text('Planta')),
                DropdownMenuItem(value: 'CONSULTOR', child: Text('Consultor')),
                DropdownMenuItem(value: 'EVENTUAL', child: Text('Eventual')),
                DropdownMenuItem(
                    value: 'UNSPECIFIED', child: Text('Sin especificar')),
              ],
              onChanged: (value) => setState(() {
                _contractType = value;
                _page = 1;
              }),
            )),
        SizedBox(
            width: 230,
            child: DropdownButtonFormField<String>(
              isExpanded: true,
              value: _shift,
              decoration: const InputDecoration(labelText: 'Tipo de turno'),
              items: [
                const DropdownMenuItem(child: Text('Todos los turnos')),
                for (final shift in _shifts)
                  DropdownMenuItem(
                      value: shift.id,
                      child: Text(shift.active
                          ? shift.name
                          : '${shift.name} (inactivo)')),
                const DropdownMenuItem(
                    value: 'unassigned', child: Text('Sin turno asignado')),
              ],
              onChanged: _loading
                  ? null
                  : (value) => setState(() {
                        _shift = value;
                        _page = 1;
                      }),
            )),
        SizedBox(
            width: 310,
            child: DropdownButtonFormField<String>(
              isExpanded: true,
              value: _unit,
              decoration:
                  const InputDecoration(labelText: 'Unidad organizacional'),
              items: [
                const DropdownMenuItem(child: Text('Todas las unidades')),
                for (final unit in units.entries)
                  DropdownMenuItem(
                      value: unit.key,
                      child: Text(unit.value, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (value) => setState(() {
                _unit = value;
                _page = 1;
              }),
            )),
        SizedBox(
            width: 200,
            child: DropdownButtonFormField<bool>(
              isExpanded: true,
              value: _active,
              decoration: const InputDecoration(labelText: 'Estado'),
              items: const [
                DropdownMenuItem(child: Text('Todos los estados')),
                DropdownMenuItem(value: true, child: Text('Activo')),
                DropdownMenuItem(value: false, child: Text('Inactivo')),
              ],
              onChanged: (value) => setState(() {
                _active = value;
                _page = 1;
              }),
            )),
      ]),
      const SizedBox(height: 10),
      Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: _loading ? null : _pickPeriod,
            icon: const Icon(Icons.date_range),
            label: Text(
                'Periodo · ${DateFormat('dd/MM/yyyy').format(_period.start)} – ${DateFormat('dd/MM/yyyy').format(_period.end)}'),
          )),
      const SizedBox(height: 10),
      TextField(
        onChanged: _search,
        decoration: const InputDecoration(
          labelText: 'Buscar funcionario',
          hintText: 'Nombre, apellidos, CI, cargo o unidad',
          prefixIcon: Icon(Icons.search),
        ),
      ),
      const SizedBox(height: 10),
      if (_loading)
        const LinearProgressIndicator()
      else if (_error != null)
        AttendanceNotice(_error!, error: true, onRetry: _load)
      else if (filtered.isEmpty)
        AttendanceNotice(_query.isEmpty
            ? 'No se encontraron funcionarios.'
            : 'No hay funcionarios que coincidan con la búsqueda.')
      else ...[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text('${filtered.length} funcionarios',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ),
        for (final employee in visible) ...[
          _AttendanceEmployeeRow(
            employee: employee,
            shift: [
              for (final shift in _shifts)
                if (shiftsByEmployee[employee.id]?.contains(shift.id) == true)
                  shift.name,
              if (hasUnassignedDays(employee.id)) 'Sin turno asignado',
            ].join(' / '),
            onTap: () => context.go(Uri(
                path: Routes.attendanceEmployee(employee.id),
                queryParameters: {
                  'desde': _iso.format(_period.start),
                  'hasta': _iso.format(_period.end),
                }).toString()),
          ),
          Divider(height: 1, color: theme.dividerColor),
        ],
        if (pages > 1)
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            IconButton(
                tooltip: 'Página anterior',
                onPressed: current > 1
                    ? () => setState(() => _page = current - 1)
                    : null,
                icon: const Icon(Icons.chevron_left)),
            Text('$current / $pages'),
            IconButton(
                tooltip: 'Página siguiente',
                onPressed: current < pages
                    ? () => setState(() => _page = current + 1)
                    : null,
                icon: const Icon(Icons.chevron_right)),
          ]),
      ],
    ]);
  }
}

class _AttendanceEmployeeRow extends StatelessWidget {
  const _AttendanceEmployeeRow(
      {required this.employee, required this.shift, required this.onTap});
  final EmployeeAdmin employee;
  final String shift;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final theme = Theme.of(context);
        final position = employee.positionName?.trim().isNotEmpty == true
            ? employee.positionName!.trim()
            : 'Sin cargo asignado';
        final unit = employee.unitName?.trim().isNotEmpty == true
            ? employee.unitName!.trim()
            : 'Sin unidad asignada';
        final employeeBlock = Row(children: [
          EmployeePhotoAvatar(employeeId: employee.id, name: employee.fullName),
          const SizedBox(width: 10),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Tooltip(
                    message: employee.fullName,
                    child: Text(employee.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w700))),
                Text(
                    'CI: ${employee.documentNumber?.trim().isNotEmpty == true ? employee.documentNumber : '—'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ])),
        ]);
        final organizationalBlock =
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Tooltip(
              message: position,
              child: Text(position,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(fontWeight: FontWeight.w600))),
          Tooltip(
              message: unit,
              child: Text(unit,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant))),
          Text(shift, style: theme.textTheme.bodySmall),
          if (!employee.isActive)
            Text('Inactivo',
                style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.error,
                    fontWeight: FontWeight.w600)),
        ]);
        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            hoverColor: theme.colorScheme.primary.withAlpha(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: box.maxWidth >= 700
                  ? Row(children: [
                      Expanded(flex: 5, child: employeeBlock),
                      const SizedBox(width: 20),
                      Expanded(flex: 4, child: organizationalBlock),
                      const SizedBox(width: 8),
                      const Icon(Icons.chevron_right, size: 20),
                    ])
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(children: [
                          Expanded(child: employeeBlock),
                          const SizedBox(width: 8),
                          const Icon(Icons.chevron_right, size: 20),
                        ]),
                        Padding(
                          padding: const EdgeInsets.only(left: 46, top: 6),
                          child: organizationalBlock,
                        ),
                      ],
                    ),
            ),
          ),
        );
      });
}
