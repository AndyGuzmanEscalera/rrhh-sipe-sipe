part of 'dashboard_cubit.dart';

const _unset = Object();

class DashboardState extends Equatable {
  const DashboardState({
    this.loading = false,
    this.overview,
    this.error = '',
    this.partialError = '',
    this.rangeStart,
    this.rangeEnd,
  });

  final bool loading;
  final DashboardOverview? overview;
  final String error;
  final String partialError;
  final DateTime? rangeStart;
  final DateTime? rangeEnd;

  DashboardState copyWith({
    bool? loading,
    Object? overview = _unset,
    String? error,
    String? partialError,
    DateTime? rangeStart,
    DateTime? rangeEnd,
  }) =>
      DashboardState(
        loading: loading ?? this.loading,
        overview: identical(overview, _unset)
            ? this.overview
            : overview as DashboardOverview?,
        error: error ?? this.error,
        partialError: partialError ?? this.partialError,
        rangeStart: rangeStart ?? this.rangeStart,
        rangeEnd: rangeEnd ?? this.rangeEnd,
      );

  @override
  List<Object?> get props =>
      [loading, overview, error, partialError, rangeStart, rangeEnd];
}