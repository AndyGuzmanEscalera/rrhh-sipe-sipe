import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:rrhh_repository/rrhh_repository.dart';

import '../../../core/app/app_identity.dart';
import '../../../core/platform/file_download_service.dart';
import 'attendance_presentation.dart';

Future<void> downloadAttendancePdf(
    AttendanceReport report, WorkShift shift) async {
  final bytes = await buildAttendancePdf(report, shift);
  await const PlatformFileDownloadService().downloadBytes(
    filename: 'informe-asistencia.pdf',
    bytes: bytes,
    mimeType: 'application/pdf',
  );
}

Future<List<int>> buildAttendancePdf(AttendanceReport report, WorkShift shift) {
  final employee = report.employee;
  final document = pw.Document(title: 'Informe individual de asistencia');
  const accent = PdfColors.blueGrey900;
  String printable(String value) =>
      value.replaceAll('—', '-').replaceAll('–', '-');
  document.addPage(pw.MultiPage(
    maxPages: 400,
    pageFormat: PdfPageFormat.letter,
    margin: const pw.EdgeInsets.all(40),
    theme: pw.ThemeData(defaultTextStyle: const pw.TextStyle(fontSize: 10)),
    header: (context) => pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 8),
      margin: const pw.EdgeInsets.only(bottom: 12),
      decoration: const pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: accent))),
      child: pw.Text(AppIdentity.institution.toUpperCase(),
          style: pw.TextStyle(color: accent, fontWeight: pw.FontWeight.bold)),
    ),
    footer: (context) => pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.Text('${context.pageNumber} / ${context.pagesCount}'),
    ),
    build: (context) => [
      pw.Text('Informe individual de asistencia',
          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 8),
      pw.Text(
          'Funcionario: ${employee.name}  |  CI: ${employee.document ?? "-"}'),
      pw.Text(
          'Cargo: ${employee.position ?? "-"}  |  Unidad: ${employee.unit ?? "-"}'),
      pw.Text(
          'Periodo: ${attendancePeriod(report.period, report.periodConfirmed)}'),
      pw.Text(
          'Turno seleccionado: ${shift.name} (${shift.blocks.map((b) => "${b.entry}-${b.exit}").join(" / ")})'),
      pw.SizedBox(height: 12),
      pw.TableHelper.fromTextArray(
        headers: const [
          'Fecha',
          'Horas extra (min)',
          'Atraso (min)',
          'Estado',
          'Motivo'
        ],
        data: [
          for (final day in report.days)
            [
              attendanceDate(day.date),
              printable(attendanceMinutes(day.overtimeMinutes)),
              printable(attendanceMinutes(day.lateMinutes)),
              attendanceStatusLabel(day.status),
              printable(attendanceObservations(day)),
            ],
        ],
        headerDecoration: const pw.BoxDecoration(color: accent),
        headerStyle: pw.TextStyle(
            color: PdfColors.white,
            fontWeight: pw.FontWeight.bold,
            fontSize: 9),
        cellStyle: const pw.TextStyle(fontSize: 9),
        cellPadding: const pw.EdgeInsets.all(5),
        oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey100),
        columnWidths: const {
          0: pw.FixedColumnWidth(66),
          1: pw.FixedColumnWidth(62),
          2: pw.FixedColumnWidth(56),
          3: pw.FixedColumnWidth(62),
          4: pw.FlexColumnWidth(),
        },
        cellAlignments: const {
          1: pw.Alignment.centerRight,
          2: pw.Alignment.centerRight
        },
      ),
      pw.SizedBox(height: 12),
      pw.Text(
          'Totales   Horas extra: ${printable(attendanceMinutes(report.summary?.overtimeMinutes))} min'
          '    |    Atraso: ${printable(attendanceMinutes(report.summary?.lateMinutes))} min',
          style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
      pw.Container(
        padding: const pw.EdgeInsets.only(top: 58),
        alignment: pw.Alignment.center,
        child: pw.Column(children: [
          pw.Container(width: 180, height: 1, color: accent),
          pw.SizedBox(height: 5),
          pw.Text('Firma y sello'),
        ]),
      ),
    ],
  ));
  return document.save();
}
