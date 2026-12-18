import 'dart:convert';
import 'package:failures/failures.dart';
import 'package:rrhh_api/rrhh_api.dart';
import '../entities/biometric_column_mapping.dart';
import '../entities/biometric_import_batch.dart';
import '../entities/biometric_import_result.dart';
import '../entities/biometric_rejected_row.dart';
import '../entities/biometric_parse_result.dart';
import '../entities/biometric_raw_record.dart';
import '../entities/biometric_record.dart';
import '../services/biometric_parser.dart';

/// Importación biométrica: archivo TXT y evidencia en bruto.
///
/// El repositorio no interpreta marcaciones. Sólo lee el archivo, envía los
/// valores observados y devuelve el resumen del lote.
class BiometricImportRepository {
  const BiometricImportRepository({
    BiometricParser parser = const BiometricParser(),
    BiometricImportApi? api,
  })  : _parser = parser,
        _api = api;
  final BiometricParser _parser;
  final BiometricImportApi? _api;

  Future<Result<BiometricParseResult, Failure>> readFile(
      List<int> bytes) async {
    try {
      return ok(await _parser.parse(utf8.decode(bytes)));
    } on FormatException {
      return err(const ValidationFailure(
          'No se pudo leer el texto. El archivo debe estar codificado en UTF-8.'));
    } catch (_) {
      return err(const UnexpectedFailure(
          'No se pudo procesar el archivo biométrico. Intente seleccionarlo nuevamente.'));
    }
  }

  /// El guardado en el servidor está disponible.
  bool get supportsImport => _api != null;

  static const importChunkSize = 10000;

  /// Envía las marcaciones del archivo en lotes (hasta 10.000 por solicitud).
  Future<Result<BiometricImportResult, Failure>> importRecords({
    required String deviceId,
    required List<BiometricRecord> records,
    required BiometricColumnMapping mapping,
    String? sourceFileName,
    int? receivedRecords,
    int errorRecords = 0,
  }) =>
      _read('importRecords', () async {
        final api = _requireApi();
        final payload = <Map<String, Object?>>[];
        var mappingInvalid = 0;
        for (final record in records) {
          final canonical = mapping.toApiRecord(record);
          if (canonical == null) {
            mappingInvalid++;
            continue;
          }
          payload.add(canonical);
        }
        if (payload.isEmpty) {
          throw const ValidationFailure(
              'No hay marcaciones válidas para enviar al servidor.');
        }
        var added = 0;
        var duplicates = 0;
        var errors = errorRecords + mappingInvalid;
        final rejected = <BiometricRejectedRow>[];
        String? lastBatchId;
        var status = 'completed';
        String? errorMessage;
        var batches = 0;
        for (var offset = 0; offset < payload.length; offset += importChunkSize) {
          final end = (offset + importChunkSize).clamp(0, payload.length);
          final chunk = payload.sublist(offset, end);
          final chunkParserErrors = offset == 0 ? errorRecords : 0;
          final chunkMappingErrors = offset == 0 ? mappingInvalid : 0;
          final chunkReceived = chunk.length + chunkParserErrors + chunkMappingErrors;
          final json = await api.importRecords(
            deviceId: deviceId,
            records: chunk,
            sourceFileName: sourceFileName,
            receivedRecords: chunkReceived,
            errorRecords: chunkParserErrors + chunkMappingErrors,
          );
          final partial = BiometricImportResult.fromJson(json);
          batches++;
          lastBatchId = partial.batchId;
          added += partial.newRecords;
          duplicates += partial.duplicateRecords;
          errors += partial.rejectedRows.length;
          rejected.addAll(partial.rejectedRows);
          if (partial.status == 'failed') {
            status = 'failed';
            errorMessage = partial.errorMessage;
          }
        }
        return BiometricImportResult.aggregate(
          batchId: lastBatchId ?? '',
          deviceId: deviceId,
          origin: 'SOURCE_FILE',
          sourceFileName: sourceFileName,
          status: status,
          errorMessage: errorMessage,
          receivedRecords:
              receivedRecords ?? (errorRecords + mappingInvalid + payload.length),
          newRecords: added,
          duplicateRecords: duplicates,
          errorRecords: errors,
          rejectedRows: rejected,
          batchCount: batches,
        );
      });

  /// Historial de lotes de importación y de sincronizaciones.
  Future<Result<BiometricBatchPage, Failure>> history({
    int page = 1,
    int pageSize = 20,
    String? origin,
  }) =>
      _read('history', () async {
        final api = _requireApi();
        final json =
            await api.history(page: page, pageSize: pageSize, origin: origin);
        final items = (json['items'] as List? ?? const [])
            .map((e) => BiometricImportBatch.fromJson(
                Map<String, dynamic>.from(e as Map)))
            .toList(growable: false);
        return (items: items, total: (json['total'] as int?) ?? items.length);
      });

  /// Marcaciones en bruto, sin evaluación de asistencia.
  Future<Result<List<BiometricRawRecord>, Failure>> rawRecords({
    String? fromDate,
    String? toDate,
    String? userId,
    String? deviceId,
    String? source,
    String? batchId,
    int limit = 50,
    int offset = 0,
  }) =>
      _read('rawRecords', () async {
        final api = _requireApi();
        final json = await api.rawRecords(
          fromDate: fromDate,
          toDate: toDate,
          userId: userId,
          deviceId: deviceId,
          source: source,
          batchId: batchId,
          limit: limit,
          offset: offset,
        );
        final items = (json['records'] as List? ?? const [])
            .map((e) => BiometricRawRecord.fromJson(
                Map<String, dynamic>.from(e as Map)))
            .toList(growable: false);
        return items;
      });

  /// Dispositivos conocidos.
  Future<Result<List<String>, Failure>> devices() => _read('devices', () async {
        final api = _requireApi();
        final json = await api.devices();
        return (json['items'] as List)
            .whereType<Map>()
            .map((e) => e['device_id'] as String? ?? '')
            .where((id) => id.isNotEmpty)
            .toList(growable: false);
      });

  /// Solicita una sincronización desde el dispositivo biométrico.
  Future<Result<BiometricImportBatch, Failure>> synchronize({
    required String start,
    required String end,
  }) =>
      _read('synchronize', () async {
        final api = _requireApi();
        return BiometricImportBatch.fromJson(
            await api.synchronize(start: start, end: end));
      });

  /// Estado de una sincronización.
  Future<Result<BiometricImportBatch, Failure>> syncStatus(String id) =>
      _read('syncStatus', () async {
        return BiometricImportBatch.fromJson(await _requireApi().batch(id));
      });

  Future<Result<BiometricImportBatch, Failure>> synchronizePhotos() =>
      _read('synchronizePhotos', () async => BiometricImportBatch.fromJson(
          await _requireApi().synchronizePhotos()));

  BiometricImportApi _requireApi() {
    final api = _api;
    if (api == null) {
      throw const GenericFailure(
          'El servicio de importación biométrica no está disponible.');
    }
    return api;
  }

  Future<Result<T, Failure>> _read<T>(
      String operation, Future<T> Function() action) async {
    return handleExceptions(action,
        feature: 'biometricImport', operation: operation);
  }
}
