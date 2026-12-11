import 'package:failures/failures.dart';
import 'package:rrhh_repository/rrhh_repository.dart';

import 'employee_search_normalize.dart';

/// Carga paginada de funcionarios activos del directorio RRHH (una vez por módulo).
Future<Result<List<EmployeeAdmin>, Failure>> loadActiveEmployeeDirectory(
  AttendanceRepository repository,
) async {
  final collected = <EmployeeAdmin>[];
  var page = 1;
  while (true) {
    final result = await repository.employeesDirectory(
      page: page,
      pageSize: 100,
      isActive: true,
    );
    final failure = result.failureOrNull();
    if (failure != null) return Err(failure);
    final data = result.valueOrNull()!;
    collected.addAll(data.items);
    if (page >= data.totalPages || data.items.isEmpty) break;
    page++;
  }
  collected.sort(
    (a, b) => normalizeEmployeeSearchText(a.fullName)
        .compareTo(normalizeEmployeeSearchText(b.fullName)),
  );
  return Ok(collected);
}
