import 'package:flutter_test/flutter_test.dart';
import 'package:failures/failures.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/shared/employees/employee_directory_loader.dart';

class _FakeRepo implements AttendanceRepository {
  _FakeRepo(this.pages);

  final List<AdminPage<EmployeeAdmin>> pages;
  var callCount = 0;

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
    callCount++;
    if (page > pages.length) {
      return Ok(AdminPage<EmployeeAdmin>(
        items: const [],
        page: page,
        pageSize: pageSize,
        total: 0,
        totalPages: pages.length,
      ));
    }
    return Ok(pages[page - 1]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _now = DateTime(2025, 1, 1);

EmployeeAdmin _row(String id, String name) => EmployeeAdmin(
      id: id,
      firstName: name,
      lastName: 'Test',
      isActive: true,
      createdAt: _now,
      updatedAt: _now,
    );

void main() {
  test('loadActiveEmployeeDirectory recupera todas las páginas', () async {
    final repo = _FakeRepo([
      AdminPage<EmployeeAdmin>(
        items: [_row('1', 'A'), _row('2', 'B')],
        page: 1,
        pageSize: 2,
        total: 3,
        totalPages: 2,
      ),
      AdminPage<EmployeeAdmin>(
        items: [_row('3', 'C')],
        page: 2,
        pageSize: 2,
        total: 3,
        totalPages: 2,
      ),
    ]);
    final result = await loadActiveEmployeeDirectory(repo);
    expect(result.isOk, isTrue);
    expect(result.valueOrNull(), hasLength(3));
    expect(repo.callCount, 2);
  });
}