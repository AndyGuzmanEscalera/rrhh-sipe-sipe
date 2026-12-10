String bulkExportStatusLabel(String status) {
  return switch (status.toLowerCase()) {
    'pending' => 'Pendiente',
    'processing' => 'Procesando',
    'completed' => 'Completado',
    'failed' => 'Fallido',
    'expired' => 'Expirado',
    _ => status,
  };
}