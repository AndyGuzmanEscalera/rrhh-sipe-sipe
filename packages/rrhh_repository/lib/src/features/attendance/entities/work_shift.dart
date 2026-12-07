class ShiftBlock {
  const ShiftBlock(this.entry, this.exit, this.tolerance,
      {this.startsNextDay = false, this.endsNextDay = false});

  ShiftBlock.fromJson(Map<String, dynamic> json)
      : this(json['entry_time'] as String, json['exit_time'] as String,
            json['entry_tolerance'] as int?,
            startsNextDay: json['starts_next_day'] == true,
            endsNextDay: json['ends_next_day'] == true);

  final String entry, exit;
  final int? tolerance;
  final bool startsNextDay, endsNextDay;
  String get hours =>
      '$entry${startsNextDay ? ' (+1 día)' : ''}–$exit${endsNextDay ? ' (+1 día)' : ''}';

  Map<String, Object?> toJson() => {
        'entry_time': entry,
        'exit_time': exit,
        'entry_tolerance': tolerance ?? 0,
        'starts_next_day': startsNextDay,
        'ends_next_day': endsNextDay,
      };
}

class WorkShift {
  WorkShift.fromJson(Map<String, dynamic> json)
      : id = json['id'] as String,
        name = json['name'] as String,
        description = json['description'] as String?,
        active = json['is_active'] == true,
        assignedCount = json['assigned_count'] as int? ?? 0,
        effectiveFrom =
            DateTime.parse(json['schedule_effective_from'] as String),
        blocks = (json['blocks'] as List)
            .map((item) =>
                ShiftBlock.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList(growable: false);

  final String id, name;
  final String? description;
  final bool active;
  final int assignedCount;
  final DateTime effectiveFrom;
  final List<ShiftBlock> blocks;
}

class EmployeeShiftAssignment {
  EmployeeShiftAssignment.fromJson(Map<String, dynamic> json)
      : employeeId = json['funcionario_id_external'] as String,
        shiftId = json['shift_id'] as String,
        from = DateTime.parse(json['valid_from'] as String),
        to = DateTime.tryParse(json['valid_to'] as String? ?? '');

  final String employeeId, shiftId;
  final DateTime from;
  final DateTime? to;

  bool activeOn(DateTime day) =>
      !from.isAfter(day) && (to == null || !to!.isBefore(day));
}
