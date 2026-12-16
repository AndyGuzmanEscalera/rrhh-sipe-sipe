import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:rrhh_sipe_sipe/features/biometric_import/cubit/biometric_import_cubit.dart';
import 'package:rrhh_sipe_sipe/features/biometric_import/data/biometric_file_picker.dart';
import 'package:rrhh_sipe_sipe/features/attendance/views/attendance_page.dart';
import 'package:failures/failures.dart';
import 'package:rrhh_sipe_sipe/features/home/side_menu/helpers/menu_options.dart';
import 'package:rrhh_sipe_sipe/features/home/side_menu/cubit/side_menu_cubit.dart';
import 'package:rrhh_sipe_sipe/features/home/screens/main_screen_page.dart';
import 'package:rrhh_sipe_sipe/features/home/widgets/home_components.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/feature_placeholder.dart';
import 'package:rrhh_sipe_sipe/core/util/enums.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/app/app.dart';
import 'package:rrhh_sipe_sipe/core/router.dart';
import 'package:rrhh_sipe_sipe/core/routes.dart';
import 'package:rrhh_sipe_sipe/features/authentication/sign_in/cubit/sign_in_cubit.dart';
import 'package:rrhh_sipe_sipe/injection/get_it.dart';
import 'features/attendance/attendance_fixtures.dart';
import 'package:rrhh_sipe_sipe/features/dashboard/cubit/dashboard_cubit.dart';
import 'package:rrhh_sipe_sipe/features/exit_slips/cubit/exit_slips_cubit.dart';
import 'package:rrhh_sipe_sipe/features/mark_justifications/cubit/mark_justifications_cubit.dart';
import 'package:rrhh_sipe_sipe/features/special_schedules/cubit/special_schedules_cubit.dart';
import 'package:rrhh_sipe_sipe/features/bulk_export/cubit/bulk_export_cubit.dart';
import 'package:rrhh_sipe_sipe/features/attendance/cubit/attendance_cubit.dart';
import 'package:rrhh_sipe_sipe/shared/employees/employee_directory_service.dart';

class _FakeAuthRepository extends Fake implements AuthenticationRepository {
  @override
  Future<Result<UserSession?, Failure>> restoreSession() async =>
      ok<UserSession?, Failure>(null);
}

class _AttendanceEmployees extends Fake implements EmployeesAdminRepository {
  final queries = <String?>[];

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
    queries.add(search);
    return ok(AdminPage(
      items: [
        EmployeeAdmin(
            id: 'fixture-employee',
            firstName: 'Persona',
            lastName: 'Sintética',
            documentNumber: '007',
            positionName: 'Cargo de prueba',
            unitName: 'Unidad de prueba',
            isActive: true,
            createdAt: DateTime(2026),
            updatedAt: DateTime(2026))
      ],
      page: page,
      pageSize: pageSize,
      total: 1,
      totalPages: 1,
    ));
  }
}

void _registerAttendanceNavigationDeps() {
  sl.registerLazySingleton<EmployeeDirectoryService>(
      () => EmployeeDirectoryService());
  sl.registerFactory<AttendanceCubit>(
      () => AttendanceCubit(sl<AttendanceRepository>()));
  sl.registerFactory<SpecialSchedulesCubit>(
      () => SpecialSchedulesCubit(sl<AttendanceRepository>()));
  sl.registerFactory<ExitSlipsCubit>(() => ExitSlipsCubit(
        sl<AttendanceRepository>(),
        sl<EmployeeDirectoryService>(),
      ));
  sl.registerFactory<MarkJustificationsCubit>(() => MarkJustificationsCubit(
        sl<AttendanceRepository>(),
        sl<EmployeeDirectoryService>(),
      ));
  sl.registerFactory<BulkExportCubit>(
      () => BulkExportCubit(sl<AttendanceRepository>()));
}

Finder _employeeListSearchField() => find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.labelText == 'Buscar funcionario',
    );

class _AttendanceRange extends Fake implements AttendanceRepository {
  @override
  Future<Result<List<WorkShift>, Failure>> workShifts() async => ok([
        WorkShift.fromJson({
          'id': 'fixture-shift',
          'name': 'Turno QA',
          'is_active': true,
          'schedule_effective_from': '2026-01-01',
          'blocks': [],
        }),
      ]);

  @override
  Future<Result<List<EmployeeShiftAssignment>, Failure>> shiftAssignments(
          {String? employeeId, String? from, String? to}) async =>
      ok([
        EmployeeShiftAssignment.fromJson({
          'id': 'fixture-assignment',
          'funcionario_id_external': employeeId ?? 'fixture-employee',
          'shift_id': 'fixture-shift',
          'valid_from': '2020-01-01',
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
  }) =>
      sl<EmployeesAdminRepository>()
          .list(page: page, pageSize: pageSize, search: search);

  final requests = <(String, String, String)>[];
  bool empty = false;
  bool fail = false;

  @override
  Future<Result<List<SpecialSchedule>, Failure>> specialSchedules(
          {String? from, String? to, bool? active}) async =>
      ok(const []);

  @override
  Future<Result<DashboardOverview, Failure>> dashboardOverview({
    required DateTime dateFrom,
    required DateTime dateTo,
  }) async =>
      ok(DashboardOverview.fromJson({
        'period': {
          'date_from':
              '${dateFrom.year.toString().padLeft(4, '0')}-${dateFrom.month.toString().padLeft(2, '0')}-${dateFrom.day.toString().padLeft(2, '0')}',
          'date_to':
              '${dateTo.year.toString().padLeft(4, '0')}-${dateTo.month.toString().padLeft(2, '0')}-${dateTo.day.toString().padLeft(2, '0')}',
        },
        'roster': {
          'active_employees': 1,
          'with_shift': 1,
          'without_shift': 0,
          'by_contract': [],
        },
        'by_shift': [],
        'attendance': {
          'daily_trend': [],
          'incidents': [],
          'totals': {},
          'regular_employee_days': 0,
          'incident_employee_days': 0,
          'confirmed_absence_employee_days': 0,
          'evaluated_employees': 0,
          'skipped_employees': 0,
        },
        'admin': {},
      }));

  @override
  Future<Result<AttendanceReport, Failure>> reportRange(
      String id, String from, String to,
      {Map<String, Object?> evaluation = const {}}) async {
    requests.add((id, from, to));
    if (fail) return err(const GenericFailure('Error de consulta de prueba'));
    return ok(AttendanceReport.fromJson({
      'employee': employeeJson(id: id, name: 'Persona Sintética'),
      'period': {'start_date': from, 'end_exclusive': to},
      'days': empty ? <Map<String, dynamic>>[] : [dayJson(date: from, empty: empty)],
    }));
  }
}

void main() {
  testWidgets('Consulta por funcionario, rango y evidencia en móvil',
      (tester) async {
    await sl.reset();
    final auth = _FakeAuthRepository();
    final session = AppSessionCubit(authRepository: auth);
    final employees = _AttendanceEmployees();
    final reports = _AttendanceRange();
    sl.registerSingleton<AppSessionCubit>(session);
    sl.registerFactory<SideMenuCubit>(SideMenuCubit.new);
    sl.registerSingleton<EmployeesAdminRepository>(employees);
    sl.registerSingleton<AttendanceRepository>(reports);
    _registerAttendanceNavigationDeps();
    sl.registerFactory<DashboardCubit>(
        () => DashboardCubit(sl<AttendanceRepository>()));
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await session.close();
      await sl.reset();
      await tester.binding.setSurfaceSize(null);
    });
    session.onSignedIn(const UserSession(
        id: 'fixture',
        username: 'fixture',
        isActive: true,
        permissions: ['rrhh.read']));
    await tester.binding.setSurfaceSize(const Size(390, 900));
    router.go('/asistencia');
    await tester.pumpWidget(const AppView());
    await tester.pumpAndSettle();
    expect(find.textContaining('Cargo de prueba'), findsOneWidget);
    expect(find.textContaining('Unidad de prueba'), findsOneWidget);
    await tester.ensureVisible(_employeeListSearchField());
    await tester.enterText(_employeeListSearchField(), '007');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    // El listado se carga una vez y el filtro por CI se aplica localmente.
    expect(employees.queries, [null]);
    final listContext = tester.element(find.byType(AttendanceEmployeeList));
    final scroll = Scrollable.of(listContext).position;
    final offset = scroll.pixels;
    await tester.tap(find.text('Persona Sintética'));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path,
        '/asistencia/fixture-employee');
    expect(find.text('Turno QA'), findsOneWidget);
    final consult = find.text('Consultar');
    if (consult.evaluate().isNotEmpty) {
      await tester.ensureVisible(consult);
      await tester.tap(consult);
      await tester.pumpAndSettle();
    }
    final now = DateTime.now();
    final iso = DateFormat('yyyy-MM-dd');
    expect(reports.requests, isNotEmpty);
    expect(reports.requests.last, (
      'fixture-employee',
      iso.format(DateTime(now.year, now.month)),
      iso.format(DateTime(now.year, now.month + 1, 0))
    ));
    expect(find.text('Reporte de asistencia'), findsOneWidget);
    final marks = find.text('Ver marcaciones (6)');
    await tester.ensureVisible(marks);
    await tester.pumpAndSettle();
    await tester.tap(marks);
    await tester.pumpAndSettle();
    // Solo la hora de cada marcación, numerada y en orden cronológico.
    expect(find.text('Marcación 1: 08:10:00'), findsOneWidget);
    expect(find.text('Marcación 6: 18:15:00'), findsOneWidget);
    // Sin datos técnicos de la marcación.
    expect(find.textContaining('status_raw', findRichText: true), findsNothing);
    expect(find.textContaining('punch_raw', findRichText: true), findsNothing);
    expect(find.textContaining('uid_raw', findRichText: true), findsNothing);
    expect(find.textContaining('Lote:', findRichText: true), findsNothing);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    reports.empty = true;
    await Scrollable.ensureVisible(tester.element(find.text('Consultar')),
        alignment: .4);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Consultar'));
    await tester.pumpAndSettle();
    expect(reports.requests.last.$2, iso.format(DateTime(now.year, now.month)));
    expect(find.textContaining('No hay jornadas evaluables'), findsOneWidget);
    reports.fail = true;
    await tester.tap(find.text('Consultar'));
    await tester.pumpAndSettle();
    expect(find.text('Error de consulta de prueba'), findsOneWidget);
    final back = find.byTooltip('Volver a funcionarios');
    await Scrollable.ensureVisible(tester.element(back), alignment: .4);
    await tester.tap(back);
    await tester.pumpAndSettle();
    final returnedList = tester.element(find.byType(AttendanceEmployeeList));
    expect(returnedList, same(listContext));
    expect(Scrollable.of(returnedList).position.pixels, offset);
    expect(
        tester
            .widget<EditableText>(find.descendant(
                of: _employeeListSearchField(),
                matching: find.byType(EditableText)))
            .controller
            .text,
        '007');
    expect(employees.queries, [null]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Inicio autenticado y salida al login al terminar la sesión',
      (tester) async {
    await sl.reset();
    final repository = _FakeAuthRepository();
    final session = AppSessionCubit(authRepository: repository);
    sl.registerSingleton<AppSessionCubit>(session);
    sl.registerFactory<SideMenuCubit>(() => SideMenuCubit());
    sl.registerFactory<BiometricImportCubit>(() => BiometricImportCubit(
        repository: const BiometricImportRepository(),
        picker: BiometricFilePicker()));
    sl.registerFactory<SignInCubit>(
        () => SignInCubit(authRepository: repository));
    final attendance = _AttendanceRange();
    sl.registerSingleton<AttendanceRepository>(attendance);
    _registerAttendanceNavigationDeps();
    sl.registerFactory<DashboardCubit>(
        () => DashboardCubit(sl<AttendanceRepository>()));
    session.onSignedIn(
        const UserSession(id: 'u1', username: 'tester', isActive: true));
    router.go('/rrhh/home');
    await tester.pumpWidget(const AppView());
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/home');
    expect(find.text('Panel de Recursos Humanos'), findsOneWidget);
    for (final width in [375.0, 800.0, 1440.0, 1912.0]) {
      await tester.binding.setSurfaceSize(Size(width, 900));
      await tester.pumpAndSettle();
      expect(find.text('Panel de Recursos Humanos'), findsOneWidget);
      if (width >= 1100) {
        final sidebar = tester.getRect(find.byType(HomeSidebar));
        expect(sidebar.top, 0);
        expect(sidebar.height, 900);
      }
      expect(tester.takeException(), isNull);
    }
    await tester.tap(find.byTooltip('Mi cuenta'));
    await tester.pumpAndSettle();
    expect(find.text('Sin roles asignados'), findsOneWidget);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    final homeElement = tester.element(find.byType(MainScreenPage));
    final importCubit = homeElement.read<BiometricImportCubit>();
    for (final option in menuOptions) {
      await tester.tap(find.widgetWithText(ListTile, option.label));
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, option.path);
      expect(tester.element(find.byType(MainScreenPage)), same(homeElement));
      expect(homeElement.read<BiometricImportCubit>(), same(importCubit));
      expect(
          tester
              .widget<ListTile>(find.widgetWithText(ListTile, option.label))
              .selected,
          isTrue);
      if (option.menu == MenuEnum.biometricImport ||
          option.menu == MenuEnum.employees ||
          option.menu == MenuEnum.attendance ||
          option.menu == MenuEnum.shifts ||
          option.menu == MenuEnum.institutionalCalendar ||
          option.menu == MenuEnum.exitSlips ||
          option.menu == MenuEnum.markJustifications ||
          option.menu == MenuEnum.bulkExport) {
        expect(find.text('Acceso restringido'), findsOneWidget);
      } else if (option.menu == MenuEnum.dashboard) {
        expect(find.text('Panel de Recursos Humanos'), findsOneWidget);
      } else if (option.menu == MenuEnum.reports ||
          option.menu == MenuEnum.settings) {
        expect(find.text('Próximamente'), findsOneWidget);
        final content = tester.getRect(find.byType(FeaturePlaceholder));
        expect(content.left, 244 + 36);
        expect(content.width, 1912 - 244 - 72);
      }
      expect(tester.takeException(), isNull);
    }
    await tester.binding.setSurfaceSize(const Size(375, 900));
    await tester.pumpAndSettle();
    for (final option in menuOptions) {
      await tester.tap(find.byTooltip('Abrir menú'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.widgetWithText(ListTile, option.label));
      await tester.tap(find.widgetWithText(ListTile, option.label));
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, option.path);
      expect(find.byType(Drawer), findsNothing);
      expect(
          homeElement.read<SideMenuCubit>().state.selected.menu, option.menu);
      expect(tester.takeException(), isNull);
    }
    await tester.binding.setSurfaceSize(null);
    Navigator.of(homeElement).push(MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Detalle de registro'))));
    await tester.pumpAndSettle();
    expect(find.text('Detalle de registro'), findsOneWidget);
    session.onAuthCleared();
    await tester.pumpAndSettle();
    expect(find.text('Iniciar sesión'), findsOneWidget);
    expect(find.text('Detalle de registro'), findsNothing);
    expect(router.routeInformationProvider.value.uri.path, Routes.signIn);
    session.onSignedIn(
        const UserSession(id: 'u2', username: 'otro', isActive: true));
    router.go(Routes.home);
    await tester.pumpAndSettle();
    expect(find.text('Panel de Recursos Humanos'), findsOneWidget);
    expect(
        tester
            .element(find.byType(MainScreenPage))
            .read<SideMenuCubit>()
            .state
            .selected
            .menu,
        MenuEnum.dashboard);
    await tester.pumpWidget(const SizedBox());
    await session.close();
    await sl.reset();
  });
  testWidgets('La pantalla principal de RRHH requiere sesión', (tester) async {
    await sl.reset();
    final repository = _FakeAuthRepository();
    final session = AppSessionCubit(authRepository: repository);
    sl.registerSingleton<AppSessionCubit>(session);
    sl.registerFactory<SignInCubit>(
        () => SignInCubit(authRepository: repository));
    router.go('/rrhh/login?origen=favorito');
    await tester.pumpWidget(const AppView());
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.toString(),
        '/login?origen=favorito');
    router.go(Routes.home);
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, Routes.signIn);
    expect(find.text('Iniciar sesión'), findsOneWidget);
    router.go('/importacion');
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/login');
    expect(router.routeInformationProvider.value.uri.queryParameters['next'],
        '/importacion');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await session.close();
    await sl.reset();
  });
}
