part of 'special_schedules_cubit.dart';

class SpecialSchedulesState extends Equatable {
  const SpecialSchedulesState({
    this.schedules = const [],
    this.history = const [],
    this.historyFor,
    this.from,
    this.to,
    this.onlyActive = true,
    this.loading = false,
    this.saving = false,
    this.error = '',
    this.notice = '',
  });

  final List<SpecialSchedule> schedules;
  final List<SpecialScheduleAudit> history;
  final String? historyFor;
  final DateTime? from;
  final DateTime? to;
  final bool onlyActive;
  final bool loading;
  final bool saving;
  final String error;
  final String notice;

  SpecialSchedulesState copyWith({
    List<SpecialSchedule>? schedules,
    List<SpecialScheduleAudit>? history,
    String? historyFor,
    bool clearHistoryFor = false,
    DateTime? from,
    DateTime? to,
    bool? onlyActive,
    bool? loading,
    bool? saving,
    String? error,
    String? notice,
  }) =>
      SpecialSchedulesState(
        schedules: schedules ?? this.schedules,
        history: history ?? this.history,
        historyFor: clearHistoryFor ? null : historyFor ?? this.historyFor,
        from: from ?? this.from,
        to: to ?? this.to,
        onlyActive: onlyActive ?? this.onlyActive,
        loading: loading ?? this.loading,
        saving: saving ?? this.saving,
        error: error ?? this.error,
        notice: notice ?? this.notice,
      );

  @override
  List<Object?> get props => [
        schedules,
        history,
        historyFor,
        from,
        to,
        onlyActive,
        loading,
        saving,
        error,
        notice,
      ];
}
