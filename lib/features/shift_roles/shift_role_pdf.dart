import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:rrhh_repository/rrhh_repository.dart';

import '../../core/app/app_identity.dart';
import '../../core/platform/file_download_service.dart';
import 'shift_role_editor_state.dart';
import 'shift_role_pdf_codec.dart';
import 'shift_role_weekdays.dart';

const _ink = PdfColor.fromInt(0xFF172B3B);
const _accent = PdfColor.fromInt(0xFF17635C);
const _line = PdfColor.fromInt(0xFFD8E2E6);
const _headerBg = PdfColor.fromInt(0xFFE8F0F2);
const _satBg = PdfColor.fromInt(0xFFF2F6FA);
const _sunBg = PdfColor.fromInt(0xFFFAF2F2);
const _weekEndBorder = PdfColor.fromInt(0xFF9DB0B8);

Future<pw.Font> _shiftRolePdfFontRegular() async {
  final data = await rootBundle.load('assets/fonts/NotoSans-Regular.ttf');
  return pw.Font.ttf(data);
}

Future<pw.Font> _shiftRolePdfFontBold() async {
  final data = await rootBundle.load('assets/fonts/NotoSans-Bold.ttf');
  return pw.Font.ttf(data);
}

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
  final font = await _shiftRolePdfFontRegular();
  final fontBold = await _shiftRolePdfFontBold();
  final crestAsset = await rootBundle.load('assets/branding/sipe_sipe_crest.png');
  final crest = pw.MemoryImage(
    crestAsset.buffer.asUint8List(crestAsset.offsetInBytes, crestAsset.lengthInBytes),
  );

  final generated = DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now());
  final days = shiftRolePeriodDays(draft);
  final members = shiftRoleMembersSortedByName(draft, employeesById);
  final codec = ShiftRolePdfCodec.build(draft: draft, shiftsById: shiftsById);
  final specialCount = countShiftRolePdfSpecialCells(draft);

  final periodText =
      '${DateFormat('dd/MM/yyyy').format(draft.validFrom)} al ${DateFormat('dd/MM/yyyy').format(draft.validTo)}';

  final dayColWidth = days.isEmpty
      ? 20.0
      : ((PdfPageFormat.a4.landscape.width - 40 - 118) / days.length).clamp(14.0, 26.0);

  pw.Widget headerBlock(pw.Context? context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Image(crest, width: 40, height: 36),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      AppIdentity.institution,
                      style: pw.TextStyle(
                        font: fontBold,
                        fontSize: 9,
                        color: _accent,
                      ),
                    ),
                    pw.Text(
                      'Planificación de rol de turno',
                      style: pw.TextStyle(font: fontBold, fontSize: 12, color: _ink),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      draft.name,
                      style: pw.TextStyle(font: fontBold, fontSize: 11, color: _ink),
                    ),
                    pw.Text('Periodo: $periodText', style: pw.TextStyle(font: font, fontSize: 8)),
                    if (organizationalUnitName != null && organizationalUnitName.isNotEmpty)
                      pw.Text('Unidad: $organizationalUnitName',
                          style: pw.TextStyle(font: font, fontSize: 8)),
                  ],
                ),
              ),
              pw.Text(
                'Generado: $generated',
                style: pw.TextStyle(font: font, fontSize: 7, color: _ink),
              ),
            ],
          ),
          pw.SizedBox(height: 6),
          pw.Wrap(
            spacing: 10,
            runSpacing: 2,
            children: [
              for (final entry in codec.legend)
                pw.Text(
                  '${entry.code}: ${entry.description}',
                  style: pw.TextStyle(font: font, fontSize: 6.5),
                ),
            ],
          ),
        ],
      );

  pw.TableRow dayHeaderRow() => pw.TableRow(
        decoration: const pw.BoxDecoration(color: _headerBg),
        children: [
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            child: pw.Text('Funcionario', style: pw.TextStyle(font: fontBold, fontSize: 7)),
          ),
          for (final day in days)
            pw.Container(
              decoration: pw.BoxDecoration(
                color: day.weekday == DateTime.saturday
                    ? _satBg
                    : day.weekday == DateTime.sunday
                        ? _sunBg
                        : _headerBg,
                border: day.weekday == DateTime.sunday
                    ? const pw.Border(right: pw.BorderSide(color: _weekEndBorder, width: 1))
                    : null,
              ),
              padding: const pw.EdgeInsets.symmetric(horizontal: 1, vertical: 2),
              child: pw.Column(
                mainAxisSize: pw.MainAxisSize.min,
                children: [
                  pw.Text(
                    '${day.day}',
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(font: fontBold, fontSize: 7),
                  ),
                  pw.Text(
                    shiftRoleWeekdayShort[day.weekday - 1],
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(font: font, fontSize: 5.8),
                  ),
                ],
              ),
            ),
        ],
      );

  pw.TableRow memberRow(ShiftRoleEditorMember member) => pw.TableRow(
        children: [
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: pw.Text(
              employeesById[member.employeeId]?.fullName ?? member.employeeId,
              style: pw.TextStyle(font: font, fontSize: 6.5),
            ),
          ),
          for (final day in days)
            pw.Container(
              alignment: pw.Alignment.center,
              height: 11,
              decoration: pw.BoxDecoration(
                color: day.weekday == DateTime.saturday
                    ? _satBg
                    : day.weekday == DateTime.sunday
                        ? _sunBg
                        : null,
                border: day.weekday == DateTime.sunday
                    ? const pw.Border(right: pw.BorderSide(color: _weekEndBorder, width: 1))
                    : null,
              ),
              child: pw.Text(
                codec.cellCode(draft, member, day),
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(font: fontBold, fontSize: 6.5, color: _ink),
              ),
            ),
        ],
      );

  pw.Table buildTable(List<ShiftRoleEditorMember> chunk) => pw.Table(
        border: pw.TableBorder.all(color: _line, width: 0.25),
        columnWidths: {
          0: const pw.FixedColumnWidth(118),
          for (var i = 0; i < days.length; i++) i + 1: pw.FixedColumnWidth(dayColWidth),
        },
        children: [dayHeaderRow(), for (final m in chunk) memberRow(m)],
      );

  const rowsPerPage = 12;
  final chunks = <List<ShiftRoleEditorMember>>[];
  for (var i = 0; i < members.length; i += rowsPerPage) {
    chunks.add(members.sublist(i, i + rowsPerPage > members.length ? members.length : i + rowsPerPage));
  }
  if (chunks.isEmpty) {
    chunks.add(const []);
  }

  final document = pw.Document(title: 'Planificación de rol de turno');
  final totalPages = chunks.length;

  for (var pageIndex = 0; pageIndex < chunks.length; pageIndex++) {
    final pageNum = pageIndex + 1;
    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.fromLTRB(20, 16, 20, 18),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            headerBlock(context),
            pw.SizedBox(height: 6),
            pw.Expanded(child: buildTable(chunks[pageIndex])),
            pw.SizedBox(height: 6),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Funcionarios: ${members.length} · Asignaciones especiales: $specialCount',
                        style: pw.TextStyle(font: font, fontSize: 7),
                      ),
                      if (draft.description != null && draft.description!.trim().isNotEmpty)
                        pw.Text(
                          'Observaciones: ${draft.description!.trim()}',
                          style: pw.TextStyle(font: font, fontSize: 7),
                          maxLines: 3,
                        ),
                    ],
                  ),
                ),
                if (totalPages > 1)
                  pw.Text(
                    'Página $pageNum de $totalPages',
                    style: pw.TextStyle(font: font, fontSize: 7, color: _ink),
                  ),
              ],
            ),
            pw.SizedBox(height: 8),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: [
                _signatureBlock(font, fontBold, 'Elaborado por'),
                _signatureBlock(font, fontBold, 'Aprobado por'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  return document.save();
}

pw.Widget _signatureBlock(pw.Font font, pw.Font fontBold, String title) => pw.Column(
      children: [
        pw.Text(title, style: pw.TextStyle(font: fontBold, fontSize: 8)),
        pw.SizedBox(height: 24),
        pw.Container(
          width: 150,
          decoration: const pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: _ink, width: 0.5)),
          ),
        ),
        pw.SizedBox(height: 2),
        pw.Text('Nombre y firma', style: pw.TextStyle(font: font, fontSize: 6.5, color: _ink)),
      ],
    );