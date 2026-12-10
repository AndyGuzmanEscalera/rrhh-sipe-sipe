import 'package:flutter_test/flutter_test.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/shared/employees/employee_search_normalize.dart';

final _now = DateTime(2025, 1, 1);

EmployeeAdmin _emp({
  required String id,
  required String first,
  required String last,
  String? ci,
}) =>
    EmployeeAdmin(
      id: id,
      firstName: first,
      lastName: last,
      documentNumber: ci,
      isActive: true,
      createdAt: _now,
      updatedAt: _now,
    );

void main() {
  test('normalizeEmployeeSearchText ignora tildes y mayúsculas', () {
    expect(normalizeEmployeeSearchText('José'), 'jose');
    expect(normalizeEmployeeSearchText('MARÍA'), 'maria');
  });

  test('filtra por nombre, apellido y CI', () {
    final list = [
      _emp(id: '1', first: 'Ana', last: 'Pérez', ci: '1234567'),
      _emp(id: '2', first: 'Luis', last: 'Gomez', ci: '7654321'),
    ];
    expect(filterAndSortEmployees(list, 'perez').map((e) => e.id), ['1']);
    expect(filterAndSortEmployees(list, 'luis').map((e) => e.id), ['2']);
    expect(filterAndSortEmployees(list, '7654').map((e) => e.id), ['2']);
    expect(filterAndSortEmployees(list, 'ana perez').map((e) => e.id), ['1']);
  });

  test('orden alfabético por nombre completo', () {
    final list = [
      _emp(id: '2', first: 'Zoe', last: 'A'),
      _emp(id: '1', first: 'Ana', last: 'B'),
    ];
    final sorted = filterAndSortEmployees(list, '');
    expect(sorted.map((e) => e.id), ['1', '2']);
  });
}