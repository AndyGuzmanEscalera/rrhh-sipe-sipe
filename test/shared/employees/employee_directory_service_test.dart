import 'package:flutter_test/flutter_test.dart';
import 'package:failures/failures.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/shared/employees/employee_directory_service.dart';

final _now = DateTime(2025, 1, 1);

class _FakeRepo implements AttendanceRepository {
  var calls = 0;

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
  }) async {
    calls++;
    return Ok(
      AdminPage<EmployeeAdmin>(
        items: [
          EmployeeAdmin(
            id: '1',
            firstName: 'Ana',
            lastName: 'Perez',
            isActive: true,
            createdAt: _now,
            updatedAt: _now,
          ),
        ],
        page: 1,
        pageSize: 200,
        total: 1,
        totalPages: 1,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('ensureLoaded deduplica cargas concurrentes', () async {
    final service = EmployeeDirectoryService();
    final repo = _FakeRepo();
    await Future.wait([
      service.ensureLoaded(repo),
      service.ensureLoaded(repo),
    ]);
    expect(repo.calls, 1);
    expect(service.catalog.items, hasLength(1));
  });

  test('reset limpia catálogo al cambiar sesión', () async {
    final service = EmployeeDirectoryService();
    final repo = _FakeRepo();
    await service.ensureLoaded(repo);
    service.bindSession('user-2');
    expect(service.catalog.items, isEmpty);
  });
}