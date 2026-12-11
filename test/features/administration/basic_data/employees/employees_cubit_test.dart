import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/util/enums.dart';
import 'package:rrhh_sipe_sipe/features/administration/basic_data/employees/list_employees/cubit/employees_cubit.dart';
import 'package:failures/failures.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EmployeesCubit', () {
    late _FakeEmployeesAdminRepository repository;

    setUp(() {
      repository = _FakeEmployeesAdminRepository();
    });

    test('get carga list y paginación', () async {
      repository.listResult = Ok(
        AdminPage(
          items: [_entity],
          page: 1,
          pageSize: 20,
          total: 1,
          totalPages: 1,
        ),
      );
      final cubit = EmployeesCubit(repository);
      await cubit.get();

      expect(cubit.state.list.single.fullName, 'Juan Pérez');
      expect(cubit.state.generalStatus, GeneralStatus.success);
      await cubit.close();
    });

    test('changeSelected actualiza selected', () async {
      final cubit = EmployeesCubit(repository);
      cubit.changeSelected(_entity);

      expect(cubit.state.selected, _entity);
      await cubit.close();
    });

    test('precarga y combina búsqueda, estado, unidad, contrato y turno',
        () async {
      repository.listResult = Ok(AdminPage(
        items: [_entity, _inactive],
        page: 1,
        pageSize: 100,
        total: 2,
        totalPages: 1,
      ));
      final cubit = EmployeesCubit(repository);
      await cubit.get();
      cubit.filter('PEREZ 123456');
      await cubit.filterContractType('PLANTA');
      await cubit.filterShift('turno-1');
      cubit.filterUnit('u-1');
      expect(cubit.state.list, [_entity]);
      cubit.filterUnit('u-2');
      expect(cubit.state.list, isEmpty);
      cubit.filterUnit(null);
      await cubit.filterActive(false);
      expect(cubit.state.list, isEmpty);
      await cubit.filterContractType(null);
      await cubit.filterShift(null);
      expect(cubit.state.list, [_inactive]);
      expect(repository.listCalls, 1);
      expect(repository.lastSearch, isNull);
      expect(repository.lastIsActive, isNull);
      await cubit.close();
    });

    test('página y tamaño se aplican al catálogo en memoria', () async {
      repository.listResult = Ok(AdminPage(
        items: List.generate(
            24,
            (i) => EmployeeAdmin(
                  id: 'e-$i',
                  firstName: 'Nombre',
                  lastName: '$i',
                  isActive: true,
                  createdAt: _date,
                  updatedAt: _date,
                )),
        page: 1,
        pageSize: 100,
        total: 24,
        totalPages: 1,
      ));
      final cubit = EmployeesCubit(repository);
      await cubit.get();
      await cubit.changePage(2);
      expect(cubit.state.page, 2);
      expect(cubit.state.list, hasLength(4));
      await cubit.changePageSize(50);
      expect(cubit.state.pageSize, 50);
      expect(cubit.state.list, hasLength(24));
      expect(repository.listCalls, 1);
      await cubit.close();
    });

    test('deleteLogically quita el registro de la lista', () async {
      repository.listResult = Ok(
        AdminPage(
          items: [_entity],
          page: 1,
          pageSize: 20,
          total: 1,
          totalPages: 1,
        ),
      );
      repository.setActiveResult = Ok(
        EmployeeAdmin(
          id: 'e-1',
          firstName: 'Juan',
          lastName: 'Pérez',
          documentNumber: '123456',
          unitId: 'u-1',
          unitName: 'Recepción',
          positionId: 'p-1',
          positionName: 'Técnico',
          isActive: false,
          createdAt: _date,
          updatedAt: _date,
        ),
      );

      final cubit = EmployeesCubit(repository);
      await cubit.get();
      await cubit.deleteLogically(_entity);

      expect(cubit.state.list, isEmpty);
      expect(cubit.state.generalStatus, GeneralStatus.success);
      await cubit.close();
    });

    test('deleteLogically error por usuario activo vinculado', () async {
      const errorMessage = 'No se puede desactivar el funcionario porque tiene '
          'una cuenta de usuario activa vinculada';
      repository.setActiveResult = const Err(ValidationFailure(errorMessage));

      final cubit = EmployeesCubit(repository);
      await cubit.deleteLogically(_entity);

      expect(cubit.state.generalStatus, GeneralStatus.error);
      expect(cubit.state.dialogMessage.message, errorMessage);
      await cubit.close();
    });
  });
}

final _entity = EmployeeAdmin(
  id: 'e-1',
  firstName: 'Juan',
  lastName: 'Pérez',
  documentNumber: '123456',
  unitId: 'u-1',
  unitName: 'Recepción',
  positionId: 'p-1',
  positionName: 'Técnico',
  isActive: true,
  contractType: 'PLANTA',
  assignedShiftId: 'turno-1',
  createdAt: _date,
  updatedAt: _date,
);

final _inactive = EmployeeAdmin(
  id: 'e-2',
  firstName: 'Juan',
  lastName: 'Pérez',
  documentNumber: '123456',
  unitId: 'u-1',
  unitName: 'Recepción',
  positionId: 'p-1',
  positionName: 'Técnico',
  isActive: false,
  createdAt: _date,
  updatedAt: _date,
);

final _date = DateTime.utc(2026, 1, 1);

class _FakeEmployeesAdminRepository implements EmployeesAdminRepository {
  Result<AdminPage<EmployeeAdmin>, Failure>? listResult;
  Result<EmployeeAdmin, Failure>? setActiveResult;
  String? lastSearch;
  bool? lastIsActive;
  bool? lastSetActive;
  int listCalls = 0;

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
    lastSearch = search;
    lastIsActive = isActive;
    listCalls++;
    return listResult ??
        Ok(
          AdminPage(
            items: const [],
            page: page,
            pageSize: pageSize,
            total: 0,
            totalPages: 0,
          ),
        );
  }

  @override
  Future<Result<EmployeeAdmin, Failure>> setActive(
    String id, {
    required bool isActive,
  }) async {
    lastSetActive = isActive;
    return setActiveResult ??
        const Err(ServerFailure('setActive not configured'));
  }

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
