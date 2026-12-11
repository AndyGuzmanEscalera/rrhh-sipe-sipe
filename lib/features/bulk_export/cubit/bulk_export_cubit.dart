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

  Future<void> startJob() async {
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

  static const _pageSize = 25;
  int _historyRequest = 0;

  Future<void> loadHistory({bool more = false, bool polling = false}) async {
    if (more && state.historyLoading) return;
    final request = ++_historyRequest;
    _poll?.cancel();
    final offset = more ? state.history.length : 0;
    final limit = polling
        ? state.history.length.clamp(_pageSize, 100).toInt()
        : _pageSize;
    if (!polling) emit(state.copyWith(historyLoading: true, historyError: ''));
    final result =
        await _repository.bulkExportHistory(offset: offset, limit: limit);
    if (isClosed || request != _historyRequest) return;
    result.when(
      ok: (jobs) {
        final rows = more ? [...state.history, ...jobs] : jobs;
        final unique = {for (final job in rows) job.id: job};
        emit(state.copyWith(
            history: unique.values.toList(),
            historyLoading: false,
            historyError: '',
            hasMore: jobs.length == limit));
      },
      err: (failure) => emit(
          state.copyWith(historyLoading: false, historyError: failure.message)),
    );
    if (state.history.any((job) => job.isActive)) {
      _poll =
          Timer(const Duration(seconds: 4), () => loadHistory(polling: true));
    }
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
