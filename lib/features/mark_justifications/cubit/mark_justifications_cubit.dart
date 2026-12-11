import 'package:flutter/material.dart' show DateTimeRange;
import 'package:rrhh_sipe_sipe/core/datetime/institutional_clock.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/shared/employees/employee_directory_catalog.dart';
import 'package:rrhh_sipe_sipe/shared/employees/employee_directory_service.dart';

part 'mark_justifications_state.dart';

class MarkJustificationsCubit extends Cubit<MarkJustificationsState> {
  MarkJustificationsCubit(this._repository, this._employeeDirectory)
      : super(const MarkJustificationsState());

  final AttendanceRepository _repository;
  final EmployeeDirectoryService _employeeDirectory;
  EmployeeDirectoryCatalog get employeeCatalog => _employeeDirectory.catalog;
  bool _initialized = false;
  var period = InstitutionalClock.currentMonth();

  Future<void> setPeriod(DateTime from, DateTime to) =>
      _load(DateTimeRange(start: from, end: to));

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    final shifts = await _repository.workShifts();
    shifts.when(
      ok: (rows) =>
          emit(state.copyWith(shifts: rows.where((s) => s.active).toList())),
      err: (_) {},
    );
    await Future.wait([
      load(),
      _employeeDirectory.ensureLoaded(_repository),
    ]);
    if (!isClosed) emit(state.copyWith(loading: false));
  }

  Future<void> refreshEmployeeCatalog() =>
      _employeeDirectory.refresh(_repository);

  Future<void> load() => _load(period);

  Future<void> _load(DateTimeRange range) async {
    if (isClosed || state.loading) return;
    emit(state.copyWith(loading: true, error: ''));
    const pageSize = 100;
    final rows = <String, MarkJustification>{};
    for (var page = 1;; page++) {
      final result = await _repository.listMarkJustifications(
        dateFrom: range.start,
        dateTo: range.end,
        page: page,
        pageSize: pageSize,
      );
      if (isClosed) return;
      final data = result.valueOrNull();
      if (data == null) {
        emit(state.copyWith(
            loading: false, error: result.failureOrNull()!.message));
        return;
      }
      for (final row in data) {
        rows[row.id] = row;
      }
      if (data.length < pageSize) break;
    }
    period = range;
    emit(state.copyWith(loading: false, items: rows.values.toList()));
  }

  void filterActive(bool onlyActive) =>
      emit(state.copyWith(onlyActive: onlyActive));

  Future<bool> save({
    MarkJustification? current,
    required DateTime startsAt,
    required DateTime endsAt,
    required String reason,
    required String scopeType,
    List<String> shiftIds = const [],
    List<String> employeeIds = const [],
  }) async {
    if (state.saving) return false;
    emit(state.copyWith(saving: true, error: '', notice: ''));
    final result = await _repository.saveMarkJustification(
      id: current?.id,
      startsAt: startsAt,
      endsAt: endsAt,
      reason: reason,
      scopeType: scopeType,
      shiftIds: shiftIds,
      employeeIds: employeeIds,
    );
    if (isClosed) return false;
    return result.when(
      ok: (row) {
        emit(state.copyWith(
          saving: false,
          items: _updatedItems(row),
          notice: current == null
              ? 'Justificativo registrado.'
              : 'Justificativo actualizado.',
        ));
        return true;
      },
      err: (failure) {
        emit(state.copyWith(saving: false, error: failure.message));
        return false;
      },
    );
  }

  Future<bool> voidJustification(String id) async {
    if (state.saving) return false;
    emit(state.copyWith(saving: true, error: '', notice: ''));
    final result = await _repository.voidMarkJustification(id);
    if (isClosed) return false;
    return result.when(
      ok: (row) {
        emit(state.copyWith(saving: false, notice: 'Justificativo anulado.'));
        return true;
      },
      err: (failure) {
        emit(state.copyWith(saving: false, error: failure.message));
        return false;
      },
    );
  }

  List<MarkJustification> _updatedItems(MarkJustification row) {
    final rows = state.items.where((item) => item.id != row.id).toList();
    final end = DateTime(period.end.year, period.end.month, period.end.day + 1);
    if (!row.endsAt.isBefore(period.start) && row.startsAt.isBefore(end)) {
      rows.add(row);
      rows.sort((a, b) => b.startsAt.compareTo(a.startsAt));
    }
    return rows;
  }

  Future<int?> previewRecipientCount({
    required String scopeType,
    List<String> shiftIds = const [],
    List<String> employeeIds = const [],
  }) async {
    if (scopeType == 'employees') return employeeIds.toSet().length;
    await _employeeDirectory.ensureLoaded(_repository);
    if (!_employeeDirectory.catalog.ready) return null;
    final rows = _employeeDirectory.catalog.items;
    final selectedShifts = shiftIds.toSet();
    return rows
        .where((row) =>
            scopeType != 'shifts' ||
            selectedShifts.contains(row.assignedShiftId))
        .map((row) => row.id)
        .toSet()
        .length;
  }

  Future<void> loadHistory(String id) async {
    final result = await _repository.markJustificationHistory(id);
    if (isClosed) return;
    result.when(
      ok: (rows) => emit(state.copyWith(history: rows)),
      err: (failure) => emit(state.copyWith(error: failure.message)),
    );
  }

  void clearHistory() => emit(state.copyWith(history: const []));
  void clearNotice() => emit(state.copyWith(notice: ''));
}
