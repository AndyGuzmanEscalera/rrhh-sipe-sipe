part of 'upsert_employees_cubit.dart';

class UpsertEmployeesState extends Equatable implements StatusState {
  const UpsertEmployeesState({
    this.units = const [],
    this.positions = const [],
    this.catalogLoaded = false,
    this.shifts = const [],
    this.assignments = const [],
    this.shiftSelection = 'none',
    this.initialShiftSelection = 'none',
    this.shiftEffectiveFrom,
    this.shiftCatalogAvailable = false,
    this.shiftError = '',
    this.dialogMessage = const DialogMessage.empty(),
    this.generalStatus = GeneralStatus.initial,
  });

  final List<repo.OrganizationalUnitAdmin> units;
  final List<repo.PositionAdmin> positions;
  final bool catalogLoaded;
  final List<repo.WorkShift> shifts;
  final List<repo.EmployeeShiftAssignment> assignments;
  final String shiftSelection;
  final String initialShiftSelection;
  final DateTime? shiftEffectiveFrom;
  final bool shiftCatalogAvailable;

  bool get shiftAssignmentChanged => shiftSelection != initialShiftSelection;
  final String shiftError;

  bool get catalogReady =>
      catalogLoaded && units.isNotEmpty && positions.isNotEmpty;

  repo.WorkShift? get selectedShift {
    if (shiftSelection == 'none') return null;
    for (final shift in shifts) {
      if (shift.id == shiftSelection) return shift;
    }
    return null;
  }

  @override
  final DialogMessage dialogMessage;

  @override
  final GeneralStatus generalStatus;

  UpsertEmployeesState copyWith({
    List<repo.OrganizationalUnitAdmin>? units,
    List<repo.PositionAdmin>? positions,
    bool? catalogLoaded,
    List<repo.WorkShift>? shifts,
    List<repo.EmployeeShiftAssignment>? assignments,
    String? shiftSelection,
    String? initialShiftSelection,
    DateTime? shiftEffectiveFrom,
    bool clearShiftEffectiveFrom = false,
    bool? shiftCatalogAvailable,
    String? shiftError,
    DialogMessage? dialogMessage,
    GeneralStatus? generalStatus,
  }) {
    return UpsertEmployeesState(
      units: units ?? this.units,
      positions: positions ?? this.positions,
      catalogLoaded: catalogLoaded ?? this.catalogLoaded,
      shifts: shifts ?? this.shifts,
      assignments: assignments ?? this.assignments,
      shiftSelection: shiftSelection ?? this.shiftSelection,
      initialShiftSelection: initialShiftSelection ?? this.initialShiftSelection,
      shiftEffectiveFrom: clearShiftEffectiveFrom
          ? null
          : (shiftEffectiveFrom ?? this.shiftEffectiveFrom),
      shiftCatalogAvailable: shiftCatalogAvailable ?? this.shiftCatalogAvailable,
      shiftError: shiftError ?? this.shiftError,
      dialogMessage: dialogMessage ?? this.dialogMessage,
      generalStatus: generalStatus ?? this.generalStatus,
    );
  }

  @override
  List<Object?> get props => [
        units,
        positions,
        catalogLoaded,
        shifts,
        assignments,
        shiftSelection,
        initialShiftSelection,
        shiftEffectiveFrom,
        shiftCatalogAvailable,
        shiftError,
        dialogMessage,
        generalStatus,
      ];
}