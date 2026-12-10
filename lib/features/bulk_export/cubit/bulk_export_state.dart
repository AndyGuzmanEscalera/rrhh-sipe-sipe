part of 'bulk_export_cubit.dart';

class BulkExportState extends Equatable {
  const BulkExportState({
    this.loading = false,
    this.preview,
    this.job,
    this.error = '',
    this.notice = '',
    this.dateFrom,
    this.dateTo,
    this.contractFilters = const [],
  });

  final bool loading;
  final BulkExportPreview? preview;
  final BulkExportJob? job;
  final String error;
  final String notice;
  final DateTime? dateFrom;
  final DateTime? dateTo;
  final List<String> contractFilters;

  BulkExportState copyWith({
    bool? loading,
    BulkExportPreview? preview,
    BulkExportJob? job,
    String? error,
    String? notice,
    DateTime? dateFrom,
    DateTime? dateTo,
    List<String>? contractFilters,
  }) =>
      BulkExportState(
        loading: loading ?? this.loading,
        preview: preview ?? this.preview,
        job: job ?? this.job,
        error: error ?? this.error,
        notice: notice ?? this.notice,
        dateFrom: dateFrom ?? this.dateFrom,
        dateTo: dateTo ?? this.dateTo,
        contractFilters: contractFilters ?? this.contractFilters,
      );

  @override
  List<Object?> get props =>
      [loading, preview, job, error, notice, dateFrom, dateTo, contractFilters];
}