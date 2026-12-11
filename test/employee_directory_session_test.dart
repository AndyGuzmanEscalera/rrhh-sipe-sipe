import 'dart:async';

import 'package:failures/failures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/shared/employees/employee_directory_service.dart';

class _Repository extends Fake implements AttendanceRepository {
  final response = Completer<Result<AdminPage<EmployeeAdmin>, Failure>>();
  int reads = 0;
  @override
  Future<Result<AdminPage<EmployeeAdmin>, Failure>> employeesDirectory({
    int page = 1,
    int pageSize = 50,
    String? search,
    bool? isActive,
    String? unitId,
    String? contractType,
    bool contractTypeUnspecified = false,
    String? shiftId,
  }) {
    reads++;
    return response.future;
  }
}

void main() {
  test('descarta la respuesta de la sesión anterior y comparte la carga',
      () async {
    final service = EmployeeDirectoryService()..bindSession('original');
    final repository = _Repository();
    final first = service.ensureLoaded(repository);
    final second = service.ensureLoaded(repository);
    expect(repository.reads, 1);
    service.bindSession('otra sesión');
    repository.response.complete(Ok(AdminPage(items: [
      EmployeeAdmin(
          id: '1',
          firstName: 'Nombre',
          lastName: 'Apellido',
          isActive: true,
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026)),
    ], page: 1, pageSize: 100, total: 1, totalPages: 1)));
    await Future.wait([first, second]);
    expect(service.catalog.items, isEmpty);
    expect(service.catalog.ready, isFalse);
  });
}
