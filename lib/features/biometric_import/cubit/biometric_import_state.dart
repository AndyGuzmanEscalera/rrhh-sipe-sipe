part of 'biometric_import_cubit.dart';

class BiometricImportState extends Equatable implements StatusState {
  const BiometricImportState(
      {this.generalStatus = GeneralStatus.initial,
      this.filename,
      this.size,
      this.selectedAt,
      this.result,
      this.mapping = const BiometricColumnMapping(),
      this.deviceId = '',
      this.devices = const [],
      this.importing = false,
      this.syncing = false,
      this.history = const [],
      this.historyLoading = false,
      this.lastImport,
      this.selectedBatch,
      this.batchRecords = const [],
      this.batchOffset = 0,
      this.batchHasMore = false,
      this.batchLoading = false,
      this.page = 1,
      this.message = '',
      this.pendingServerRejections = const []});
  @override
  final GeneralStatus generalStatus;
  @override
  DialogMessage get dialogMessage => DialogMessage(message: message);
  final String? filename;
  final int? size;
  final DateTime? selectedAt;
  final BiometricParseResult? result;
  final BiometricColumnMapping mapping;
  final String deviceId;
  final List<String> devices;
  final bool importing;
  final bool syncing;
  final List<BiometricImportBatch> history;
  final bool historyLoading;
  final BiometricImportBatch? lastImport;
  final BiometricImportBatch? selectedBatch;
  final List<BiometricRawRecord> batchRecords;
  final int batchOffset;
  final bool batchHasMore;
  final bool batchLoading;
  final int page;
  final String message;
  final List<BiometricRejectedRow> pendingServerRejections;
  static const pageSize = 20;
  static const rawPageSize = 50;
  int get totalPages =>
      ((result?.records.length ?? 0) / pageSize).ceil().clamp(1, 1 << 30);
  bool get readyToImport =>
      generalStatus != GeneralStatus.loading &&
      result != null &&
      result!.records.isNotEmpty &&
      deviceId.isNotEmpty &&
      !importing;
  List<BiometricRecord> get pageRecords {
    final records = result?.records ?? const <BiometricRecord>[];
    final start = (page - 1) * pageSize;
    return records.sublist(start.clamp(0, records.length),
        (start + pageSize).clamp(0, records.length));
  }

  BiometricImportState copyWith(
          {GeneralStatus? generalStatus,
          String? filename,
          int? size,
          DateTime? selectedAt,
          bool clearFile = false,
          BiometricParseResult? result,
          bool clearResult = false,
          BiometricColumnMapping? mapping,
          String? deviceId,
          List<String>? devices,
          bool? importing,
          bool? syncing,
          List<BiometricImportBatch>? history,
          bool? historyLoading,
          BiometricImportBatch? lastImport,
          bool clearLastImport = false,
          BiometricImportBatch? selectedBatch,
          bool clearBatch = false,
          List<BiometricRawRecord>? batchRecords,
          int? batchOffset,
          bool? batchHasMore,
          bool? batchLoading,
          int? page,
          String? message,
          List<BiometricRejectedRow>? pendingServerRejections,
          bool clearPendingServerRejections = false}) =>
      BiometricImportState(
          generalStatus: generalStatus ?? this.generalStatus,
          filename: clearFile ? null : (filename ?? this.filename),
          size: clearFile ? null : (size ?? this.size),
          selectedAt: clearFile ? null : (selectedAt ?? this.selectedAt),
          result: clearResult ? null : (result ?? this.result),
          mapping: mapping ?? this.mapping,
          deviceId: deviceId ?? this.deviceId,
          devices: devices ?? this.devices,
          importing: importing ?? this.importing,
          syncing: syncing ?? this.syncing,
          history: history ?? this.history,
          historyLoading: historyLoading ?? this.historyLoading,
          lastImport: clearLastImport ? null : (lastImport ?? this.lastImport),
          selectedBatch:
              clearBatch ? null : (selectedBatch ?? this.selectedBatch),
          batchRecords:
              clearBatch ? const [] : (batchRecords ?? this.batchRecords),
          batchOffset: clearBatch ? 0 : (batchOffset ?? this.batchOffset),
          batchHasMore: !clearBatch && (batchHasMore ?? this.batchHasMore),
          batchLoading: !clearBatch && (batchLoading ?? this.batchLoading),
          page: page ?? this.page,
          message: message ?? this.message,
          pendingServerRejections: clearPendingServerRejections
              ? const []
              : (pendingServerRejections ?? this.pendingServerRejections));
  @override
  List<Object?> get props => [
        generalStatus,
        filename,
        size,
        selectedAt,
        result,
        mapping,
        deviceId,
        devices,
        importing,
        syncing,
        history,
        historyLoading,
        lastImport,
        selectedBatch,
        batchRecords,
        batchOffset,
        batchHasMore,
        batchLoading,
        page,
        message,
        pendingServerRejections,
      ];
}
