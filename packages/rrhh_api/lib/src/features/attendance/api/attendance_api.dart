import '../../../core/network/api_method.dart';
import '../../../core/network/endpoints.dart';

/// Shared authenticated mainApi. Flutter never opens a device connection.
class AttendanceApi {
  AttendanceApi({required ApiMethod mainApi}) : _api = mainApi;
  final ApiMethod _api;
  Future<Map<String, dynamic>> parameters() => _api
      .get(Endpoints.attendanceParameters, operation: 'attendance.parameters');
  Future<Map<String, dynamic>> saveParameters(Map<String, Object?> values) =>
      _api.put(Endpoints.attendanceParameters,
          data: values, operation: 'attendance.parameters.save');
  Future<Map<String, dynamic>> contracts() => _api
      .get(Endpoints.attendanceContracts, operation: 'attendance.contracts');
  Future<Map<String, dynamic>> deviceStatus() =>
      _api.get(Endpoints.biometricStatus, operation: 'biometric.status');
  Future<Map<String, dynamic>> latestSync() => _api
      .get(Endpoints.biometricLatestSync, operation: 'biometric.sync.latest');
  Future<Map<String, dynamic>> syncStatus(String id) =>
      _api.get(Endpoints.biometricSyncStatus(id),
          operation: 'biometric.sync.status');
  Future<Map<String, dynamic>> synchronize(
          {required String start, required String end}) =>
      _api.post(Endpoints.biometricSync,
          data: {'start_date': start, 'end_date': end},
          operation: 'biometric.sync');
  Future<Map<String, dynamic>> generate(
          {required String contractId,
          required int year,
          required int month}) =>
      _api.post(Endpoints.attendanceGenerate,
          data: {'contract_type_id': contractId, 'year': year, 'month': month},
          operation: 'attendance.generate');
  Future<Map<String, dynamic>> report(
          {required String employeeId,
          required String contractId,
          required int year,
          required int month}) =>
      _api.get(Endpoints.attendanceReport(employeeId),
          queryParameters: {
            'contract_type_id': contractId,
            'year': year,
            'month': month
          },
          operation: 'attendance.report',
          receiveTimeout: const Duration(seconds: 90));

  Future<Map<String, dynamic>> reportRange({
    required String employeeId,
    required String from,
    required String to,
    Map<String, Object?> evaluation = const {},
  }) =>
      _api.requestWithoutBodyLogging(Endpoints.attendanceReport(employeeId),
          method: 'GET',
          queryParameters: {
            'date_from': from,
            'date_to': to,
            ...evaluation,
          },
          operation: 'attendance.reportRange',
          receiveTimeout: const Duration(seconds: 90));

  /// Jornada de varios días: un único bloque de trabajo por intervalo.
  Future<Map<String, dynamic>> reportInterval({
    required String employeeId,
    required String start,
    required String end,
    int startTolerance = 5,
    int endTolerance = 5,
  }) =>
      _api.requestWithoutBodyLogging(Endpoints.attendanceReport(employeeId),
          method: 'GET',
          queryParameters: {
            'interval_start': start,
            'interval_end': end,
            'morning_start_tolerance': startTolerance,
            'afternoon_end_tolerance': endTolerance,
          },
          operation: 'attendance.reportInterval',
          receiveTimeout: const Duration(seconds: 90));

  static const _shifts = '/rrhh/work-shifts';
  static const _assignments = '/rrhh/employee-shift-assignments';

  Future<List<Map<String, dynamic>>> workShifts() =>
      _api.getList(_shifts, operation: 'shifts.list');

  Future<Map<String, dynamic>> saveShift(
          String? id, Map<String, Object?> data) =>
      id == null
          ? _api.post(_shifts, data: data, operation: 'shifts.create')
          : _api.put('$_shifts/$id', data: data, operation: 'shifts.update');

  Future<Map<String, dynamic>> setShiftActive(String id, bool active) =>
      _api.post('$_shifts/$id/state',
          data: {'is_active': active}, operation: 'shifts.state');

  Future<List<Map<String, dynamic>>> shiftAssignments({
    String? employeeId,
    String? from,
    String? to,
  }) =>
      _api.getList(
          employeeId == null ? _assignments : '$_assignments/$employeeId',
          queryParameters: {
            if (from != null) 'date_from': from,
            if (to != null) 'date_to': to,
          },
          operation: 'shifts.assignments');

  Future<Map<String, dynamic>> changeShift(String employeeId, String? shiftId,
          {String? effectiveFrom, bool acknowledgeHistoricalVigence = false}) =>
      _api.requestWithoutBodyLogging('$_assignments/$employeeId',
          method: 'PUT',
          operation: 'shifts.assign',
          data: {
            'shift_id': shiftId,
            if (effectiveFrom != null) 'effective_from': effectiveFrom,
            if (acknowledgeHistoricalVigence)
              'acknowledge_historical_vigence': true,
          });

  Future<Map<String, dynamic>> employeesDirectory({
    int page = 1,
    int pageSize = 50,
    String? search,
    bool? isActive,
    String? unitId,
    String? contractType,
    bool contractTypeUnspecified = false,
    String? shiftId,
  }) =>
      _api.get('/rrhh/employees-directory',
          queryParameters: {
            'page': page,
            'page_size': pageSize,
            if (search != null && search.isNotEmpty) 'search': search,
            if (isActive != null) 'is_active': isActive,
            if (isActive == null) 'include_deleted': true,
            if (unitId != null) 'unit_id': unitId,
            if (contractType != null) 'contract_type': contractType,
            if (contractTypeUnspecified) 'contract_type_unspecified': true,
            if (shiftId != null && shiftId.isNotEmpty) 'shift_id': shiftId,
          },
          operation: 'employees.directory');

  Future<Map<String, dynamic>> bulkChangeShift({
    required List<String> employeeIds,
    String? shiftId,
    String? effectiveFrom,
    bool acknowledgeHistoricalVigence = false,
  }) =>
      _api.post('/rrhh/employee-shift-assignments/bulk',
          data: {
            'employee_ids': employeeIds,
            'shift_id': shiftId,
            if (effectiveFrom != null) 'effective_from': effectiveFrom,
            if (acknowledgeHistoricalVigence)
              'acknowledge_historical_vigence': true,
          },
          operation: 'shifts.assign.bulk');

  // ------------------------------------------------------------------
  // Calendario institucional (jornadas especiales por fecha)
  // ------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> shiftRoles({
    String? status,
    String? dateFrom,
    String? dateTo,
    String? organizationalUnitId,
  }) =>
      _api.getList(Endpoints.shiftRoles,
          queryParameters: {
            if (status != null) 'status': status,
            if (dateFrom != null) 'date_from': dateFrom,
            if (dateTo != null) 'date_to': dateTo,
            if (organizationalUnitId != null)
              'organizational_unit_id': organizationalUnitId,
          },
          operation: 'shiftRoles.list');

  Future<Map<String, dynamic>> shiftRoleDetail(String id) =>
      _api.get(Endpoints.shiftRole(id), operation: 'shiftRoles.detail');

  Future<Map<String, dynamic>> saveShiftRole(Map<String, Object?> payload) =>
      _api.post(Endpoints.shiftRoles,
          data: payload, operation: 'shiftRoles.create');

  Future<Map<String, dynamic>> updateShiftRole(
          String id, Map<String, Object?> payload) =>
      _api.put(Endpoints.shiftRole(id),
          data: payload, operation: 'shiftRoles.update');

  Future<Map<String, dynamic>> amendShiftRole(
    String id,
    Map<String, Object?> payload,
  ) =>
      _api.post('${Endpoints.shiftRole(id)}/amend',
          data: payload, operation: 'shiftRoles.amend');

  Future<Map<String, dynamic>> publishShiftRole(String id) =>
      _api.post('${Endpoints.shiftRole(id)}/publish',
          operation: 'shiftRoles.publish');

  Future<Map<String, dynamic>> cancelShiftRole(String id) =>
      _api.post('${Endpoints.shiftRole(id)}/cancel',
          operation: 'shiftRoles.cancel');

  Future<Map<String, dynamic>> duplicateShiftRole(
    String id, {
    Map<String, Object?>? options,
  }) =>
      _api.post('${Endpoints.shiftRole(id)}/duplicate',
          data: options, operation: 'shiftRoles.duplicate');

  Future<Map<String, dynamic>> validateShiftRole(String id) =>
      _api.post('${Endpoints.shiftRole(id)}/validate',
          operation: 'shiftRoles.validate');

  Future<Map<String, dynamic>> previewShiftRole(String id) =>
      _api.get('${Endpoints.shiftRole(id)}/preview',
          operation: 'shiftRoles.preview');

  Future<List<Map<String, dynamic>>> specialSchedules({
    String? from,
    String? to,
    bool? active,
  }) =>
      _api.getList(Endpoints.attendanceSpecialSchedules,
          queryParameters: {
            if (from != null) 'date_from': from,
            if (to != null) 'date_to': to,
            if (active != null) 'active': active,
          },
          operation: 'attendance.specialSchedules');

  Future<Map<String, dynamic>> createSpecialSchedule(
          Map<String, Object?> values) =>
      _api.post(Endpoints.attendanceSpecialSchedules,
          data: values, operation: 'attendance.specialSchedule.create');

  Future<Map<String, dynamic>> updateSpecialSchedule(
          String id, Map<String, Object?> values) =>
      _api.put(Endpoints.attendanceSpecialSchedule(id),
          data: values, operation: 'attendance.specialSchedule.update');

  Future<Map<String, dynamic>> setSpecialScheduleActive(
          String id, bool isActive) =>
      _api.post(Endpoints.attendanceSpecialScheduleState(id),
          data: {'is_active': isActive},
          operation: 'attendance.specialSchedule.state');

  Future<List<Map<String, dynamic>>> specialScheduleHistory(String id) =>
      _api.getList(Endpoints.attendanceSpecialScheduleHistory(id),
          operation: 'attendance.specialSchedule.history');

  // ------------------------------------------------------------------
  // Activacion y desactivacion de marcaciones individuales
  // ------------------------------------------------------------------

  Future<Map<String, dynamic>> reviewMarks(String employeeId, String shiftId,
          String day, Map<String, String> decisions, String reason) =>
      _api.requestWithoutBodyLogging(
        '/rrhh/attendance/employees/$employeeId/shifts/$shiftId/days/$day/review',
        method: 'PUT',
        data: {'decisions': decisions, 'reason': reason},
        operation: 'attendance.reviewMarks',
      );

  Future<void> setWorkdayMarksActive(
      String employeeId, String day, bool active, String? reason) async {
    await _api.requestWithoutBodyLogging(
      '/rrhh/attendance/employees/$employeeId/days/$day/activation',
      method: 'PUT',
      data: {'is_active': active, 'reason': reason},
      operation: 'attendance.workdayActivation',
    );
  }

  Future<List<Map<String, dynamic>>> listExitAuthorizations(
    String employeeId, {
    String? from,
    String? to,
    bool includeVoided = false,
  }) =>
      _api.getList(
        '/rrhh/attendance/employees/$employeeId/exit-authorizations',
        queryParameters: {
          if (from != null) 'date_from': from,
          if (to != null) 'date_to': to,
          'include_voided': includeVoided,
        },
        operation: 'attendance.exitAuthorization.list',
      );

  Future<Map<String, dynamic>> saveExitSlip(
    String employeeId, {
    required String authorizedFrom,
    required String authorizedTo,
    required String reasonCode,
    required String modality,
    String? sheetNumber,
    String? detail,
    String? authorizationId,
  }) =>
      _api.put(
        '/rrhh/attendance/employees/$employeeId/exit-authorizations',
        data: {
          if (authorizationId != null) 'id': authorizationId,
          'authorized_from': authorizedFrom,
          'authorized_to': authorizedTo,
          'reason_code': reasonCode,
          'modality': modality,
          if (sheetNumber != null && sheetNumber.trim().isNotEmpty)
            'sheet_number': sheetNumber.trim(),
          if (detail != null && detail.trim().isNotEmpty)
            'detail': detail.trim(),
        },
        operation: 'attendance.exitAuthorization.save',
      );

  Future<void> voidExitAuthorization(String employeeId, String day) =>
      _api.delete(
        '/rrhh/attendance/employees/$employeeId/days/$day/exit-authorization',
        operation: 'attendance.exitAuthorization.void',
      );

  Future<void> voidExitAuthorizationById(
          String employeeId, String authorizationId) =>
      _api.delete(
        '/rrhh/attendance/employees/$employeeId/exit-authorization/$authorizationId',
        operation: 'attendance.exitAuthorization.voidOne',
      );

  // ------------------------------------------------------------------
  // Papeletas de salida (administración global)
  // ------------------------------------------------------------------

  static const _adminExitAuthorizations =
      '/rrhh/attendance/exit-authorizations';

  Future<Map<String, dynamic>> listAdminExitAuthorizations({
    int page = 1,
    int pageSize = 50,
    String? search,
    String? dateFrom,
    String? dateTo,
    String? reasonCode,
    String? contractType,
    bool? isActive,
    bool includeVoided = false,
  }) =>
      _api.get(
        _adminExitAuthorizations,
        queryParameters: {
          'page': page,
          'page_size': pageSize,
          if (search != null && search.isNotEmpty) 'search': search,
          if (dateFrom != null) 'date_from': dateFrom,
          if (dateTo != null) 'date_to': dateTo,
          if (reasonCode != null) 'reason_code': reasonCode,
          if (contractType != null) 'contract_type': contractType,
          if (isActive != null) 'is_active': isActive,
          'include_voided': includeVoided,
        },
        operation: 'attendance.exitAuthorization.admin.list',
      );

  Future<Map<String, dynamic>> saveAdminExitAuthorization(
          Map<String, Object?> values) =>
      _api.put(_adminExitAuthorizations,
          data: values, operation: 'attendance.exitAuthorization.admin.save');

  Future<void> voidAdminExitAuthorization(String authorizationId) =>
      _api.delete(
        '$_adminExitAuthorizations/${Uri.encodeComponent(authorizationId)}',
        operation: 'attendance.exitAuthorization.admin.void',
      );

  // ------------------------------------------------------------------
  // Justificativos de marcación
  // ------------------------------------------------------------------

  static const _markJustifications = '/rrhh/attendance/mark-justifications';

  Future<List<Map<String, dynamic>>> listMarkJustifications({
    String? dateFrom,
    String? dateTo,
    bool? active,
    int page = 1,
    int pageSize = 50,
  }) =>
      _api.getList(
        _markJustifications,
        queryParameters: {
          if (dateFrom != null) 'date_from': dateFrom,
          if (dateTo != null) 'date_to': dateTo,
          if (active != null) 'active': active,
          'page': page,
          'page_size': pageSize,
        },
        operation: 'attendance.markJustifications.list',
      );

  Future<Map<String, dynamic>> getMarkJustification(String id) => _api.get(
        '$_markJustifications/${Uri.encodeComponent(id)}',
        operation: 'attendance.markJustifications.get',
      );

  Future<Map<String, dynamic>> createMarkJustification(
          Map<String, Object?> values) =>
      _api.post(_markJustifications,
          data: values, operation: 'attendance.markJustifications.create');

  Future<Map<String, dynamic>> updateMarkJustification(
          String id, Map<String, Object?> values) =>
      _api.put('$_markJustifications/${Uri.encodeComponent(id)}',
          data: values, operation: 'attendance.markJustifications.update');

  Future<Map<String, dynamic>> voidMarkJustification(String id) => _api.delete(
        '$_markJustifications/${Uri.encodeComponent(id)}',
        operation: 'attendance.markJustifications.void',
      );

  Future<List<Map<String, dynamic>>> markJustificationHistory(String id) =>
      _api.getList(
        '$_markJustifications/${Uri.encodeComponent(id)}/history',
        operation: 'attendance.markJustifications.history',
      );

  // ------------------------------------------------------------------
  // Exportación masiva de informes
  // ------------------------------------------------------------------

  static const _exports = '/rrhh/attendance/exports';

  Future<Map<String, dynamic>> previewBulkExport(Map<String, Object?> values) =>
      _api.post('$_exports/preview',
          data: values, operation: 'attendance.exports.preview');

  Future<Map<String, dynamic>> enqueueBulkExport(Map<String, Object?> values) =>
      _api.post(_exports,
          data: values, operation: 'attendance.exports.enqueue');

  Future<Map<String, dynamic>> bulkExportHistory(
          {required int offset, required int limit}) =>
      _api.get(_exports,
          queryParameters: {'offset': offset, 'limit': limit},
          operation: 'attendance.exports.history');

  Future<Map<String, dynamic>> bulkExportStatus(String jobId) => _api.get(
        '$_exports/${Uri.encodeComponent(jobId)}',
        operation: 'attendance.exports.status',
      );

  Future<List<int>> downloadBulkExport(String jobId) => _api.downloadBytes(
        path: '$_exports/${Uri.encodeComponent(jobId)}/download',
        operation: 'attendance.exports.download',
      );

  Future<Map<String, dynamic>> setRecordActivation(
          String recordId, bool isActive,
          {String? reason}) =>
      _api.put(Endpoints.attendanceRecordActivation(recordId),
          data: {
            'is_active': isActive,
            if (reason != null && reason.trim().isNotEmpty)
              'reason': reason.trim(),
          },
          operation: 'attendance.recordActivation');

  Future<Map<String, dynamic>> dashboardOverview({
    required String dateFrom,
    required String dateTo,
  }) =>
      _api.get(
        '/rrhh/dashboard/overview',
        queryParameters: {'date_from': dateFrom, 'date_to': dateTo},
        operation: 'dashboard.overview',
      );
}
