import 'package:equatable/equatable.dart';
import 'package:failures/failures.dart';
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

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    emit(state.copyWith(loading: true));
    final shifts = await _repository.workShifts();
    shifts.when(
      ok: (rows) => emit(state.copyWith(shifts: rows.where((s) => s.active).toList())),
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

  Future<void> load() async {
    final result = await _repository.listMarkJustifications(
      active: state.onlyActive ? true : null,
    );
    if (isClosed) return;
    result.when(
      ok: (rows) => emit(state.copyWith(items: rows, loading: false, error: '')),
      err: (failure) =>
          emit(state.copyWith(loading: false, error: failure.message)),
    );
  }

  void filterActive(bool onlyActive) {
    emit(state.copyWith(onlyActive: onlyActive));
    load();
  }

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
      ok: (_) {
        emit(state.copyWith(
          saving: false,
          notice: current == null
              ? 'Justificativo registrado.'
              : 'Justificativo actualizado.',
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

  Future<bool> voidJustification(String id) async {
    if (state.saving) return false;
    emit(state.copyWith(saving: true, error: '', notice: ''));
    final result = await _repository.voidMarkJustification(id);
    if (isClosed) return false;
    return result.when(
      ok: (_) {
        emit(state.copyWith(saving: false, notice: 'Justificativo anulado.'));
        load();
        return true;
      },
      err: (failure) {
        emit(state.copyWith(saving: false, error: failure.message));
        return false;
      },
    );
  }

  Future<int?> previewRecipientCount({
    required String scopeType,
    List<String> shiftIds = const [],
    List<String> employeeIds = const [],
  }) async {
    if (scopeType == 'employees') return employeeIds.length;
    if (scopeType == 'shifts') {
      final ids = <String>{};
      for (final shiftId in shiftIds) {
        var page = 1;
        while (true) {
          final result = await _repository.employeesDirectory(
            page: page,
            pageSize: 200,
            isActive: true,
            shiftId: shiftId,
          );
          if (result case Err()) return null;
          final data = result.valueOrNull()!;
          ids.addAll(data.items.map((e) => e.id));
          if (page >= data.totalPages) break;
          page++;
        }
      }
      return ids.length;
    }
    var total = 0;
    var page = 1;
    while (true) {
      final result = await _repository.employeesDirectory(
        page: page,
        pageSize: 200,
        isActive: true,
      );
      if (result case Err()) return null;
      final data = result.valueOrNull()!;
      total += data.items.length;
      if (page >= data.totalPages) break;
      page++;
    }
    return total;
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