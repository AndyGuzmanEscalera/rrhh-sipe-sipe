import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:failures/failures.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/features/attendance/views/employee_attendance_report.dart';
import 'package:rrhh_sipe_sipe/injection/get_it.dart';

import 'attendance_fixtures.dart';

class _FakeReportRepository extends Fake implements AttendanceRepository {
  final List<Map<String, Object?>> evaluations = [];
  bool singleShift = false;

  @override
  Future<Result<List<WorkShift>, Failure>> workShifts() async => ok(const []);

  @override
  Future<Result<List<EmployeeShiftAssignment>, Failure>> shiftAssignments(
          {String? employeeId, String? from, String? to}) async =>
      ok(const []);

  @override
  Future<Result<List<SpecialSchedule>, Failure>> specialSchedules(
          {String? from, String? to, bool? active}) async =>
      ok(const []);

  @override
  Future<Result<AttendanceReport, Failure>> reportRange(
      String id, String from, String to,
      {Map<String, Object?> evaluation = const {}}) async {
    evaluations.add(Map<String, Object?>.from(evaluation));
    return ok(AttendanceReport.fromJson(reportJson(singleShift: singleShift)));
  }
}

void main() {
  late _FakeReportRepository repository;
  setUp(() {
    repository = _FakeReportRepository();
    sl.registerSingleton<AttendanceRepository>(repository);
  });
  tearDown(() => sl.reset());

  Future<void> show(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(900, 1200));
    // La app muestra el reporte dentro de un scroll vertical; se replica aquí.
    await tester.pumpWidget(const MaterialApp(
        locale: Locale('es', 'BO'),
        supportedLocales: [Locale('es', 'BO')],
        localizationsDelegates: [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
            body: SingleChildScrollView(
                child: EmployeeAttendanceReport(employeeId: 'empleado-1')))));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  }

  /// El control puede quedar fuera de la vista: se trae antes de tocarlo.
  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets(
      'Los días sin marcación se ocultan por defecto y se pueden mostrar',
      (tester) async {
    await show(tester);

    // El fixture tiene un día con marcaciones (01/10) y uno sin (02/10).
    expect(find.text('01/10/2026'), findsOneWidget);
    expect(find.text('02/10/2026'), findsNothing);
    expect(find.text('Mostrar días sin marcación'), findsOneWidget);
    final toggle = find.byType(Checkbox).last;

    // Al activar el control aparecen también los días sin marcación.
    await tapVisible(tester, toggle);
    expect(find.text('02/10/2026'), findsOneWidget);

    // Al desactivarlo se ocultan de nuevo. Solo cambia la vista.
    await tapVisible(tester, find.byType(Checkbox).last);
    expect(find.text('02/10/2026'), findsNothing);
    expect(find.text('01/10/2026'), findsOneWidget);
  });

  testWidgets('La tabla del reporte no muestra la columna Turno',
      (tester) async {
    await show(tester);

    expect(
        find.descendant(
            of: find.byType(DataTable), matching: find.text('Turno')),
        findsNothing);
  });

  testWidgets('El rango usa un único selector en español y muestra el periodo',
      (tester) async {
    await show(tester);
    expect(find.byKey(const ValueKey('attendance-date-range')), findsOneWidget);
    expect(repository.evaluations, isNotEmpty);
    expect(repository.evaluations.last, isEmpty);
    expect(find.byType(TextFormField), findsNothing);

  });

  testWidgets(
      'Una jornada asignada usa dos columnas y un horario de solo lectura',
      (tester) async {
    repository.singleShift = true;
    await show(tester);
    expect(repository.evaluations.last, isEmpty);
    expect(find.text('Entrada 1ra jornada'), findsNothing);
    expect(find.text('Entrada 2da jornada'), findsNothing);
    expect(find.text('Entrada'), findsOneWidget);
    expect(find.text('Salida'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
  });

  testWidgets('Las marcaciones se muestran numeradas y sin datos técnicos',
      (tester) async {
    await show(tester);

    await tapVisible(tester, find.text('Ver marcaciones (6)'));

    expect(find.text('Marcación 1: 08:10:00'), findsOneWidget);
    expect(find.text('Marcación 2: 12:05:00'), findsOneWidget);
    expect(find.text('Marcación 3: 13:55:00'), findsOneWidget);
    expect(find.text('Marcación 4: 18:10:00'), findsOneWidget);
    expect(find.text('Marcación 5: 18:12:00'), findsOneWidget);
    expect(find.text('Marcación 6: 18:15:00'), findsOneWidget);
    expect(find.textContaining('status_raw', findRichText: true), findsNothing);
    expect(find.textContaining('punch_raw', findRichText: true), findsNothing);
    expect(find.textContaining('uid_raw', findRichText: true), findsNothing);
    expect(find.textContaining('source:', findRichText: true), findsNothing);
    expect(find.textContaining('Lote:', findRichText: true), findsNothing);
    expect(find.textContaining('Archivo:', findRichText: true), findsNothing);
  });

  testWidgets('Las observaciones se envuelven completas en la tabla',
      (tester) async {
    await show(tester);
    final observation =
        find.textContaining('Entrada posterior al límite de tolerancia');
    expect(observation, findsOneWidget);
    final text = tester.widget<Text>(observation);
    expect(text.softWrap, isTrue);
    expect(text.maxLines, isNull);
    expect(text.overflow, isNull);
  });

  testWidgets('El informe se adapta a escritorio, tablet y celular',
      (tester) async {
    final sizes = [
      const Size(1920, 1080),
      const Size(1366, 768),
      const Size(1024, 768),
      const Size(768, 1024),
      const Size(390, 844),
    ];
    for (final size in sizes) {
      await tester.binding.setSurfaceSize(size);
      for (final singleShift in [false, true]) {
        repository.singleShift = singleShift;
        await tester.pumpWidget(MaterialApp(
          key: ValueKey('${size.width}-$singleShift'),
          locale: const Locale('es', 'BO'),
          supportedLocales: const [Locale('es', 'BO')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            body: Column(children: [
              const SizedBox(height: 64), // Cabecera de la aplicación.
              Expanded(
                child: LayoutBuilder(builder: (context, constraints) {
                  final desktop = constraints.maxWidth >= 1100;
                  final compact = constraints.maxWidth < 600;
                  return Row(children: [
                    if (desktop) const SizedBox(width: 280), // Menú lateral.
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.all(compact ? 20 : 36),
                        child: const EmployeeAttendanceReport(
                            key: ValueKey('responsive-report'),
                            employeeId: 'empleado-1'),
                      ),
                    ),
                  ]);
                }),
              ),
            ]),
          ),
        ));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
            find.text('Indicadores del periodo', skipOffstage: false));
        await tester.pumpAndSettle();
        expect(find.byType(DataTable), findsOneWidget,
            reason:
                'La tabla debe seguir visible en ${size.width}×${size.height}');
        expect(tester.takeException(), isNull,
            reason: 'Sin overflow en ${size.width}×${size.height}');
      }
    }
    await tester.binding.setSurfaceSize(null);
  });
}
