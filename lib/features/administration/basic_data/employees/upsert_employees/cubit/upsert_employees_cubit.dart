import 'package:rrhh_repository/rrhh_repository.dart' as repo;
import 'package:rrhh_sipe_sipe/core/helpers/dialog_message.dart';
import 'package:rrhh_sipe_sipe/core/helpers/status_state.dart';
import 'package:rrhh_sipe_sipe/core/util/enums.dart';
import 'package:equatable/equatable.dart';
import 'package:failures/failures.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

part 'upsert_employees_state.dart';

class UpsertEmployeesCubit extends Cubit<UpsertEmployeesState> {
  UpsertEmployeesCubit({
    required repo.EmployeesAdminRepository employeesRepository,
    required repo.OrganizationalUnitsAdminRepository unitsRepository,
    required repo.PositionsAdminRepository positionsRepository,
    repo.AttendanceRepository? attendanceRepository,
  })  : _employeesRepository = employeesRepository,
        _unitsRepository = unitsRepository,
        _positionsRepository = positionsRepository,
        _attendanceRepository = attendanceRepository,
        super(const UpsertEmployeesState());

  final repo.EmployeesAdminRepository _employeesRepository;
  final repo.OrganizationalUnitsAdminRepository _unitsRepository;
  final repo.PositionsAdminRepository _positionsRepository;

  final repo.AttendanceRepository? _attendanceRepository;
  String _initialShift = 'none';
  String? _createdEmployeeId;

  void selectShift(String value) => emit(state.copyWith(shiftSelection: value));

  Future<void> init(
      {repo.EmployeeAdmin? editing, bool readShifts = false}) async {
    final shiftsRequest =
        readShifts ? _attendanceRepository?.workShifts() : null;
    final assignmentsRequest = readShifts && editing != null
        ? _attendanceRepository?.shiftAssignments(employeeId: editing.id)
        : null;
    final unitsResult = await _catalog<repo.OrganizationalUnitAdmin>(
        (page) => _unitsRepository.list(
              page: page,
              pageSize: 100,
              isActive: true,
            ));
    if (isClosed) return;
    final positionsResult =
        await _catalog<repo.PositionAdmin>((page) => _positionsRepository.list(
              page: page,
              pageSize: 100,
              isActive: true,
            ));
    if (isClosed) return;

    if (unitsResult case Err(:final failure)) {
      emit(
        state.copyWith(
          catalogLoaded: true,
          generalStatus: GeneralStatus.error,
          dialogMessage: DialogMessage(
            title: 'Error',
            message: FailureGeneric.message(
              failure: failure,
              messageResult: 'No se pudieron cargar unidades activas',
            ),
          ),
        ),
      );
      return;
    }

    if (positionsResult case Err(:final failure)) {
      emit(
        state.copyWith(
          catalogLoaded: true,
          generalStatus: GeneralStatus.error,
          dialogMessage: DialogMessage(
            title: 'Error',
            message: FailureGeneric.message(
              failure: failure,
              messageResult: 'No se pudieron cargar cargos activos',
            ),
          ),
        ),
      );
      return;
    }

    final shifts = await shiftsRequest;
    final assignments = await assignmentsRequest;
    if (isClosed) return;
    final history = assignments?.valueOrNull() ?? [];
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    for (final row in history) {
      if (row.activeOn(today)) _initialShift = row.shiftId;
    }
    var shiftError = '';
    shifts?.when(ok: (_) {}, err: (failure) => shiftError = failure.message);
    assignments?.when(
        ok: (_) {}, err: (failure) => shiftError = failure.message);
    final unitsPage = unitsResult.valueOrNull()!;
    final positionsPage = positionsResult.valueOrNull()!;

    emit(
      state.copyWith(
        units: _unitsCatalog(
          units: unitsPage,
          editing: editing,
        ),
        positions: _positionsCatalog(
          positions: positionsPage,
          editing: editing,
        ),
        catalogLoaded: true,
        shifts: shifts?.valueOrNull() ?? [],
        assignments: history,
        shiftSelection: _initialShift,
        shiftError: shiftError,
      ),
    );
  }

  Future<Result<List<T>, Failure>> _catalog<T>(
      Future<Result<repo.AdminPage<T>, Failure>> Function(int page)
          load) async {
    final items = <T>[];
    var page = 1;
    while (true) {
      final result = await load(page);
      if (result case Err(:final failure)) return Err(failure);
      final data = result.valueOrNull()!;
      items.addAll(data.items);
      if (isClosed || page >= data.totalPages) return Ok(items);
      page++;
    }
  }

  Future<void> save({
    required String firstName,
    required String lastName,
    required String documentNumber,
    required String unitId,
    required String positionId,
    String? email,
    String? phone,
    String? contractType,
  }) async {
    if (isClosed || state.generalStatus == GeneralStatus.loading) return;
    emit(
      state.copyWith(
        generalStatus: GeneralStatus.loading,
        dialogMessage: const DialogMessage(
          message: 'Registrando funcionario...',
        ),
      ),
    );

    final input = repo.EmployeeInput(
      firstName: firstName.trim(),
      lastName: lastName.trim(),
      documentNumber: documentNumber.trim(),
      unitId: unitId,
      positionId: positionId,
      email: _optional(email),
      phone: _optional(phone),
      contractType: _optional(contractType),
    );
    final createdId = _createdEmployeeId;
    final result = createdId == null
        ? await _employeesRepository.create(input)
        : await _employeesRepository.update(createdId, input);
    if (isClosed) return;
    await result.when(
      ok: (employee) async {
        _createdEmployeeId = employee.id;
        await _finishSave(employee.id, 'Funcionario registrado correctamente.');
      },
      err: (failure) async {
        emit(
          state.copyWith(
            generalStatus: GeneralStatus.error,
            dialogMessage: DialogMessage(
              title: 'Error',
              message: FailureGeneric.message(
                failure: failure,
                messageResult: 'Error al registrar funcionario',
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> update({
    required repo.EmployeeAdmin entity,
    required String firstName,
    required String lastName,
    required String documentNumber,
    required String unitId,
    required String positionId,
    String? email,
    String? phone,
    String? contractType,
  }) async {
    if (isClosed || state.generalStatus == GeneralStatus.loading) return;
    emit(
      state.copyWith(
        generalStatus: GeneralStatus.loading,
        dialogMessage: const DialogMessage(
          message: 'Actualizando funcionario...',
        ),
      ),
    );

    final result = await _employeesRepository.update(
      entity.id,
      repo.EmployeeInput(
        firstName: firstName.trim(),
        lastName: lastName.trim(),
        documentNumber: documentNumber.trim(),
        unitId: unitId,
        positionId: positionId,
        email: _optional(email),
        phone: _optional(phone),
        contractType: _optional(contractType),
      ),
    );

    if (isClosed) return;
    await result.when(
      ok: (_) =>
          _finishSave(entity.id, 'Funcionario actualizado correctamente.'),
      err: (failure) async {
        emit(
          state.copyWith(
            generalStatus: GeneralStatus.error,
            dialogMessage: DialogMessage(
              title: 'Error',
              message: FailureGeneric.message(
                failure: failure,
                messageResult: 'Error al actualizar funcionario',
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _finishSave(String employeeId, String message) async {
    final repository = _attendanceRepository;
    if (repository != null && state.shiftSelection != _initialShift) {
      final wanted = state.shiftSelection;
      final result = await repository.changeShift(
          employeeId, wanted == 'none' ? null : wanted);
      if (isClosed) return;
      if (result case Err(:final failure)) {
        emit(state.copyWith(
          generalStatus: GeneralStatus.error,
          dialogMessage: DialogMessage(
            title: 'Asignación pendiente',
            message: 'Los datos del funcionario se guardaron. '
                'Puede reintentar el turno desde este formulario. ${failure.message}',
          ),
        ));
        return;
      }
      _initialShift = wanted;
    }
    emit(state.copyWith(
      generalStatus: GeneralStatus.success,
      dialogMessage: DialogMessage(title: 'Éxito', message: message),
    ));
  }

  List<repo.OrganizationalUnitAdmin> _unitsCatalog({
    required List<repo.OrganizationalUnitAdmin> units,
    repo.EmployeeAdmin? editing,
  }) {
    if (editing?.unitId == null) return units;

    final hasCurrentUnit = units.any((unit) => unit.id == editing!.unitId);
    if (hasCurrentUnit) return units;

    return [
      ...units,
      repo.OrganizationalUnitAdmin(
        id: editing!.unitId!,
        code: null,
        name: editing.unitName ?? editing.unitId!,
        isActive: false,
        createdAt: editing.createdAt,
        updatedAt: editing.updatedAt,
      ),
    ];
  }

  List<repo.PositionAdmin> _positionsCatalog({
    required List<repo.PositionAdmin> positions,
    repo.EmployeeAdmin? editing,
  }) {
    if (editing?.positionId == null) return positions;

    final hasCurrentPosition =
        positions.any((position) => position.id == editing!.positionId);
    if (hasCurrentPosition) return positions;

    return [
      ...positions,
      repo.PositionAdmin(
        id: editing!.positionId!,
        code: null,
        name: editing.positionName ?? editing.positionId!,
        isActive: false,
        createdAt: editing.createdAt,
        updatedAt: editing.updatedAt,
      ),
    ];
  }

  String? _optional(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }
}
