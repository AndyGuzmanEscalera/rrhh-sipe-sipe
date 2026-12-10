import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:rrhh_repository/rrhh_repository.dart';

part 'special_schedules_state.dart';

/// Gestiona el calendario institucional: jornadas especiales por fecha.
class SpecialSchedulesCubit extends Cubit<SpecialSchedulesState> {
  SpecialSchedulesCubit(this._repository)
      : super(const SpecialSchedulesState());

  final AttendanceRepository _repository;
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    emit(state.copyWith(loading: true));
    final shifts = await _repository.workShifts();
    shifts.when(
      ok: (rows) => emit(state.copyWith(
          shifts: rows.where((shift) => shift.active).toList())),
      err: (_) {},
    );
    await load();
    if (!isClosed) emit(state.copyWith(loading: false));
  }

  Future<void> load() async {
    final result = await _repository.specialSchedules(
      from: state.from == null ? null : _date(state.from!),
      to: state.to == null ? null : _date(state.to!),
      active: state.onlyActive ? true : null,
    );
    if (isClosed) return;
    result.when(
      ok: (rows) => emit(state.copyWith(
        schedules: rows,
        loading: false,
        error: '',
      )),
      err: (failure) => emit(state.copyWith(
        loading: false,
        error: failure.message,
      )),
    );
  }

  void filter({DateTime? from, DateTime? to, bool? onlyActive}) {
    emit(state.copyWith(
      from: from ?? state.from,
      to: to ?? state.to,
      onlyActive: onlyActive ?? state.onlyActive,
    ));
    load();
  }

  /// Guarda la jornada institucional (crea o actualiza según el identificador).
  Future<bool> save({
    SpecialSchedule? current,
    required DateTime date,
    required String reason,
    required bool split,
    required String entryTime,
    required String exitTime,
    String? secondEntryTime,
    String? secondExitTime,
    required int entryTolerance,
    required int secondEntryTolerance,
    List<String> shiftIds = const [],
  }) async {
    if (state.saving) return false;
    final values = <String, Object?>{
      'date': _date(date),
      'reason': reason.trim(),
      'shift_type': split ? 'split' : 'single',
      'entry_time': entryTime,
      'exit_time': exitTime,
      'second_entry_time': split ? secondEntryTime : null,
      'second_exit_time': split ? secondExitTime : null,
      'entry_tolerance': entryTolerance,
      'second_entry_tolerance': split ? secondEntryTolerance : 0,
      'shift_ids': shiftIds,
      'is_active': current?.isActive ?? true,
    };
    emit(state.copyWith(saving: true, error: '', notice: ''));
    final result = current == null
        ? await _repository.createSpecialSchedule(values)
        : await _repository.updateSpecialSchedule(current.id, values);
    if (isClosed) return false;
    return result.when(
      ok: (_) {
        emit(state.copyWith(
          saving: false,
          notice: current == null
              ? 'Jornada institucional registrada.'
              : 'Jornada institucional actualizada.',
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

  /// Activa o desactiva una jornada institucional.
  Future<bool> toggleActive(SpecialSchedule schedule) async {
    if (state.saving) return false;
    emit(state.copyWith(saving: true, error: '', notice: ''));
    final result = await _repository.setSpecialScheduleActive(
        schedule.id, !schedule.isActive);
    if (isClosed) return false;
    return result.when(
      ok: (value) {
        emit(state.copyWith(
          saving: false,
          notice: value.isActive
              ? 'Jornada institucional activada.'
              : 'Jornada institucional desactivada.',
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

  Future<void> loadHistory(String id) async {
    final result = await _repository.specialScheduleHistory(id);
    if (isClosed) return;
    result.when(
      ok: (rows) => emit(state.copyWith(history: rows, historyFor: id)),
      err: (failure) => emit(state.copyWith(error: failure.message)),
    );
  }

  void clearHistory() =>
      emit(state.copyWith(history: const [], historyFor: null));

  void clearNotice() => emit(state.copyWith(notice: ''));

  static String _date(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
