import 'dart:convert';
import 'biometric_timestamp.dart';
import '../entities/biometric_record.dart';
import '../entities/biometric_parse_result.dart';

class BiometricParser {
  const BiometricParser();

  /// Se cede el control cada 500 líneas, también en Flutter Web.
  Future<BiometricParseResult> parse(String text) async {
    if (text.startsWith('\uFEFF')) text = text.substring(1);
    final records = <BiometricRecord>[];
    final errors = <BiometricLineError>[];
    final identifiers = <String>{};
    var total = 0;
    var ignored = 0;
    DateTime? min;
    DateTime? max;
    for (final line in const LineSplitter().convert(text)) {
      total++;
      if (total % 500 == 0) await Future<void>.delayed(Duration.zero);
      if (line.trim().isEmpty) {
        ignored++;
        continue;
      }
      final fields = line.split('\t');
      String? reason;
      DateTime? timestamp;
      if (fields.length != 6) {
        reason =
            'Se esperaban 6 campos separados por tabulaciones; se encontraron ${fields.length}.';
      } else if (fields[0].trim().isEmpty) {
        reason = 'Identificador vacío.';
      } else {
        timestamp = BiometricTimestamp.parse(fields[1]);
        if (timestamp == null) {
          reason =
              'Fecha inválida. Use yyyy-MM-dd HH:mm:ss, yyyy-MM-dd HH:mm, '
              'yyyy-MM-ddTHH:mm:ss o yyyy/MM/dd HH:mm:ss.';
        }
      }
      if (reason != null) {
        errors.add(BiometricLineError(
            lineNumber: total, rawLine: line, reason: reason));
        continue;
      }
      final value = timestamp!;
      records.add(BiometricRecord(
          employeeIdentifier: fields[0],
          timestamp: value,
          field3: fields[2],
          field4: fields[3],
          field5: fields[4],
          field6: fields[5],
          rawLine: line,
          lineNumber: total));
      identifiers.add(fields[0].trim());
      if (min == null || value.isBefore(min)) min = value;
      if (max == null || value.isAfter(max)) max = value;
    }
    return BiometricParseResult(
        totalLines: total,
        ignoredLines: ignored,
        records: records,
        errors: errors,
        uniqueIdentifiers: identifiers.length,
        minTimestamp: min,
        maxTimestamp: max);
  }
}