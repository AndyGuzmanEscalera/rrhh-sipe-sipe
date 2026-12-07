class ExitSlipReason {
  const ExitSlipReason(this.code, this.label, {this.detailRequired = false});
  final String code, label;
  final bool detailRequired;
}

const exitSlipReasons = [
  ExitSlipReason('medical_leave', 'Baja médica'),
  ExitSlipReason('medical_care', 'Atención médica'),
  ExitSlipReason('work_commission', 'Comisión de trabajo', detailRequired: true),
  ExitSlipReason('personal_unpaid', 'Asunto particular (sin goce de haberes)'),
  ExitSlipReason('studies', 'Docencia, estudios universitarios y/o postgrado'),
  ExitSlipReason('marriage', 'Matrimonio'),
  ExitSlipReason('child_birth', 'Nacimiento de hijo(a)'),
  ExitSlipReason('birthday', 'Onomástico/cumpleaños'),
  ExitSlipReason('bereavement', 'Fallecimiento de padres, cónyuge, hermanos o hijos'),
  ExitSlipReason('missed_punch', 'Omisión de marcado de entrada/salida'),
  ExitSlipReason('hour_compensation', 'Compensación de horas trabajadas',
      detailRequired: true),
  ExitSlipReason('other', 'Otros', detailRequired: true),
];

ExitSlipReason? exitSlipReasonByCode(String? code) {
  for (final reason in exitSlipReasons) {
    if (reason.code == code) return reason;
  }
  return null;
}

String formatExitSlipDuration(DateTime from, DateTime to) {
  final minutes = to.difference(from).inMinutes;
  if (minutes < 60) return '$minutes min';
  final hours = minutes ~/ 60;
  final mins = minutes % 60;
  if (mins == 0) return '$hours h';
  return '$hours h ${mins.toString().padLeft(2, '0')} min';
}