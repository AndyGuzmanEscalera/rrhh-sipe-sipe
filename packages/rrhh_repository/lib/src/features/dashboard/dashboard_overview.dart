class DashboardOverview {
  DashboardOverview.fromJson(Map<String, dynamic> json)
      : generatedAt = json['generated_at'] as String?,
        dateFrom = json['period']?['date_from'] as String? ?? '',
        dateTo = json['period']?['date_to'] as String? ?? '',
        activeEmployees = (json['roster']?['active_employees'] as num?)?.toInt() ?? 0,
        withShift = (json['roster']?['with_shift'] as num?)?.toInt() ?? 0,
        withoutShift = (json['roster']?['without_shift'] as num?)?.toInt() ?? 0,
        byContract = List.unmodifiable(
            (json['roster']?['by_contract'] as List? ?? const [])
                .map((row) => DashboardCount.fromJson(
                    Map<String, dynamic>.from(row as Map)))
                .toList()),
        byShift = List.unmodifiable(
            (json['by_shift'] as List? ?? const [])
                .map((row) => DashboardShiftCount.fromJson(
                    Map<String, dynamic>.from(row as Map)))
                .toList()),
        dailyTrend = List.unmodifiable(
            (json['attendance']?['daily_trend'] as List? ?? const [])
                .map((row) => DashboardDailyTrend.fromJson(
                    Map<String, dynamic>.from(row as Map)))
                .toList()),
        incidents = List.unmodifiable(
            (json['attendance']?['incidents'] as List? ?? const [])
                .map((row) => DashboardCount.fromJson(
                    Map<String, dynamic>.from(row as Map)))
                .toList()),
        regularDays =
            (json['attendance']?['regular_employee_days'] as num?)?.toInt() ?? 0,
        incidentDays =
            (json['attendance']?['incident_employee_days'] as num?)?.toInt() ?? 0,
        absenceDays = (json['attendance']?['confirmed_absence_employee_days']
                as num?)
            ?.toInt() ??
            0,
        totals = DashboardAttendanceTotals.fromJson(
            Map<String, dynamic>.from(
                (json['attendance']?['totals'] as Map?) ?? const {})),
        exitSlipsInPeriod =
            (json['exit_slips_in_period'] as num?)?.toInt() ?? 0,
        exitSlipsByReason = List.unmodifiable(
            (json['exit_slips_by_reason'] as List? ?? const [])
                .map((row) => DashboardLabeledCount.fromJson(
                    Map<String, dynamic>.from(row as Map)))
                .toList()),
        admin = DashboardAdminStats.fromJson(
            Map<String, dynamic>.from((json['admin'] as Map?) ?? const {})),
        biometricLatest = json['biometric']?['latest'] == null
            ? null
            : Map<String, dynamic>.from(
                json['biometric']['latest'] as Map),
        attendanceEvaluated =
            (json['attendance']?['evaluated_employees'] as num?)?.toInt() ?? 0,
        attendanceSkipped =
            (json['attendance']?['skipped_employees'] as num?)?.toInt() ?? 0;

  final String? generatedAt;
  final String dateFrom;
  final String dateTo;
  final int activeEmployees;
  final int withShift;
  final int withoutShift;
  final List<DashboardCount> byContract;
  final List<DashboardShiftCount> byShift;
  final List<DashboardDailyTrend> dailyTrend;
  final List<DashboardCount> incidents;
  final int regularDays;
  final int incidentDays;
  final int absenceDays;
  final DashboardAttendanceTotals totals;
  final int exitSlipsInPeriod;
  final List<DashboardLabeledCount> exitSlipsByReason;
  final DashboardAdminStats admin;
  final Map<String, dynamic>? biometricLatest;
  final int attendanceEvaluated;
  final int attendanceSkipped;
}

class DashboardCount {
  DashboardCount.fromJson(Map<String, dynamic> json)
      : key = json['contract_type'] as String? ?? json['type'] as String? ?? '',
        count = (json['count'] as num?)?.toInt() ?? 0;
  final String key;
  final int count;
}

class DashboardLabeledCount {
  DashboardLabeledCount.fromJson(Map<String, dynamic> json)
      : label = json['reason'] as String? ?? '',
        count = (json['count'] as num?)?.toInt() ?? 0;
  final String label;
  final int count;
}

class DashboardShiftCount {
  DashboardShiftCount.fromJson(Map<String, dynamic> json)
      : shiftId = json['shift_id'] as String? ?? '',
        shiftName = json['shift_name'] as String? ?? 'Turno',
        count = (json['count'] as num?)?.toInt() ?? 0;
  final String shiftId;
  final String shiftName;
  final int count;
}

class DashboardDailyTrend {
  DashboardDailyTrend.fromJson(Map<String, dynamic> json)
      : date = json['date'] as String? ?? '',
        normal = (json['normal'] as num?)?.toInt() ?? 0,
        withIncidents = (json['with_incidents'] as num?)?.toInt() ?? 0,
        confirmedAbsence = (json['confirmed_absence'] as num?)?.toInt() ?? 0;
  final String date;
  final int normal;
  final int withIncidents;
  final int confirmedAbsence;
}

class DashboardAttendanceTotals {
  DashboardAttendanceTotals.fromJson(Map<String, dynamic> json)
      : lateSeconds = (json['late_seconds'] as num?)?.toInt() ?? 0,
        earlySeconds = (json['early_exit_seconds'] as num?)?.toInt() ?? 0,
        overtimeSeconds = (json['overtime_seconds'] as num?)?.toInt() ?? 0;
  final int lateSeconds;
  final int earlySeconds;
  final int overtimeSeconds;
}

class DashboardAdminStats {
  DashboardAdminStats.fromJson(Map<String, dynamic> json)
      : activeExitSlips = (json['active_exit_slips'] as num?)?.toInt() ?? 0,
        activeJustifications =
            (json['active_justifications'] as num?)?.toInt() ?? 0,
        specialSchedulesInPeriod =
            (json['special_schedules_in_period'] as num?)?.toInt() ?? 0,
        exportsCompleted =
            (json['exports_completed_in_period'] as num?)?.toInt() ?? 0,
        exportsProcessing = (json['exports_processing'] as num?)?.toInt() ?? 0,
        justificationsInPeriod =
            (json['justifications_in_period'] as num?)?.toInt() ?? 0;
  final int activeExitSlips;
  final int activeJustifications;
  final int specialSchedulesInPeriod;
  final int exportsCompleted;
  final int exportsProcessing;
  final int justificationsInPeriod;
}