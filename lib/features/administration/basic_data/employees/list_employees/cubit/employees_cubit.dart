import 'package:rrhh_sipe_sipe/shared/employees/employee_search_normalize.dart';

import 'package:rrhh_repository/rrhh_repository.dart' as repo;
import 'package:rrhh_sipe_sipe/core/helpers/dialog_message.dart';
import 'package:rrhh_sipe_sipe/core/helpers/status_state.dart';
import 'package:rrhh_sipe_sipe/core/util/enums.dart';
import 'package:equatable/equatable.dart';
import 'package:failures/failures.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

part 'employees_state.dart';

class EmployeesCubit extends Cubit<EmployeesState> {
  EmployeesCubit(
    this._repository, {
    repo.AttendanceRepository? attendanceRepository,
  })  : _attendanceRepository = attendanceRepository,
        super(const EmployeesState());

  final repo.EmployeesAdminRepository _repository;
  final repo.AttendanceRepository? _attendanceRepository;
  List<repo.EmployeeAdmin> _catalog = const [];
  String? _unitFilter;
  int _listRequest = 0;
  bool _reloading = false;
  bool? _activeFilter = true;
  String? _contractTypeFilter;
  String? _shiftFilter;

  bool? get activeFilter => _activeFilter;
  String? get contractTypeFilter => _contractTypeFilter;
  String? get shiftFilter => _shiftFilter;

  Future<void> loadShiftCatalog() async {
    final attendance = _attendanceRepository;
    if (attendance == null) return;
    final result = await attendance.workShifts();
    if (isClosed) return;
    result.when(
      ok: (shifts) => emit(state.copyWith(
          shiftCatalog: shifts.where((shift) => shift.active).toList())),
      err: (_) {},
    );
  }

  String? get unitFilter => _unitFilter;
  Map<String, String> get units => {
        if (_unitFilter != null) _unitFilter!: 'Unidad seleccionada',
        for (final row in _catalog)
          if (row.unitId != null) row.unitId!: row.unitName ?? row.unitId!,
      };

  Set<String> get assignedShiftIds => {
        if (_shiftFilter != null && _shiftFilter != 'none') _shiftFilter!,
        for (final row in _catalog)
          if (row.assignedShiftId != null) row.assignedShiftId!,
      };

  Future<void> filterActive(bool? isActive) async {
    _activeFilter = isActive;
    _showPage(page: 1);
  }

  Future<void> filterContractType(String? value) async {
    _contractTypeFilter = value;
    _showPage(page: 1);
  }

  Future<void> filterShift(String? value) async {
    _shiftFilter = value;
    _showPage(page: 1);
  }

  void filterUnit(String? value) {
    _unitFilter = value;
    _showPage(page: 1);
  }

  void filter(String query) => _showPage(page: 1, query: query);

  Future<void> changePage(int page) async => _showPage(page: page);

  Future<void> changePageSize(int pageSize) async =>
      _showPage(page: 1, pageSize: pageSize);

  void changeSelected(repo.EmployeeAdmin? selected) {
    emit(state.copyWith(selected: selected));
  }

  List<repo.EmployeeAdmin> _matching(String query) => _catalog.where((row) {
        final contract = row.contractType?.toUpperCase() ?? 'UNSPECIFIED';
        final shift = row.assignedShiftId ?? 'none';
        return (_activeFilter == null || row.isActive == _activeFilter) &&
            (_contractTypeFilter == null || contract == _contractTypeFilter) &&
            (_shiftFilter == null || shift == _shiftFilter) &&
            (_unitFilter == null || row.unitId == _unitFilter) &&
            employeeMatchesSearch(row, query);
      }).toList();

  Future<List<repo.EmployeeAdmin>> employeesMatchingFilters() async =>
      _matching(state.query);

  Future<repo.BulkShiftAssignmentResult?> bulkAssignShift({
    required List<String> employeeIds,
    required String? shiftId,
    required DateTime effectiveFrom,
    required bool acknowledgeHistoricalVigence,
  }) async {
    final attendance = _attendanceRepository;
    if (attendance == null) return null;
    final iso = '${effectiveFrom.year.toString().padLeft(4, '0')}-'
        '${effectiveFrom.month.toString().padLeft(2, '0')}-'
        '${effectiveFrom.day.toString().padLeft(2, '0')}';
    final result = await attendance.bulkChangeShift(
      employeeIds: employeeIds,
      shiftId: shiftId,
      effectiveFrom: iso,
      acknowledgeHistoricalVigence: acknowledgeHistoricalVigence,
    );
    return result.when(ok: (value) => value, err: (_) => null);
  }

  void _showPage({required int page, int? pageSize, String? query}) {
    final search = query ?? state.query;
    final size = pageSize ?? state.pageSize;
    final rows = _matching(search);
    final pages = (rows.length / size).ceil();
    final current = page.clamp(1, pages == 0 ? 1 : pages);
    emit(state.copyWith(
      query: search,
      page: current,
      pageSize: size,
      total: rows.length,
      totalPages: pages,
      list: rows.skip((current - 1) * size).take(size).toList(),
    ));
  }

  Future<void> deleteLogically(repo.EmployeeAdmin item) async {
    if (!item.isActive) return;
    await _setActive(item, false);
  }

  Future<void> reactivate(repo.EmployeeAdmin item) async {
    if (item.isActive) return;
    await _setActive(item, true);
  }

  Future<void> _setActive(repo.EmployeeAdmin item, bool isActive) async {
    if (state.generalStatus == GeneralStatus.loading) return;

    emit(
      state.copyWith(
        generalStatus: GeneralStatus.loading,
        dialogMessage: DialogMessage(
          message: isActive
              ? 'Activando funcionario...'
              : 'Desactivando funcionario...',
        ),
      ),
    );

    final result = await _repository.setActive(
      item.id,
      isActive: isActive,
    );

    if (isClosed) return;

    await result.when(
      ok: (updated) async {
        _catalog = _catalog
            .map((row) => row.id == updated.id ? updated : row)
            .toList();
        _showPage(page: state.page);
        emit(state.copyWith(
          generalStatus: GeneralStatus.success,
          dialogMessage: DialogMessage(
            message: isActive
                ? 'Funcionario activado correctamente.'
                : 'Funcionario desactivado correctamente.',
          ),
        ));
      },
      err: (failure) async {
        emit(
          state.copyWith(
            generalStatus: GeneralStatus.error,
            dialogMessage: DialogMessage(
              title: 'Error',
              message: FailureGeneric.message(
                failure: failure,
                messageResult: 'No se pudo cambiar el estado del funcionario.',
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> get() async {
    if (isClosed || _reloading) return;
    _reloading = true;
    final request = ++_listRequest;
    emit(state.copyWith(
      generalStatus: GeneralStatus.loading,
      dialogMessage: DialogMessage(
        message: 'Cargando funcionarios...',
        showLoading: _catalog.isEmpty,
      ),
    ));
    final attendance = _attendanceRepository;
    final catalog = <String, repo.EmployeeAdmin>{};
    for (var page = 1;; page++) {
      final result = attendance == null
          ? await _repository.list(page: page, pageSize: 100)
          : await attendance.employeesDirectory(page: page, pageSize: 100);
      if (isClosed || request != _listRequest) return;
      if (result case Err(:final failure)) {
        _reloading = false;
        emit(state.copyWith(
          generalStatus: GeneralStatus.error,
          dialogMessage: DialogMessage(
              message: FailureGeneric.message(
            failure: failure,
            messageResult: 'Error al cargar funcionarios',
          )),
        ));
        return;
      }
      final data = result.valueOrNull()!;
      for (final row in data.items) {
        catalog[row.id] = row;
      }
      if (page >= data.totalPages) break;
    }
    _reloading = false;
    _catalog = catalog.values.toList();
    _showPage(page: state.page);
    emit(state.copyWith(
      generalStatus: GeneralStatus.success,
      dialogMessage: const DialogMessage(
          message: 'Funcionarios cargados', showSuccess: false),
    ));
  }
}
