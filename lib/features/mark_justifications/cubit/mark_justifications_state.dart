part of 'mark_justifications_cubit.dart';

class MarkJustificationsState extends Equatable {
  const MarkJustificationsState({
    this.loading = false,
    this.saving = false,
    this.items = const [],
    this.onlyActive = true,
    this.error = '',
    this.notice = '',
    this.history = const [],
    this.shifts = const [],
  });

  final bool loading;
  final bool saving;
  final List<MarkJustification> items;
  final bool onlyActive;
  final String error;
  final String notice;
  final List<MarkJustificationAudit> history;
  final List<WorkShift> shifts;

  MarkJustificationsState copyWith({
    bool? loading,
    bool? saving,
    List<MarkJustification>? items,
    bool? onlyActive,
    String? error,
    String? notice,
    List<MarkJustificationAudit>? history,
    List<WorkShift>? shifts,
  }) =>
      MarkJustificationsState(
        loading: loading ?? this.loading,
        saving: saving ?? this.saving,
        items: items ?? this.items,
        onlyActive: onlyActive ?? this.onlyActive,
        error: error ?? this.error,
        notice: notice ?? this.notice,
        history: history ?? this.history,
        shifts: shifts ?? this.shifts,
      );

  @override
  List<Object?> get props =>
      [loading, saving, items, onlyActive, error, notice, history, shifts];
}