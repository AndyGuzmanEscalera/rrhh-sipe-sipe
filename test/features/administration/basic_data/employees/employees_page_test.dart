import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:failures/failures.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/auth/permissions.dart';
import 'package:rrhh_sipe_sipe/core/routes.dart';
import 'package:rrhh_sipe_sipe/core/theme/app_theme.dart';
import 'package:rrhh_sipe_sipe/core/util/enums.dart';
import 'package:rrhh_sipe_sipe/features/app/cubit/app_session_cubit.dart';
import 'package:rrhh_sipe_sipe/features/employees/views/employees_page.dart';
import 'package:rrhh_sipe_sipe/features/administration/basic_data/employee_detail/employee_detail_page.dart';
import 'package:rrhh_sipe_sipe/features/administration/basic_data/employees/list_employees/cubit/employees_cubit.dart';
import 'package:rrhh_sipe_sipe/features/home/side_menu/helpers/menu_options.dart';
import 'package:rrhh_sipe_sipe/injection/get_it.dart';

final _employee = EmployeeAdmin(
    id: 'e1',
    firstName: 'Ana',
    lastName: 'Pérez',
    documentNumber: '123',
    unitName: 'Administración',
    positionName: 'Técnico',
    isActive: true,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026));

class _Repository extends Fake implements EmployeesAdminRepository {
  String? query;
  int listCalls = 0;
  @override
  Future<Result<AdminPage<EmployeeAdmin>, Failure>> list(
      {int page = 1,
      int pageSize = 50,
      String? search,
      bool? isActive,
      String? unitId,
      String? positionId,
      bool availableForUser = false,
      String? contractType,
      bool contractTypeUnspecified = false,
      String? exceptUserId}) async {
    listCalls++;
    query = search;
    return Ok(AdminPage(
        items: [_employee], page: 1, pageSize: 20, total: 1, totalPages: 1));
  }

  @override
  Future<Result<EmployeeAdmin, Failure>> get(String id) async => Ok(_employee);
}

class _Auth extends Fake implements AuthenticationRepository {}

void main() {
  test('Administración y consulta de asistencia tienen secciones separadas',
      () {
    final attendance =
        menuOptions.firstWhere((option) => option.menu == MenuEnum.attendance);
    final administration =
        menuOptions.firstWhere((option) => option.menu == MenuEnum.employees);
    expect(attendance.path, Routes.attendance);
    expect(administration.path, Routes.employees);
    expect(administration.path, isNot(attendance.path));
  });

  for (final width in [375.0, 1440.0]) {
    testWidgets('Listado compartido, búsqueda y detalle a $width px',
        (tester) async {
      await sl.reset();
      final repository = _Repository();
      final session = AppSessionCubit(authRepository: _Auth());
      session.onSignedIn(const UserSession(
          id: 'u1',
          username: 'tester',
          isActive: true,
          permissions: [
            'master_data.employees.read',
            'master_data.employees.manage'
          ]));
      sl.registerSingleton<EmployeesAdminRepository>(repository);
      sl.registerFactory<EmployeesCubit>(() => EmployeesCubit(repository));
      await tester.binding.setSurfaceSize(Size(width, 900));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
        await session.close();
        await sl.reset();
      });
      await tester.pumpWidget(MaterialApp(
          theme: AppTheme.light,
          home: BlocProvider.value(
              value: session,
              child: const Scaffold(
                  body: SingleChildScrollView(
                      padding: EdgeInsets.all(16), child: EmployeesPage())))));
      await tester.pumpAndSettle();
      expect(find.text('Nuevo funcionario'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Ana');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(repository.query, isNull);
      expect(repository.listCalls, 1);
      final listElement = tester.element(find.byType(EmployeesPage));
      await tester.ensureVisible(find.text('Ana Pérez'));
      await tester.tap(find.text('Ana Pérez'));
      await tester.pumpAndSettle();
      expect(find.text('Detalle del funcionario'), findsOneWidget);
      expect(find.byType(EmployeeDetailPage), findsOneWidget);
      expect(find.byType(EmployeesPage), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('CI: 123'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(tester.element(find.byType(EmployeesPage)), same(listElement));
      expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .controller
              .text,
          'Ana');
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('Lectura permite consultar pero oculta acciones de escritura',
      (tester) async {
    await sl.reset();
    final repository = _Repository();
    final session = AppSessionCubit(authRepository: _Auth());
    session.onSignedIn(const UserSession(
        id: 'reader',
        username: 'consulta',
        isActive: true,
        permissions: [Permissions.employeesRead]));
    sl.registerSingleton<EmployeesAdminRepository>(repository);
    sl.registerFactory<EmployeesCubit>(() => EmployeesCubit(repository));
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
      await session.close();
      await sl.reset();
    });

    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider.value(
            value: session,
            child: const Scaffold(
                body: SingleChildScrollView(child: EmployeesPage())))));
    await tester.pumpAndSettle();

    expect(repository.listCalls, 1);
    expect(find.text('Funcionarios'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Nuevo funcionario'), findsNothing);
    expect(find.byTooltip('Editar'), findsNothing);
    expect(find.byTooltip('Desactivar'), findsNothing);
    expect(find.byTooltip('Activar'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Sin permiso de lectura la sección queda restringida',
      (tester) async {
    final session = AppSessionCubit(authRepository: _Auth());
    session.onSignedIn(
        const UserSession(id: 'none', username: 'sin-acceso', isActive: true));
    addTearDown(session.close);

    await tester.pumpWidget(MaterialApp(
        home: BlocProvider.value(
            value: session, child: const Scaffold(body: EmployeesPage()))));
    expect(find.text('Acceso restringido'), findsOneWidget);
    expect(find.text('Nuevo funcionario'), findsNothing);
    expect(find.byType(EmployeesCubit), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
