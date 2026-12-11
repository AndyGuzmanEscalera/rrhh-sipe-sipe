import 'dart:async';

import 'package:failures/failures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/features/exit_slips/cubit/exit_slips_cubit.dart';
import 'package:rrhh_sipe_sipe/shared/employees/employee_directory_service.dart';

AdminExitSlip slip(String id, String name, String ci, {bool active = true}) =>
    AdminExitSlip.fromJson({
      'id': id,
      'employee_id': id,
      'employee_name': name,
      'employee_ci': ci,
      'reason': 'Comisión de trabajo',
      'detail': 'Visita técnica',
      'is_active': active,
      'authorized_from': '2026-02-02T08:00:00',
      'authorized_to': '2026-02-02T10:00:00',
    });

class _Repository extends Fake implements AttendanceRepository {
  final calls = <int>[];
  final first = slip('1', 'Ána Pérez', '743');
  var second = slip('2', 'José López', '928');
  Completer<void>? pending;
  bool fail = false;

  @override
  Future<Result<AdminPage<AdminExitSlip>, Failure>> listAdminExitSlips({
    int page = 1,
    int pageSize = 50,
    String? search,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? reasonCode,
    String? contractType,
    bool? isActive,
    bool includeVoided = false,
  }) async {
    calls.add(page);
    expect(search, isNull);
    expect(includeVoided, isTrue);
    expect(pageSize, 100);
    expect(dateFrom, isNotNull);
    expect(dateTo, isNotNull);
    await pending?.future;
    if (fail) return const Err(ServerFailure('Servicio no disponible'));
    return Ok(AdminPage(
      items: [page == 1 ? first : second],
      page: page,
      pageSize: pageSize,
      total: 2,
      totalPages: 2,
    ));
  }

  @override
  Future<Result<void, Failure>> voidAdminExitSlip(String id) async {
    second = slip(id, 'José López', '928', active: false);
    return const Ok(null);
  }
}

void main() {
  test('precarga todas las páginas y conserva búsqueda y filtros al recargar',
      () async {
    final repo = _Repository();
    final cubit = ExitSlipsCubit(repo, EmployeeDirectoryService());
    addTearDown(cubit.close);
    await cubit.setPeriod(DateTime(2026, 2), DateTime(2026, 2, 28));
    expect(repo.calls, [1, 2]);

    for (final query in ['jos', 'jose', 'jose 928', 'visita tecnica 928']) {
      cubit.setFilters(search: query);
      expect(cubit.state.items.single.id, '2');
    }
    cubit.setFilters(includeVoided: true);
    await cubit.load(page: 1);
    expect(repo.calls, [1, 2]);

    repo.pending = Completer<void>();
    final loading = cubit.load();
    await cubit.load();
    expect(repo.calls, [1, 2, 1]);
    repo.pending!.complete();
    await loading;
    expect(repo.calls, [1, 2, 1, 2]);
    expect(cubit.state.search, 'visita tecnica 928');
    expect(cubit.state.includeVoided, isTrue);
    expect(cubit.state.items.single.id, '2');

    repo.fail = true;
    await cubit.load();
    expect(cubit.state.items.single.id, '2');
    expect(cubit.state.error, 'Servicio no disponible');

    repo.fail = false;
    await cubit.voidSlip('2');
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.items.single.isActive, isFalse);
    cubit.setFilters(includeVoided: false);
    expect(cubit.state.items, isEmpty);
  });
}
