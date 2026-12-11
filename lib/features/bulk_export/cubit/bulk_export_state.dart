part of 'bulk_export_cubit.dart';

class BulkExportState extends Equatable {
  const BulkExportState({
    this.loading = false,
    this.preview,
    this.history = const [],
    this.historyLoading = false,
    this.historyError = '',
    this.hasMore = false,
    this.error = '',
    this.notice = '',
    this.dateFrom,
    this.dateTo,
    this.contractFilters = const [],
  });

  final bool loading;
  final BulkExportPreview? preview;
  final List<BulkExportJob> history;
  final bool historyLoading, hasMore;
  final String historyError;
  final String error;
  final String notice;
  final DateTime? dateFrom;
  final DateTime? dateTo;
  final List<String> contractFilters;

  BulkExportState copyWith({
    bool? loading,
    BulkExportPreview? preview,
    List<BulkExportJob>? history,
    bool? historyLoading,
    bool? hasMore,
    String? historyError,
    bool clearPreview = false,
    String? error,
    String? notice,
    DateTime? dateFrom,
    DateTime? dateTo,
    List<String>? contractFilters,
  }) =>
      BulkExportState(
        loading: loading ?? this.loading,
        preview: clearPreview ? null : preview ?? this.preview,
        history: history ?? this.history,
        historyLoading: historyLoading ?? this.historyLoading,
        historyError: historyError ?? this.historyError,
        hasMore: hasMore ?? this.hasMore,
        error: error ?? this.error,
        notice: notice ?? this.notice,
        dateFrom: dateFrom ?? this.dateFrom,
        dateTo: dateTo ?? this.dateTo,
        contractFilters: contractFilters ?? this.contractFilters,
      );

  @override
  List<Object?> get props => [
        loading,
        preview,
        history,
        historyLoading,
        historyError,
        hasMore,
        error,
        notice,
        dateFrom,
        dateTo,
        contractFilters
      ];
}
