import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/employee_search_dropdown.dart';

final _now = DateTime(2025, 1, 1);

EmployeeAdmin _emp(String id, String first, String last, {String? ci}) =>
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
  testWidgets('filtra en memoria sin indicadores de red', (tester) async {
    final employees = [
      _emp('1', 'María', 'López', ci: '111'),
      _emp('2', 'Carlos', 'Rojas', ci: '222'),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EmployeeSearchDropdown(
            employees: employees,
            label: 'Funcionario',
          ),
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.arrow_drop_down));
    await tester.pumpAndSettle();
    expect(find.text('Carlos Rojas'), findsOneWidget);
    expect(find.text('María López'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'rojas');
    await tester.pump();
    expect(find.text('Carlos Rojas'), findsOneWidget);
    expect(find.text('María López'), findsNothing);
  });
}
