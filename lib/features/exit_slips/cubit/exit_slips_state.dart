part of 'exit_slips_cubit.dart';

class ExitSlipsState extends Equatable {
  const ExitSlipsState({
    this.loading = false,
    this.saving = false,
    this.items = const [],
    this.page = 1,
    this.pageSize = 25,
    this.total = 0,
    this.totalPages = 1,
    this.search = '',
    this.dateFrom,
    this.dateTo,
    this.reasonCode,
    this.contractType,
    this.includeVoided = false,
    this.error = '',
    this.notice = '',
  });

  final bool loading;
  final bool saving;
  final List<AdminExitSlip> items;
  final int page;
  final int pageSize;
  final int total;
  final int totalPages;
  final String search;
  final DateTime? dateFrom;
  final DateTime? dateTo;
  final String? reasonCode;
  final String? contractType;
  final bool includeVoided;
  final String error;
  final String notice;

  ExitSlipsState copyWith({
    bool? loading,
    bool? saving,
    List<AdminExitSlip>? items,
    int? page,
    int? pageSize,
    int? total,
    int? totalPages,
    String? search,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? reasonCode,
    String? contractType,
    bool? includeVoided,
    String? error,
    String? notice,
  }) =>
      ExitSlipsState(
        loading: loading ?? this.loading,
        saving: saving ?? this.saving,
        items: items ?? this.items,
        page: page ?? this.page,
        pageSize: pageSize ?? this.pageSize,
        total: total ?? this.total,
        totalPages: totalPages ?? this.totalPages,
        search: search ?? this.search,
        dateFrom: dateFrom ?? this.dateFrom,
        dateTo: dateTo ?? this.dateTo,
        reasonCode: reasonCode ?? this.reasonCode,
        contractType: contractType ?? this.contractType,
        includeVoided: includeVoided ?? this.includeVoided,
        error: error ?? this.error,
        notice: notice ?? this.notice,
      );

  @override
  List<Object?> get props => [
        loading,
        saving,
        items,
        page,
        pageSize,
        total,
        totalPages,
        search,
        dateFrom,
        dateTo,
        reasonCode,
        contractType,
        includeVoided,
        error,
        notice,
      ];
}