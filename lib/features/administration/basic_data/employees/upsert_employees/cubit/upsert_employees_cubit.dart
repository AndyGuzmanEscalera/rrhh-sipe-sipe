import 'package:rrhh_repository/rrhh_repository.dart' as repo;
import 'package:rrhh_sipe_sipe/core/helpers/dialog_message.dart';
import 'package:rrhh_sipe_sipe/core/helpers/status_state.dart';
import 'package:rrhh_sipe_sipe/core/util/enums.dart';
import 'package:rrhh_sipe_sipe/features/administration/basic_data/employees/upsert_employees/helpers/employee_shift_labels.dart';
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
  String? _createdEmployeeId;

  void selectShift(String value) {
    final today = DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    emit(state.copyWith(
      shiftSelection: value,
      shiftEffectiveFrom: value == state.initialShiftSelection ? null : day,
      clearShiftEffectiveFrom: value == state.initialShiftSelection,
    ));
  }

  void setShiftEffectiveFrom(DateTime value) {
    emit(state.copyWith(
      shiftEffectiveFrom: DateTime(value.year, value.month, value.day),
    ));
  }

  Future<void> init({repo.EmployeeAdmin? editing}) async {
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

    if (isClosed) return;
    final unitsPage = unitsResult.valueOrNull()!;
    final positionsPage = positionsResult.valueOrNull()!;

    var shifts = const <repo.WorkShift>[];
    var assignments = const <repo.EmployeeShiftAssignment>[];
    var shiftSelection = employeeShiftNoneValue;
    var shiftCatalogAvailable = false;
    var shiftError = '';

    final attendance = _attendanceRepository;
    if (attendance != null) {
      final shiftsResult = await attendance.workShifts();
      if (isClosed) return;
      shiftsResult.when(
        ok: (items) {
          shifts = items;
          shiftCatalogAvailable = true;
        },
        err: (failure) {
          shiftError = FailureGeneric.message(
            failure: failure,
            messageResult: 'No se pudieron cargar los turnos',
          );
        },
      );

      if (editing != null) {
        final directoryShift = editing.assignedShiftId;
        if (directoryShift != null && directoryShift.isNotEmpty) {
          shiftSelection = directoryShift;
        }
        if (shiftCatalogAvailable) {
          final assignmentsResult =
              await attendance.shiftAssignments(employeeId: editing.id);
          if (isClosed) return;
          assignmentsResult.when(
            ok: (rows) => assignments = rows,
            err: (failure) {
              shiftError = FailureGeneric.message(
                failure: failure,
                messageResult: 'No se pudo consultar el turno asignado',
              );
            },
          );
          final currentId = currentEmployeeShiftId(assignments, DateTime.now());
          shiftSelection =
              currentId == null ? employeeShiftNoneValue : currentId;
        }
      }
    }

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
        shifts: shifts,
        assignments: assignments,
        shiftSelection: shiftSelection,
        initialShiftSelection: shiftSelection,
        shiftCatalogAvailable: shiftCatalogAvailable,
        shiftError: shiftError,
        catalogLoaded: true,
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
    bool acknowledgeHistoricalVigence = false,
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
        final shiftMessage = await _persistShiftIfNeeded(
          employee.id,
          isCreate: createdId == null,
          acknowledgeHistoricalVigence: acknowledgeHistoricalVigence,
        );
        if (isClosed) return;
        if (shiftMessage != null) {
          emit(
            state.copyWith(
              generalStatus: GeneralStatus.error,
              dialogMessage: DialogMessage(
                title: 'Turno no asignado',
                message:
                    'El funcionario se guardó en Correspondencia, pero el turno no se pudo asignar: $shiftMessage',
              ),
            ),
          );
          return;
        }
        await _refreshShiftState(employee.id);
        if (isClosed) return;
        emit(state.copyWith(
          generalStatus: GeneralStatus.success,
          dialogMessage: const DialogMessage(
              title: 'Éxito', message: 'Funcionario registrado correctamente.'),
        ));
      },
      err: (failure) {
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
    bool acknowledgeHistoricalVigence = false,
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
      ok: (_) async {
        final shiftMessage = await _persistShiftIfNeeded(
          entity.id,
          acknowledgeHistoricalVigence: acknowledgeHistoricalVigence,
        );
        if (isClosed) return;
        if (shiftMessage != null) {
          emit(
            state.copyWith(
              generalStatus: GeneralStatus.error,
              dialogMessage: DialogMessage(
                title: 'Turno no actualizado',
                message:
                    'Los datos del funcionario se actualizaron, pero el turno no se pudo guardar: $shiftMessage',
              ),
            ),
          );
          return;
        }
        await _refreshShiftState(entity.id);
        if (isClosed) return;
        emit(state.copyWith(
          generalStatus: GeneralStatus.success,
          dialogMessage: const DialogMessage(
              title: 'Éxito',
              message: 'Funcionario actualizado correctamente.'),
        ));
      },
      err: (failure) {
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

  Future<String?> _persistShiftIfNeeded(String employeeId,
      {bool isCreate = false, bool acknowledgeHistoricalVigence = false}) async {
    final attendance = _attendanceRepository;
    if (attendance == null || !state.shiftCatalogAvailable) return null;
    if (!state.shiftAssignmentChanged) return null;

    final removing = state.shiftSelection == employeeShiftNoneValue;
    final shiftId = removing ? null : state.shiftSelection;
    final effective = state.shiftEffectiveFrom;
    final today = DateTime.now();
    final todayDay = DateTime(today.year, today.month, today.day);
    String? effectiveIso;
    var acknowledge = acknowledgeHistoricalVigence;
    if (effective != null) {
      final day = DateTime(effective.year, effective.month, effective.day);
      effectiveIso =
          '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
      if (day.isBefore(todayDay) && !acknowledge) {
        return '__shift_historical_vigence__';
      }
      if (day.isBefore(todayDay)) acknowledge = true;
    }
    final result = await attendance.changeShift(
      employeeId,
      shiftId,
      effectiveFrom: effectiveIso,
      acknowledgeHistoricalVigence: acknowledge,
    );
    return result.when(
      ok: (persisted) {
        final expected = shiftId;
        final actual = persisted?.shiftId;
        if (expected == null && actual != null) {
          return 'El turno no se retiró en RRHH.';
        }
        if (expected != null && actual != expected) {
          return 'El servidor confirmó un turno distinto al seleccionado.';
        }
        return null;
      },
      err: (failure) => FailureGeneric.message(
        failure: failure,
        messageResult: 'Error al asignar el turno',
      ),
    );
  }

  Future<void> _refreshShiftState(String employeeId) async {
    final attendance = _attendanceRepository;
    if (attendance == null || !state.shiftCatalogAvailable) return;
    var shifts = state.shifts;
    var assignments = state.assignments;
    final catalog = await attendance.workShifts();
    catalog.when(
      ok: (items) => shifts = items,
      err: (_) {},
    );
    final rows = await attendance.shiftAssignments(employeeId: employeeId);
    rows.when(
      ok: (value) => assignments = value,
      err: (_) {},
    );
    final currentId = currentEmployeeShiftId(assignments, DateTime.now());
    final selection =
        currentId == null ? employeeShiftNoneValue : currentId;
    emit(state.copyWith(
      shifts: shifts,
      assignments: assignments,
      shiftSelection: selection,
      initialShiftSelection: selection,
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