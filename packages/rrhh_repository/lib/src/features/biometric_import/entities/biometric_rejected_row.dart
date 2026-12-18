/// Fila rechazada por el backend durante la ingestión.
class BiometricRejectedRow {
  BiometricRejectedRow.fromJson(Map<String, dynamic> json)
      : lineNumber = (json['line_number'] as num?)?.toInt(),
        reason = json['reason'] as String? ?? 'Rechazado por el servidor.',
        rawLine = json['raw_line'] as String?,
        userId = json['user_id'] as String?;

  final int? lineNumber;
  final String reason;
  final String? rawLine;
  final String? userId;
}