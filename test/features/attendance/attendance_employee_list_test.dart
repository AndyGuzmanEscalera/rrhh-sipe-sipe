import 'package:failures/failures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/features/attendance/views/attendance_page.dart';
import 'package:rrhh_sipe_sipe/injection/get_it.dart';
import 'package:rrhh_sipe_sipe/shared/employees/employee_directory_service.dart';

class _EmployeesRepository extends Fake implements EmployeesAdminRepository {
  final calls = <(int, int)>[];
  final employees = [
    EmployeeAdmin(
      id: 'employee-1',
      firstName: 'Marta',
      lastName: 'Quiroga',
      contractType: 'CONSULTOR',
      documentNumber: '123456',
      positionName: 'Contadora',
      unitName: 'Finanzas',
      isActive: true,
      createdAt: DateTime(2020),
      updatedAt: DateTime(2020),
    ),
    EmployeeAdmin(
      id: 'employee-2',
      firstName: 'Óscar',
      lastName: 'Rojas',
      contractType: 'PLANTA',
      documentNumber: '987654',
      isActive: true,
      createdAt: DateTime(2020),
      updatedAt: DateTime(2020),
    ),
    EmployeeAdmin(
      id: 'employee-3',
      firstName: 'Ana',
      lastName: 'Gómez',
      documentNumber: '451651',
      contractType: 'CONSULTOR',
      isActive: true,
      createdAt: DateTime(2020),
      updatedAt: DateTime(2020),
    ),
  ];

  @override
  Future<Result<AdminPage<EmployeeAdmin>, Failure>> list({
    int page = 1,
    int pageSize = 50,
    String? search,
    bool? isActive,
    String? unitId,
    String? positionId,
    bool availableForUser = false,
    String? contractType,
    bool contractTypeUnspecified = false,
    String? exceptUserId,
  }) async {
    calls.add((page, pageSize));
    return ok(AdminPage(
      items: employees,
      page: 1,
      pageSize: pageSize,
      total: employees.length,
      totalPages: 1,
    ));
  }
}

class _Shifts extends Fake implements AttendanceRepository {
  @override
  Future<Result<List<WorkShift>, Failure>> workShifts() async => ok([
        WorkShift.fromJson({
          'id': 'administrativo',
          'name': 'Administrativo',
          'is_active': true,
          'schedule_effective_from': '2026-01-01',
          'blocks': [],
        }),
        WorkShift.fromJson({
          'id': 'continuo',
          'name': 'Continuo',
          'is_active': true,
          'schedule_effective_from': '2026-01-01',
          'blocks': [],
        }),
      ]);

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
  }) async =>
      ok(const AdminPage(
        items: [],
        page: 1,
        pageSize: 200,
        total: 0,
        totalPages: 1,
      ));

  @override
  Future<Result<List<EmployeeShiftAssignment>, Failure>> shiftAssignments(
          {String? employeeId, String? from, String? to}) async =>
      ok([
        for (final (employee, shift) in [
          ('employee-1', 'administrativo'),
          ('employee-2', 'administrativo'),
          ('employee-3', 'continuo')
        ])
          EmployeeShiftAssignment.fromJson({
            'funcionario_id_external': employee,
            'shift_id': shift,
            'valid_from': '2026-01-01',
          }),
      ]);
}

void main() {
  late _EmployeesRepository repository;
  setUp(() {
    repository = _EmployeesRepository();
    sl.registerSingleton<EmployeesAdminRepository>(repository);
    sl.registerSingleton<AttendanceRepository>(_Shifts());
    sl.registerLazySingleton<EmployeeDirectoryService>(
        () => EmployeeDirectoryService());
  });
  tearDown(() => sl.reset());

  testWidgets('El listado conserva nombre, CI, cargo y unidad en móvil',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(child: AttendanceEmployeeList()))));
    await tester.pumpAndSettle();

    expect(find.text('Marta Quiroga'), findsOneWidget);
    expect(find.text('CI: 123456'), findsOneWidget);
    expect(find.text('Contadora'), findsOneWidget);
    expect(find.text('Finanzas'), findsOneWidget);
    expect(find.text('Sin cargo asignado'), findsWidgets);
    expect(find.text('Sin unidad asignada'), findsWidgets);
    expect(repository.calls, [(1, 100)]);
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets(
      'El buscador filtra nombre, apellido, CI, cargo y unidad sin pedir cada empleado',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(child: AttendanceEmployeeList()))));
    await tester.pumpAndSettle();
    final search = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.labelText == 'Buscar funcionario',
    );

    for (final query in [
      'marta',
      'quiroga',
      '123456',
      'contadora',
      'finanzas'
    ]) {
      await tester.enterText(search, query);
      await tester.pumpAndSettle();
      expect(find.text('Marta Quiroga'), findsOneWidget, reason: query);
      expect(find.text('Óscar Rojas'), findsNothing, reason: query);
    }
    expect(repository.calls, [(1, 100)]);

    await tester.enterText(search, 'sin coincidencia');
    await tester.pumpAndSettle();
    expect(find.text('No hay funcionarios que coincidan con la búsqueda.'),
        findsOneWidget);
  });
  testWidgets('Combina contrato y unidad a 1366 × 768', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1366, 768));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(child: AttendanceEmployeeList()))));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Todos los contratos'));
    await tester.tap(find.text('Todos los contratos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Consultor').last);
    await tester.pumpAndSettle();
    expect(find.text('Marta Quiroga'), findsOneWidget);
    expect(find.text('Ana Gómez'), findsOneWidget);
    expect(find.text('Óscar Rojas'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
