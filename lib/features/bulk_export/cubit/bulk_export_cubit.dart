import 'package:flutter/material.dart' show DateTimeRange;
import 'package:rrhh_sipe_sipe/core/datetime/institutional_clock.dart';
import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:rrhh_repository/rrhh_repository.dart';

part 'bulk_export_state.dart';

class BulkExportCubit extends Cubit<BulkExportState> {
  BulkExportCubit(this._repository) : super(const BulkExportState());

  final AttendanceRepository _repository;
  Timer? _poll;

  @override
  Future<void> close() {
    _poll?.cancel();
    return super.close();
  }

  void setRange({required DateTime from, required DateTime to}) {
    emit(state.copyWith(dateFrom: from, dateTo: to, clearPreview: true));
  }

  void toggleContract(String contract) {
    final current = Set<String>.from(state.contractFilters);
    if (current.contains(contract)) {
      current.remove(contract);
    } else {
      current.add(contract);
    }
    emit(state.copyWith(contractFilters: current.toList(), clearPreview: true));
  }

  Future<void> preview() async {
    final from = state.dateFrom;
    final to = state.dateTo;
    if (from == null || to == null) {
      emit(state.copyWith(error: 'Seleccione el rango de fechas.'));
      return;
    }
    emit(state.copyWith(loading: true, error: ''));
    final result = await _repository.previewBulkExport(
      dateFrom: from,
      dateTo: to,
      contractFilters: state.contractFilters,
    );
    if (isClosed) return;
    result.when(
      ok: (value) => emit(state.copyWith(loading: false, preview: value)),
      err: (failure) =>
          emit(state.copyWith(loading: false, error: failure.message)),
    );
  }

  Future<void> startJob({String outputFormat = 'zip'}) async {
    final from = state.dateFrom;
    final to = state.dateTo;
    if (from == null || to == null) {
      emit(state.copyWith(error: 'Seleccione el rango de fechas.'));
      return;
    }
    emit(state.copyWith(loading: true, error: '', notice: ''));
    final result = await _repository.startBulkExport(
      dateFrom: from,
      dateTo: to,
      contractFilters: state.contractFilters,
      outputFormat: outputFormat,
    );
    if (isClosed) return;
    result.when(
      ok: (job) {
        emit(state.copyWith(
          loading: false,
          history: [job, ...state.history.where((row) => row.id != job.id)],
          notice: 'Exportación en cola.',
        ));
        loadHistory();
      },
      err: (failure) =>
          emit(state.copyWith(loading: false, error: failure.message)),
    );
  }

  bool _refreshingHistory = false;
  var historyPeriod = InstitutionalClock.currentMonth();

  Future<void> setHistoryPeriod(DateTimeRange value) => _loadHistory(value);
  Future<void> loadHistory() => _loadHistory(historyPeriod);

  Future<void> _loadHistory(DateTimeRange period) async {
    if (isClosed || _refreshingHistory) return;
    _refreshingHistory = true;
    _poll?.cancel();
    emit(state.copyWith(historyLoading: true, historyError: ''));
    const limit = 100;
    final rows = <String, BulkExportJob>{};
    for (var offset = 0;; offset += limit) {
      final result =
          await _repository.bulkExportHistory(offset: offset, limit: limit);
      if (isClosed) return;
      final jobs = result.valueOrNull();
      if (jobs == null) {
        emit(state.copyWith(
            historyLoading: false,
            historyError: result.failureOrNull()!.message));
        break;
      }
      var reachedEarlier = false;
      for (final job in jobs) {
        final stamp = job.createdAt;
        final today = stamp == null
            ? null
            : InstitutionalClock.dateOnly(
                InstitutionalClock.asInstitutionalTime(stamp));
        if (today != null && today.isBefore(period.start) && !job.isActive) {
          reachedEarlier = true;
        } else if (job.isActive ||
            today == null ||
            !today.isAfter(period.end)) {
          rows[job.id] = job;
        }
      }
      if (jobs.length < limit || reachedEarlier) {
        historyPeriod = period;
        emit(state.copyWith(
            history: rows.values.toList(), historyLoading: false));
        break;
      }
    }
    _refreshingHistory = false;
    _schedulePoll();
  }

  void _schedulePoll() {
    if (state.history.any((job) => job.isActive)) {
      _poll = Timer(const Duration(seconds: 4), _refreshActive);
    }
  }

  Future<void> _refreshActive() async {
    if (isClosed || _refreshingHistory) return;
    _refreshingHistory = true;
    emit(state.copyWith(historyLoading: true));
    final active = state.history.where((job) => job.isActive).toList();
    for (final job in active) {
      final result = await _repository.bulkExportStatus(job.id);
      if (isClosed) return;
      final updated = result.valueOrNull();
      if (updated != null) {
        emit(state.copyWith(history: [
          for (final row in state.history) row.id == updated.id ? updated : row,
        ]));
      }
    }
    _refreshingHistory = false;
    emit(state.copyWith(historyLoading: false));
    _schedulePoll();
  }

  Future<List<int>?> download(BulkExportJob job) async {
    if (state.loading || !job.isCompleted) return null;
    emit(state.copyWith(loading: true, error: ''));
    final result = await _repository.downloadBulkExport(job.id);
    if (isClosed) return null;
    return result.when(
      ok: (bytes) {
        emit(state.copyWith(loading: false));
        return bytes;
      },
      err: (failure) {
        emit(state.copyWith(loading: false, error: failure.message));
        return null;
      },
    );
  }

  void clearNotice() => emit(state.copyWith(notice: ''));
}
