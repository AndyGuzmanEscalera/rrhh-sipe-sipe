import 'biometric_rejected_row.dart';

/// Resultado de un lote de importación (puede agregarse varios chunks).
///
/// Todos los duplicados no es un error: el módulo omite duplicados técnicos
/// exactos y contabiliza el resto.
class BiometricImportResult {
  BiometricImportResult.fromJson(Map<String, dynamic> json)
      : batchId = json['batch_id'] as String? ?? '',
        deviceId = json['device_id'] as String? ?? '',
        origin = json['origin'] as String? ?? 'SOURCE_FILE',
        sourceFileName = json['source_file_name'] as String?,
        status = json['status'] as String? ?? '',
        errorMessage = json['error_message'] as String?,
        receivedRecords = (json['received_records'] as num?)?.toInt() ?? 0,
        newRecords = (json['new_records'] as num?)?.toInt() ?? 0,
        duplicateRecords = (json['duplicate_records'] as num?)?.toInt() ?? 0,
        errorRecords = (json['error_records'] as num?)?.toInt() ?? 0,
        rejectedRows = (json['rejected_rows'] as List? ?? const [])
            .whereType<Map>()
            .map((row) => BiometricRejectedRow.fromJson(
                Map<String, dynamic>.from(row)))
            .toList(growable: false),
        batchCount = 1;

  BiometricImportResult.aggregate({
    required this.batchId,
    required this.deviceId,
    required this.origin,
    this.sourceFileName,
    required this.status,
    this.errorMessage,
    required this.receivedRecords,
    required this.newRecords,
    required this.duplicateRecords,
    required this.errorRecords,
    required this.rejectedRows,
    required this.batchCount,
  });

  final String batchId;
  final String deviceId;
  final String origin;
  final String? sourceFileName;
  final String status;
  final String? errorMessage;
  final int receivedRecords;
  final int newRecords;
  final int duplicateRecords;
  final int errorRecords;
  final List<BiometricRejectedRow> rejectedRows;
  final int batchCount;

  bool get onlyDuplicates =>
      errorRecords == 0 && newRecords == 0 && duplicateRecords > 0;
}