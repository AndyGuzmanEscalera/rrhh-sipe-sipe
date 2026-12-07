import 'package:failures/failures.dart';
import 'package:rrhh_api/rrhh_api.dart';
import '../entities/attendance_models.dart';
import '../entities/work_shift.dart';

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

  Future<Result<void, Failure>> changeShift(String employeeId, String? shiftId,
          {String? effectiveFrom}) =>
      _read('changeShift', () async {
        await _api.changeShift(employeeId, shiftId,
            effectiveFrom: effectiveFrom);
      });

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
              .map((row) =>
                  ServerExitAuthorization.fromJson(Map<String, dynamic>.from(row)))));

  Future<Result<void, Failure>> saveExitSlip(
    String employeeId, {
    required DateTime authorizedFrom,
    required DateTime authorizedTo,
    required String reasonCode,
    required String modality,
    required String sheetNumber,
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
}
