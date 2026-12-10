import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/shared/employees/employee_directory_catalog.dart';
import 'package:rrhh_sipe_sipe/shared/employees/employee_directory_service.dart';

part 'exit_slips_state.dart';

class ExitSlipsCubit extends Cubit<ExitSlipsState> {
  ExitSlipsCubit(this._repository, this._employeeDirectory)
      : super(const ExitSlipsState());

  final AttendanceRepository _repository;
  final EmployeeDirectoryService _employeeDirectory;
  EmployeeDirectoryCatalog get employeeCatalog => _employeeDirectory.catalog;
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    await Future.wait([
      load(),
      _employeeDirectory.ensureLoaded(_repository),
    ]);
  }

  Future<void> refreshEmployeeCatalog() =>
      _employeeDirectory.refresh(_repository);

  Future<void> load({int? page}) async {
    emit(state.copyWith(loading: true, error: ''));
    final target = page ?? state.page;
    final result = await _repository.listAdminExitSlips(
      page: target,
      pageSize: state.pageSize,
      search: state.search.isEmpty ? null : state.search,
      dateFrom: state.dateFrom,
      dateTo: state.dateTo,
      reasonCode: state.reasonCode,
      contractType: state.contractType,
      includeVoided: state.includeVoided,
    );
    if (isClosed) return;
    result.when(
      ok: (data) => emit(state.copyWith(
        loading: false,
        items: data.items,
        page: data.page,
        total: data.total,
        totalPages: data.totalPages,
      )),
      err: (failure) =>
          emit(state.copyWith(loading: false, error: failure.message)),
    );
  }

  void setFilters({
    String? search,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? reasonCode,
    String? contractType,
    bool? includeVoided,
  }) {
    emit(state.copyWith(
      search: search ?? state.search,
      dateFrom: dateFrom,
      dateTo: dateTo,
      reasonCode: reasonCode,
      contractType: contractType,
      includeVoided: includeVoided ?? state.includeVoided,
      page: 1,
    ));
    load();
  }

  Future<bool> voidSlip(String authorizationId) async {
    if (state.saving) return false;
    emit(state.copyWith(saving: true, error: '', notice: ''));
    final result = await _repository.voidAdminExitSlip(authorizationId);
    if (isClosed) return false;
    return result.when(
      ok: (_) {
        emit(state.copyWith(
          saving: false,
          notice: 'Papeleta anulada.',
        ));
        load();
        return true;
      },
      err: (failure) {
        emit(state.copyWith(saving: false, error: failure.message));
        return false;
      },
    );
  }

  void clearNotice() => emit(state.copyWith(notice: ''));
}