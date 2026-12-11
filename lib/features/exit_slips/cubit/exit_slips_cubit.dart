import 'package:rrhh_sipe_sipe/core/datetime/institutional_clock.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/searchable_list_toolbar.dart';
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
    final month = InstitutionalClock.currentMonth();
    emit(state.copyWith(dateFrom: month.start, dateTo: month.end));
    await Future.wait([
      load(),
      _employeeDirectory.ensureLoaded(_repository),
    ]);
  }

  Future<void> refreshEmployeeCatalog() =>
      _employeeDirectory.refresh(_repository);

  List<AdminExitSlip> _catalog = const [];

  Future<void> load({int? page}) async {
    if (isClosed) return;
    if (page != null) {
      _apply(page);
      return;
    }
    await _reload(state.dateFrom, state.dateTo);
  }

  Future<void> _reload(DateTime? from, DateTime? to) async {
    if (state.loading || isClosed) return;
    emit(state.copyWith(loading: true, error: ''));
    final rows = <String, AdminExitSlip>{};
    for (var current = 1;; current++) {
      final result = await _repository.listAdminExitSlips(
        page: current,
        pageSize: 100,
        includeVoided: true,
        dateFrom: from,
        dateTo: to,
      );
      if (isClosed) return;
      final data = result.valueOrNull();
      if (data == null) {
        emit(state.copyWith(
            loading: false,
            error: result.failureOrNull()?.message ??
                'No se pudo recargar el listado.'));
        return;
      }
      for (final row in data.items) {
        rows[row.id] = row;
      }
      if (current >= data.totalPages) break;
    }
    _catalog = rows.values.toList();
    _apply(from == state.dateFrom && to == state.dateTo ? state.page : 1);
    emit(state.copyWith(loading: false, dateFrom: from, dateTo: to));
  }

  void setFilters({String? search, bool? includeVoided}) {
    emit(state.copyWith(search: search, includeVoided: includeVoided));
    _apply(1);
  }

  Future<void> setPeriod(DateTime from, DateTime to) async {
    if (state.loading || (from == state.dateFrom && to == state.dateTo)) return;
    await _reload(from, to);
  }

  void _apply(int page) {
    final filtered = _catalog
        .where((row) =>
            (state.includeVoided || row.isActive) &&
            matchesListSearch(state.search, [
              row.employeeName,
              row.employeeCi,
              row.reason,
              row.detail,
              row.observation,
            ]))
        .toList();
    final pages =
        (filtered.length / state.pageSize).ceil().clamp(1, filtered.length + 1);
    final current = page.clamp(1, pages);
    emit(state.copyWith(
      page: current,
      totalPages: pages,
      total: filtered.length,
      items: filtered
          .skip((current - 1) * state.pageSize)
          .take(state.pageSize)
          .toList(),
    ));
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
