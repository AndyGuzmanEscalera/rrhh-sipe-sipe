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
    emit(state.copyWith(dateFrom: from, dateTo: to, preview: null, job: null));
  }

  void toggleContract(String contract) {
    final current = Set<String>.from(state.contractFilters);
    if (current.contains(contract)) {
      current.remove(contract);
    } else {
      current.add(contract);
    }
    emit(state.copyWith(contractFilters: current.toList(), preview: null));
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
          job: job,
          notice: 'Exportación en cola.',
        ));
        _watch(job.id);
      },
      err: (failure) =>
          emit(state.copyWith(loading: false, error: failure.message)),
    );
  }

  void _watch(String jobId) {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 2), (_) => _refresh(jobId));
    _refresh(jobId);
  }

  Future<void> _refresh(String jobId) async {
    final result = await _repository.bulkExportStatus(jobId);
    if (isClosed) return;
    result.when(
      ok: (job) {
        emit(state.copyWith(job: job));
        if (!job.isActive) {
          _poll?.cancel();
          _poll = null;
        }
      },
      err: (failure) => emit(state.copyWith(error: failure.message)),
    );
  }

  Future<List<int>?> download() async {
    final job = state.job;
    if (job == null || !job.isCompleted) return null;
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