import 'package:failures/failures.dart';
import 'package:rrhh_api/rrhh_api.dart';
import '../../organization/entities/employee_admin.dart';
import '../../organization/mappers/organization_admin_mapper.dart';
import '../../../core/entities/admin_page.dart';
import '../entities/attendance_models.dart';
import '../entities/work_shift.dart';
import '../../dashboard/dashboard_overview.dart';

class AttendanceRepository {
  AttendanceRepository({required AttendanceApi api}) : _api = api;
  final AttendanceApi _api;
  Future<Result<T, Failure>> _read<T>(
          String operation, Future<T> Function() action) =>
      handleExceptions(action, feature: 'attendance', operation: operation);
  Future<Result<AttendanceParameters, Failure>> parameters() => _read(
      'parameters',
      () async => AttendanceParameters.fromJson(await _api.parameters()));
  Future<Result<AttendanceParameters, Failure>> saveParameters(
          Map<String, Object?> seconds) =>
      _read(
          'saveParameters',
          () async => AttendanceParameters.fromJson(
              await _api.saveParameters(seconds)));
  Future<Result<AttendanceContracts, Failure>> contracts() => _read('contracts',
      () async => AttendanceContracts.fromJson(await _api.contracts()));
  Future<Result<BiometricDeviceStatus, Failure>> deviceStatus() => _read(
      'deviceStatus',
      () async => BiometricDeviceStatus.fromJson(await _api.deviceStatus()));
  Future<Result<BiometricSync?, Failure>> latestSync() =>
      _read('latestSync', () async {
        final json = await _api.latestSync();
        return json['sync'] == null
            ? null
            : BiometricSync.fromJson(
                Map<String, dynamic>.from(json['sync'] as Map));
      });
  Future<Result<BiometricSync, Failure>> syncStatus(String id) => _read(
      'syncStatus',
      () async => BiometricSync.fromJson(await _api.syncStatus(id)));
  Future<Result<BiometricSync, Failure>> synchronize(
          {required String start, required String end}) =>
      _read(
          'synchronize',
          () async => BiometricSync.fromJson(
              await _api.synchronize(start: start, end: end)));
  Future<Result<AttendanceGeneration, Failure>> generate(
          AttendanceFilter filter) =>
      _read(
          'generate',
          () async => AttendanceGeneration.fromJson(await _api.generate(
              contractId: filter.contractId,
              year: filter.year,
              month: filter.month)));
  Future<Result<AttendanceReport, Failure>> report(
          String id, AttendanceFilter filter) =>
      _read(
          'report',
          () async => AttendanceReport.fromJson(await _api.report(
              employeeId: id,
              contractId: filter.contractId,
              year: filter.year,
              month: filter.month)));

  Future<Result<AttendanceReport, Failure>> reportRange(
          String id, String from, String to,
          {Map<String, Object?> evaluation = const {}}) =>
      _read(
          'reportRange',
          () async => AttendanceReport.fromJson(await _api.reportRange(
              employeeId: id, from: from, to: to, evaluation: evaluation)));

  Future<Result<List<WorkShift>, Failure>> workShifts() => _read('workShifts',
      () async => (await _api.workShifts()).map(WorkShift.fromJson).toList());

  Future<Result<WorkShift, Failure>> saveShift(
          String? id, Map<String, Object?> values) =>
      _read('saveShift',
          () async => WorkShift.fromJson(await _api.saveShift(id, values)));

  Future<Result<WorkShift, Failure>> setShiftActive(String id, bool active) =>
      _read(
          'setShiftActive',
          () async =>
              WorkShift.fromJson(await _api.setShiftActive(id, active)));

  Future<Result<List<EmployeeShiftAssignment>, Failure>> shiftAssignments({
    String? employeeId,
    String? from,
    String? to,
  }) =>
      _read(
          'shiftAssignments',
          () async => (await _api.shiftAssignments(
                  employeeId: employeeId, from: from, to: to))
              .map(EmployeeShiftAssignment.fromJson)
              .toList());

  Future<Result<EmployeeShiftSnapshot?, Failure>> changeShift(
          String employeeId, String? shiftId,
          {String? effectiveFrom, bool acknowledgeHistoricalVigence = false}) =>
      _read('changeShift', () async {
        final body = await _api.changeShift(employeeId, shiftId,
            effectiveFrom: effectiveFrom,
            acknowledgeHistoricalVigence: acknowledgeHistoricalVigence);
        final assignment = body['assignment'];
        if (assignment == null) return null;
        return EmployeeShiftSnapshot.fromJson(
            Map<String, dynamic>.from(assignment as Map));
      });

  Future<Result<AdminPage<EmployeeAdmin>, Failure>> employeesDirectory({
    int page = 1,
    int pageSize = 50,
    String? search,
    bool? isActive,
    String? unitId,
    String? contractType,
    bool contractTypeUnspecified = false,
    String? shiftId,
  }) =>
      _read('employeesDirectory', () async {
        final json = await _api.employeesDirectory(
          page: page,
          pageSize: pageSize,
          search: search,
          isActive: isActive,
          unitId: unitId,
          contractType: contractType,
          contractTypeUnspecified: contractTypeUnspecified,
          shiftId: shiftId,
        );
        final items = (json['items'] as List? ?? const [])
            .map((row) => EmployeeAdminResponse.fromJson(
                    Map<String, dynamic>.from(row as Map))
                .toEntity())
            .toList();
        return AdminPage(
          items: items,
          page: json['page'] as int? ?? page,
          pageSize: json['page_size'] as int? ?? pageSize,
          total: json['total'] as int? ?? items.length,
          totalPages: json['total_pages'] as int? ?? 1,
        );
      });

  Future<Result<BulkShiftAssignmentResult, Failure>> bulkChangeShift({
    required List<String> employeeIds,
    String? shiftId,
    String? effectiveFrom,
    bool acknowledgeHistoricalVigence = false,
  }) =>
      _read('bulkChangeShift', () async {
        final json = await _api.bulkChangeShift(
          employeeIds: employeeIds,
          shiftId: shiftId,
          effectiveFrom: effectiveFrom,
          acknowledgeHistoricalVigence: acknowledgeHistoricalVigence,
        );
        return BulkShiftAssignmentResult.fromJson(json);
      });

  // ------------------------------------------------------------------
  // Roles de turno temporales
  // ------------------------------------------------------------------

  Future<Result<List<Map<String, dynamic>>, Failure>> shiftRoles({
    String? status,
    String? dateFrom,
    String? dateTo,
  }) =>
      _read('shiftRoles', () async => List.unmodifiable(
          await _api.shiftRoles(status: status, dateFrom: dateFrom, dateTo: dateTo)));

  Future<Result<Map<String, dynamic>, Failure>> shiftRoleDetail(String id) =>
      _read('shiftRoleDetail', () async => await _api.shiftRoleDetail(id));

  Future<Result<Map<String, dynamic>, Failure>> saveShiftRole(
          Map<String, Object?> payload) =>
      _read('saveShiftRole', () async => await _api.saveShiftRole(payload));

  Future<Result<Map<String, dynamic>, Failure>> publishShiftRole(String id) =>
      _read('publishShiftRole', () async => await _api.publishShiftRole(id));

  Future<Result<Map<String, dynamic>, Failure>> cancelShiftRole(String id) =>
      _read('cancelShiftRole', () async => await _api.cancelShiftRole(id));

  Future<Result<Map<String, dynamic>, Failure>> duplicateShiftRole(
    String id, {
    Map<String, Object?>? options,
  }) =>
      _read('duplicateShiftRole',
          () async => await _api.duplicateShiftRole(id, options: options));

  Future<Result<Map<String, dynamic>, Failure>> validateShiftRole(String id) =>
      _read('validateShiftRole', () async => await _api.validateShiftRole(id));

  Future<Result<Map<String, dynamic>, Failure>> previewShiftRole(String id) =>
      _read('previewShiftRole', () async => await _api.previewShiftRole(id));

  Future<Result<Map<String, dynamic>, Failure>> updateShiftRole(
    String id,
    Map<String, Object?> payload,
  ) =>
      _read('updateShiftRole',
          () async => await _api.updateShiftRole(id, payload));

  Future<Result<Map<String, dynamic>, Failure>> amendShiftRole(
    String id,
    Map<String, Object?> payload,
  ) =>
      _read(
        'amendShiftRole',
        () async => await _api.amendShiftRole(id, payload),
      );

  // ------------------------------------------------------------------
  // Calendario institucional (jornadas especiales por fecha)
  // ------------------------------------------------------------------

  Future<Result<List<SpecialSchedule>, Failure>> specialSchedules({
    String? from,
    String? to,
    bool? active,
  }) =>
      _read(
          'specialSchedules',
          () async => List.unmodifiable(
              (await _api.specialSchedules(from: from, to: to, active: active))
                  .map(SpecialSchedule.fromJson)));

  Future<Result<SpecialSchedule, Failure>> createSpecialSchedule(
          Map<String, Object?> values) =>
      _read(
          'createSpecialSchedule',
          () async => SpecialSchedule.fromJson(
              await _api.createSpecialSchedule(values)));

  Future<Result<SpecialSchedule, Failure>> updateSpecialSchedule(
          String id, Map<String, Object?> values) =>
      _read(
          'updateSpecialSchedule',
          () async => SpecialSchedule.fromJson(
              await _api.updateSpecialSchedule(id, values)));

  Future<Result<SpecialSchedule, Failure>> setSpecialScheduleActive(
          String id, bool isActive) =>
      _read(
          'setSpecialScheduleActive',
          () async => SpecialSchedule.fromJson(
              await _api.setSpecialScheduleActive(id, isActive)));

  Future<Result<List<SpecialScheduleAudit>, Failure>> specialScheduleHistory(
          String id) =>
      _read(
          'specialScheduleHistory',
          () async => List.unmodifiable((await _api.specialScheduleHistory(id))
              .map(SpecialScheduleAudit.fromJson)));

  static String _moment(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}T${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';

  /// Jornada de varios días: un único bloque de trabajo evaluado por intervalo.
  Future<Result<AttendanceReport, Failure>> reportInterval(
    String id,
    DateTime start,
    DateTime end, {
    int startTolerance = 5,
    int endTolerance = 5,
  }) =>
      _read(
          'reportInterval',
          () async => AttendanceReport.fromJson(await _api.reportInterval(
              employeeId: id,
              start: _moment(start),
              end: _moment(end),
              startTolerance: startTolerance,
              endTolerance: endTolerance)));

  /// Activa o desactiva una marcacion. La marca permanece en el RAW.
  Future<Result<void, Failure>> reviewMarks(String employeeId, String shiftId,
          String day, Map<String, String> decisions, String reason) =>
      _read('reviewMarks', () async {
        await _api.reviewMarks(employeeId, shiftId, day, decisions, reason);
      });

  Future<Result<void, Failure>> setWorkdayMarksActive(
          String employeeId, DateTime day, bool active, String? reason) =>
      _read('setWorkdayMarksActive', () =>
          _api.setWorkdayMarksActive(employeeId, _dateOnly(day), active, reason));

  Future<Result<List<ServerExitAuthorization>, Failure>> listExitSlips(
    String employeeId, {
    String? from,
    String? to,
    bool includeVoided = false,
  }) =>
      _read(
          'listExitSlips',
          () async => List.unmodifiable((await _api.listExitAuthorizations(
                  employeeId,
                  from: from,
                  to: to,
                  includeVoided: includeVoided))
              .map((row) => ServerExitAuthorization.fromJson(
                  Map<String, dynamic>.from(row)))));

  Future<Result<void, Failure>> saveExitSlip(
    String employeeId, {
    required DateTime authorizedFrom,
    required DateTime authorizedTo,
    required String reasonCode,
    required String modality,
    String? sheetNumber,
    String? detail,
    String? authorizationId,
  }) =>
      _read('saveExitSlip', () async {
        await _api.saveExitSlip(
          employeeId,
          authorizedFrom: _moment(authorizedFrom),
          authorizedTo: _moment(authorizedTo),
          reasonCode: reasonCode,
          modality: modality,
          sheetNumber: sheetNumber,
          detail: detail,
          authorizationId: authorizationId,
        );
      });

  Future<Result<void, Failure>> voidExitAuthorization(
          String employeeId, String day) =>
      _read('voidExitAuthorization', () async {
        await _api.voidExitAuthorization(employeeId, day);
      });

  Future<Result<void, Failure>> voidExitAuthorizationById(
          String employeeId, String authorizationId) =>
      _read('voidExitAuthorizationById', () async {
        await _api.voidExitAuthorizationById(employeeId, authorizationId);
      });

  Future<Result<void, Failure>> setRecordActivation(
    String recordId,
    bool isActive, {
    String? reason,
  }) =>
      _read(
          'setRecordActivation',
          () async =>
              _api.setRecordActivation(recordId, isActive, reason: reason));

  Future<Result<AdminPage<AdminExitSlip>, Failure>> listAdminExitSlips({
    int page = 1,
    int pageSize = 50,
    String? search,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? reasonCode,
    String? contractType,
    bool? isActive,
    bool includeVoided = false,
  }) =>
      _read('listAdminExitSlips', () async {
        final json = await _api.listAdminExitAuthorizations(
          page: page,
          pageSize: pageSize,
          search: search,
          dateFrom: dateFrom == null ? null : _dateOnly(dateFrom),
          dateTo: dateTo == null ? null : _dateOnly(dateTo),
          reasonCode: reasonCode,
          contractType: contractType,
          isActive: isActive,
          includeVoided: includeVoided,
        );
        final items = (json['items'] as List? ?? const [])
            .map((row) =>
                AdminExitSlip.fromJson(Map<String, dynamic>.from(row as Map)))
            .toList();
        return AdminPage(
          items: items,
          page: json['page'] as int? ?? page,
          pageSize: json['page_size'] as int? ?? pageSize,
          total: json['total'] as int? ?? items.length,
          totalPages: json['total_pages'] as int? ?? 1,
        );
      });

  Future<Result<void, Failure>> saveAdminExitSlip({
    required String employeeId,
    required DateTime authorizedFrom,
    required DateTime authorizedTo,
    required String reasonCode,
    required String modality,
    String? sheetNumber,
    String? detail,
    String? authorizationId,
  }) =>
      _read('saveAdminExitSlip', () async {
        await _api.saveAdminExitAuthorization({
          if (authorizationId != null) 'id': authorizationId,
          'employee_id': employeeId,
          'authorized_from': _moment(authorizedFrom),
          'authorized_to': _moment(authorizedTo),
          'reason_code': reasonCode,
          'modality': modality,
          if (sheetNumber != null && sheetNumber.trim().isNotEmpty)
            'sheet_number': sheetNumber.trim(),
          if (detail != null && detail.trim().isNotEmpty)
            'detail': detail.trim(),
        });
      });

  Future<Result<void, Failure>> voidAdminExitSlip(String authorizationId) =>
      _read('voidAdminExitSlip', () async {
        await _api.voidAdminExitAuthorization(authorizationId);
      });

  Future<Result<List<MarkJustification>, Failure>> listMarkJustifications({
    DateTime? dateFrom,
    DateTime? dateTo,
    bool? active,
    int page = 1,
    int pageSize = 50,
  }) =>
      _read('listMarkJustifications', () async {
        final rows = await _api.listMarkJustifications(
          dateFrom: dateFrom == null ? null : _dateOnly(dateFrom),
          dateTo: dateTo == null ? null : _dateOnly(dateTo),
          active: active,
          page: page,
          pageSize: pageSize,
        );
        return List.unmodifiable(
            rows.map((row) => MarkJustification.fromJson(row)));
      });

  Future<Result<MarkJustification, Failure>> getMarkJustification(String id) =>
      _read(
          'getMarkJustification',
          () async =>
              MarkJustification.fromJson(await _api.getMarkJustification(id)));

  Future<Result<MarkJustification, Failure>> saveMarkJustification({
    String? id,
    required DateTime startsAt,
    required DateTime endsAt,
    required String reason,
    required String scopeType,
    List<String> shiftIds = const [],
    List<String> employeeIds = const [],
    bool isActive = true,
  }) =>
      _read('saveMarkJustification', () async {
        final values = <String, Object?>{
          'starts_at': _moment(startsAt),
          'ends_at': _moment(endsAt),
          'reason': reason.trim(),
          'scope_type': scopeType,
          'shift_ids': shiftIds,
          'employee_ids': employeeIds,
          'is_active': isActive,
        };
        final json = id == null
            ? await _api.createMarkJustification(values)
            : await _api.updateMarkJustification(id, values);
        return MarkJustification.fromJson(json);
      });

  Future<Result<MarkJustification, Failure>> voidMarkJustification(String id) =>
      _read(
          'voidMarkJustification',
          () async =>
              MarkJustification.fromJson(await _api.voidMarkJustification(id)));

  Future<Result<List<MarkJustificationAudit>, Failure>>
      markJustificationHistory(String id) =>
          _read('markJustificationHistory', () async {
            final rows = await _api.markJustificationHistory(id);
            return List.unmodifiable(
                rows.map((row) => MarkJustificationAudit.fromJson(row)));
          });

  Future<Result<BulkExportPreview, Failure>> previewBulkExport({
    required DateTime dateFrom,
    required DateTime dateTo,
    List<String> contractFilters = const [],
  }) =>
      _read('previewBulkExport', () async {
        return BulkExportPreview.fromJson(await _api.previewBulkExport({
          'date_from': _dateOnly(dateFrom),
          'date_to': _dateOnly(dateTo),
          'contract_filters': contractFilters,
          'employees': const <Object?>[],
        }));
      });

  Future<Result<BulkExportJob, Failure>> startBulkExport({
    required DateTime dateFrom,
    required DateTime dateTo,
    List<String> contractFilters = const [],
    String outputFormat = 'zip',
  }) =>
      _read('startBulkExport', () async {
        return BulkExportJob.fromJson(await _api.enqueueBulkExport({
          if (outputFormat != 'zip') 'output_format': outputFormat,
          'date_from': _dateOnly(dateFrom),
          'date_to': _dateOnly(dateTo),
          'contract_filters': contractFilters,
          'employees': const <Object?>[],
        }));
      });

  Future<Result<List<BulkExportJob>, Failure>> bulkExportHistory({
    required int offset,
    required int limit,
  }) =>
      _read('bulkExportHistory', () async {
        final data = await _api.bulkExportHistory(offset: offset, limit: limit);
        return (data['items'] as List)
            .cast<Map<String, dynamic>>()
            .map(BulkExportJob.fromJson)
            .toList();
      });

  Future<Result<BulkExportJob, Failure>> bulkExportStatus(String jobId) =>
      _read(
          'bulkExportStatus',
          () async =>
              BulkExportJob.fromJson(await _api.bulkExportStatus(jobId)));

  Future<Result<List<int>, Failure>> downloadBulkExport(String jobId) =>
      _read('downloadBulkExport', () async => _api.downloadBulkExport(jobId));

  Future<Result<DashboardOverview, Failure>> dashboardOverview({
    required DateTime dateFrom,
    required DateTime dateTo,
  }) =>
      _read(
          'dashboardOverview',
          () async => DashboardOverview.fromJson(await _api.dashboardOverview(
                dateFrom: _dateOnly(dateFrom),
                dateTo: _dateOnly(dateTo),
              )));

  static String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
