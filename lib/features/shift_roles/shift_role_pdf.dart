import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:rrhh_repository/rrhh_repository.dart';

import '../../core/app/app_identity.dart';
import '../../core/platform/file_download_service.dart';
import 'shift_role_editor_state.dart';
import 'shift_role_weekdays.dart';

const _ink = PdfColor.fromInt(0xFF172B3B);
const _accent = PdfColor.fromInt(0xFF17635C);
const _line = PdfColor.fromInt(0xFFD8E2E6);

String shiftRolePdfFilename(ShiftRoleEditorDraft draft) {
  final name = draft.name
      .trim()
      .toUpperCase()
      .replaceAll(RegExp(r'\s+'), '_')
      .replaceAll(RegExp(r'[^A-Z0-9_\-]'), '');
  final fmt = DateFormat('dd-MM-yyyy');
  return 'ROL_TURNO_${name}_${fmt.format(draft.validFrom)}_${fmt.format(draft.validTo)}.pdf';
}

Future<void> downloadShiftRolePdf({
  required ShiftRoleEditorDraft draft,
  required Map<String, EmployeeAdmin> employeesById,
  required Map<String, WorkShift> shiftsById,
  String? organizationalUnitName,
}) async {
  final bytes = await buildShiftRolePdf(
    draft: draft,
    employeesById: employeesById,
    shiftsById: shiftsById,
    organizationalUnitName: organizationalUnitName,
  );
  await const PlatformFileDownloadService().downloadBytes(
    filename: shiftRolePdfFilename(draft),
    bytes: bytes,
    mimeType: 'application/pdf',
  );
}

Future<List<int>> buildShiftRolePdf({
  required ShiftRoleEditorDraft draft,
  required Map<String, EmployeeAdmin> employeesById,
  required Map<String, WorkShift> shiftsById,
  String? organizationalUnitName,
}) async {
  final asset = await rootBundle.load('assets/branding/sipe_sipe_crest.png');
  final crest = pw.MemoryImage(
      asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes));
  final generated = DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now());
  final days = <DateTime>[];
  for (var d = draft.validFrom;
      !d.isAfter(draft.validTo);
      d = d.add(const Duration(days: 1))) {
    days.add(d);
  }

  String cellLabel(ShiftRoleEditorMember member, DateTime day) {
    final kind = draft.resolveCellKind(member, day);
    if (kind == 'rest') return 'D';
    if (kind == 'unplanned') return '—';
    final slotKey = draft.resolveSlotKeyForCell(member, day);
    final slot = slotKey != null ? draft.slotByKey(slotKey) : null;
    return slot?.label ?? 'T';
  }

  final document = pw.Document(title: 'Rol de turno');
  document.addPage(
    pw.MultiPage(
      maxPages: 400,
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(24),
      theme: pw.ThemeData(defaultTextStyle: const pw.TextStyle(fontSize: 7)),
      header: (context) => pw.Row(children: [
        pw.Image(crest, width: 36, height: 32),
        pw.SizedBox(width: 8),
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(AppIdentity.institution.toUpperCase(),
                  style: pw.TextStyle(
                      color: _accent, fontWeight: pw.FontWeight.bold)),
              pw.Text('Planificación de rol de turno',
                  style: pw.TextStyle(
                      fontSize: 11, fontWeight: pw.FontWeight.bold)),
            ],
          ),
        ),
        pw.Text('Generado: $generated', style: const pw.TextStyle(fontSize: 7)),
      ]),
      build: (context) => [
        pw.Text(draft.name,
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        pw.Text(
          'Periodo: ${DateFormat('dd/MM/yyyy').format(draft.validFrom)} — '
          '${DateFormat('dd/MM/yyyy').format(draft.validTo)}'
          '${organizationalUnitName != null ? ' · $organizationalUnitName' : ''}',
        ),
        if (draft.description != null && draft.description!.trim().isNotEmpty)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 4),
            child: pw.Text('Observaciones: ${draft.description}'),
          ),
        pw.SizedBox(height: 8),
        pw.Wrap(
          spacing: 12,
          children: [
            for (final slot in draft.slots)
              pw.Text(
                '${slot.label}: ${shiftsById[slot.workShiftId]?.name ?? ''} '
                '(${shiftsById[slot.workShiftId]?.blocks.map((b) => b.hours).join(', ') ?? ''})',
                style: const pw.TextStyle(fontSize: 7),
              ),
          ],
        ),
        pw.SizedBox(height: 8),
        pw.Table(
          border: pw.TableBorder.all(color: _line, width: 0.3),
          columnWidths: {
            0: const pw.FixedColumnWidth(120),
            for (var i = 0; i < days.length; i++)
              i + 1: const pw.FixedColumnWidth(28),
          },
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFE8F0F2)),
              children: [
                pw.Padding(
                  padding: const pw.EdgeInsets.all(3),
                  child: pw.Text('Funcionario',
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                ),
                for (final day in days)
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(2),
                    child: pw.Text(
                      shiftRoleWeekdayShort[day.weekday - 1],
                      textAlign: pw.TextAlign.center,
                    ),
                  ),
              ],
            ),
            for (final member in draft.members)
              pw.TableRow(
                children: [
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(3),
                    child: pw.Text(
                      employeesById[member.employeeId]?.fullName ??
                          member.employeeId,
                      style: const pw.TextStyle(fontSize: 6),
                    ),
                  ),
                  for (final day in days)
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(2),
                      child: pw.Text(
                        cellLabel(member, day),
                        textAlign: pw.TextAlign.center,
                      ),
                    ),
                ],
              ),
          ],
        ),
        pw.SizedBox(height: 16),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
          children: [
            _signatureBlock('Elaborado por'),
            _signatureBlock('Aprobado por'),
          ],
        ),
      ],
    ),
  );
  return document.save();
}

pw.Widget _signatureBlock(String title) => pw.Column(children: [
      pw.Text(title, style: const pw.TextStyle(fontSize: 8)),
      pw.SizedBox(height: 28),
      pw.Container(
        width: 160,
        decoration: const pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: _ink))),
      ),
    ]);