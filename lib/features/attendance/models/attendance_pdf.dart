import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:rrhh_repository/rrhh_repository.dart';

import '../../../core/app/app_identity.dart';
import '../../../core/platform/file_download_service.dart';
import 'attendance_presentation.dart';
import 'institutional_period.dart';

const _ink = PdfColor.fromInt(0xFF172B3B);
const _accent = PdfColor.fromInt(0xFF17635C);
const _muted = PdfColor.fromInt(0xFF4C6270);
const _line = PdfColor.fromInt(0xFFD8E2E6);
const _paper = PdfColor.fromInt(0xFFF3F7F8);

String attendancePdfFilename(AttendanceReport report) {
  final name = report.employee.name
      .trim()
      .toUpperCase()
      .replaceAll(RegExp(r'\s+'), '_')
      .replaceAll(RegExp(r'[^A-Z0-9_\-]'), '');
  final period = report.period;
  if (period == null) return 'ASISTENCIA_$name.pdf';
  final end = period.endExclusive.subtract(const Duration(days: 1));
  final fmt = DateFormat('dd-MM-yyyy');
  return 'ASISTENCIA_${name}_${fmt.format(period.start)}_AL_${fmt.format(end)}.pdf';
}

Future<void> downloadAttendancePdf(
  AttendanceReport report,
  WorkShift shift, {
  List<SpecialSchedule> institutionalSchedules = const [],
}) async {
  final bytes = await buildAttendancePdf(report, shift,
      institutionalSchedules: institutionalSchedules);
  await const PlatformFileDownloadService().downloadBytes(
    filename: attendancePdfFilename(report),
    bytes: bytes,
    mimeType: 'application/pdf',
  );
}

Future<List<int>> buildAttendancePdf(
  AttendanceReport report,
  WorkShift shift, {
  List<SpecialSchedule> institutionalSchedules = const [],
}) async {
  final employee = report.employee;
  final asset = await rootBundle.load('assets/branding/sipe_sipe_crest.png');
  final crest = pw.MemoryImage(
      asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes));
  final days = report.days.where((day) {
    final excluded = day.excludedRecordIds.toSet();
    final hasActiveMarks =
        day.records.any((mark) => !excluded.contains(mark.recordId));
    final hasExitAuthorization =
        day.exitAuthorizations.any((auth) => auth.isActive) ||
        (day.justificationObservation?.trim().isNotEmpty ?? false);
    return hasActiveMarks || hasExitAuthorization;
  }).toList()
    ..sort((a, b) => a.date.compareTo(b.date));
  final split = shift.blocks.length == 2 ||
      days.any((day) => day.expectedTimes.length > 2);
  final institutionalRows = institutionalPeriodRows(
      schedules: institutionalSchedules, days: report.days);
  final document = pw.Document(title: 'Informe individual de asistencia');

  document.addPage(pw.MultiPage(
    maxPages: 400,
    pageFormat: PdfPageFormat.letter.landscape,
    margin: const pw.EdgeInsets.symmetric(horizontal: 32, vertical: 22),
    theme: pw.ThemeData(
        defaultTextStyle: const pw.TextStyle(color: _ink, fontSize: 8)),
    header: (context) => pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 10),
      padding: const pw.EdgeInsets.only(bottom: 8),
      decoration: const pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: _accent, width: 2))),
      child: pw.Row(children: [
        pw.Image(crest, width: 40, height: 35, fit: pw.BoxFit.contain),
        pw.SizedBox(width: 10),
        pw.Expanded(
            child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(AppIdentity.institution.toUpperCase(),
                style: pw.TextStyle(
                    color: _accent,
                    fontSize: 13,
                    letterSpacing: .6,
                    fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 3),
            pw.Text('Informe individual de asistencia',
                style:
                    pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          ],
        )),
      ]),
    ),
    footer: (context) => pw.Container(
      margin: const pw.EdgeInsets.only(top: 6),
      padding: const pw.EdgeInsets.only(top: 4),
      decoration: const pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(color: _line))),
      alignment: pw.Alignment.centerRight,
      child: pw.Text('Pagina ${context.pageNumber} de ${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 8, color: _muted)),
    ),
    build: (context) => [
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: const pw.BoxDecoration(
            color: _paper,
            border: pw.Border.fromBorderSide(pw.BorderSide(color: _line))),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Expanded(flex: 3, child: _field('Funcionario', employee.name)),
              pw.Expanded(child: _field('CI', employee.document ?? '-')),
              pw.Expanded(
                  flex: 2,
                  child: _field('Periodo',
                      attendancePeriod(report.period, report.periodConfirmed))),
            ]),
            pw.SizedBox(height: 6),
            pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Expanded(
                  flex: 2, child: _field('Cargo', employee.position ?? '-')),
              pw.Expanded(
                  flex: 2, child: _field('Unidad', employee.unit ?? '-')),
              pw.Expanded(
                  flex: 3,
                  child: _field(
                      'Turno seleccionado',
                      [
                        shift.name,
                        ...shift.blocks.map((block) => _printable(block.hours))
                      ].join('  |  '))),
            ]),
          ],
        ),
      ),
      if (institutionalRows.isNotEmpty) ...[
        pw.SizedBox(height: 9),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: const pw.BoxDecoration(
              color: _paper,
              border: pw.Border.fromBorderSide(pw.BorderSide(color: _line))),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('Calendario institucional del periodo',
                  style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold, fontSize: 9)),
              pw.SizedBox(height: 5),
              for (final row in institutionalRows)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 2),
                  child: pw.Text(
                    '${attendanceDate(row.date)}  ${_printable(row.kind)}: ${_printable(row.detail)}',
                    style: const pw.TextStyle(fontSize: 7.8),
                  ),
                ),
            ],
          ),
        ),
      ],
      pw.SizedBox(height: 9),
      pw.TableHelper.fromTextArray(
        headers: [
          'Fecha',
          'Entrada 1',
          'Salida 1',
          if (split) ...['Entrada 2', 'Salida 2'],
          'Horas extra (min)',
          'Atraso (min)',
          'Estado',
          'Observacion',
        ],
        data: days.map((day) => _attendanceRow(day, split)).toList(),
        border: const pw.TableBorder(
          left: pw.BorderSide(color: _line),
          right: pw.BorderSide(color: _line),
          bottom: pw.BorderSide(color: _line),
          horizontalInside: pw.BorderSide(color: _line),
        ),
        headerDecoration: const pw.BoxDecoration(color: _ink),
        headerStyle: pw.TextStyle(
            color: PdfColors.white,
            fontWeight: pw.FontWeight.bold,
            fontSize: 8.5),
        cellStyle: const pw.TextStyle(fontSize: 8),
        cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        cellAlignment: pw.Alignment.center,
        oddRowDecoration: const pw.BoxDecoration(color: _paper),
        columnWidths: {
          0: const pw.FlexColumnWidth(1.1),
          for (var i = 1; i <= (split ? 4 : 2); i++)
            i: const pw.FlexColumnWidth(1),
          (split ? 5 : 3): const pw.FlexColumnWidth(1.35),
          (split ? 6 : 4): const pw.FlexColumnWidth(1.15),
          (split ? 7 : 5): const pw.FlexColumnWidth(1.0),
          (split ? 8 : 6): const pw.FlexColumnWidth(2.2),
        },
      ),
      if (days.isEmpty)
        pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 8),
            child: pw.Text(
                'No hay fechas con marcaciones activas en el periodo.',
                style: const pw.TextStyle(color: _muted))),
      pw.SizedBox(height: 9),
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: const pw.BoxDecoration(
            color: _paper,
            border: pw.Border(left: pw.BorderSide(color: _accent, width: 3))),
        child: pw.Row(children: [
          pw.Expanded(
              child: pw.Text('Totales del periodo',
                  style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold, fontSize: 10))),
          pw.Expanded(
              child: _field('Horas extra (min)',
                  _pdfMinutes(report.summary?.overtimeMinutes))),
          pw.Expanded(
              child: _field(
                  'Atraso (min)', _pdfMinutes(report.summary?.lateMinutes))),
        ]),
      ),
      pw.Container(
        padding: const pw.EdgeInsets.only(top: 40),
        alignment: pw.Alignment.center,
        child: pw.Column(children: [
          pw.Container(width: 230, height: .75, color: _ink),
          pw.SizedBox(height: 6),
          pw.Text('Firma y sello', style: const pw.TextStyle(color: _muted)),
        ]),
      ),
    ],
  ));
  return document.save();
}

pw.Widget _field(String label, String value) => pw.Padding(
      padding: const pw.EdgeInsets.only(right: 8),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(label.toUpperCase(),
              style: pw.TextStyle(
                  fontSize: 7.5,
                  color: _muted,
                  letterSpacing: .45,
                  fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 2),
          pw.Text(_printable(value),
              style:
                  pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9)),
        ],
      ),
    );

List<String> _attendanceRow(ServerAttendanceDay day, bool split) {
  final twoBlocks = day.expectedTimes.length > 2;
  return [
    attendanceDate(day.date),
    _markTime(
        day.morningEntry ?? (twoBlocks ? null : day.afternoonEntry), day.date),
    _markTime(twoBlocks ? day.morningExit : day.finalExit ?? day.morningExit,
        day.date),
    if (split) ...[
      _markTime(twoBlocks ? day.afternoonEntry : null, day.date),
      _markTime(twoBlocks ? day.finalExit : null, day.date),
    ],
    _pdfMinutes(day.overtimeMinutes),
    _pdfMinutes(day.lateMinutes),
    attendanceStatusLabel(day.status),
    _asciiObservation(attendancePdfObservations(day)),
  ];
}

String _markTime(DateTime? stamp, DateTime day) {
  if (stamp == null) return '-';
  final sameDay = stamp.year == day.year &&
      stamp.month == day.month &&
      stamp.day == day.day;
  return DateFormat(sameDay ? 'HH:mm:ss' : 'dd/MM HH:mm:ss').format(stamp);
}

String _pdfMinutes(double? value) => _printable(attendanceMinutes(value));

String _printable(String value) =>
    value.replaceAll('\u2014', '-').replaceAll('\u2013', '-');

String _asciiObservation(String value) => _printable(value)
    .replaceAll('\u00B7', '-')
    .replaceAll('\u2014', '-')
  // En dash / em dash del texto de papeleta (informe).
    .replaceAll('\u2013', '-');