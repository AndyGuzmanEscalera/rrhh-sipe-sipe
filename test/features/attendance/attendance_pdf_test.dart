import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/features/attendance/models/attendance_pdf.dart';

import 'attendance_fixtures.dart';

WorkShift _shift({
  required String name,
  required List<Map<String, Object?>> blocks,
}) =>
    WorkShift.fromJson({
      'id': 'shift-1',
      'name': name,
      'is_active': true,
      'schedule_effective_from': '2026-10-01',
      'blocks': blocks,
    });

Map<String, dynamic> _splitDayJson({required String date, bool night = false}) {
  final next = DateTime.parse(date).add(const Duration(days: 1));
  final nextKey =
      '${next.year.toString().padLeft(4, '0')}-${next.month.toString().padLeft(2, '0')}-${next.day.toString().padLeft(2, '0')}';
  return {
    'date': date,
    'status': 'NORMAL',
    'schedule': {
      'shift_id': 'shift-1',
      'name': 'Turno dividido',
      'cross_day': night,
      'events': [
        {'kind': 'morning_entry', 'expected_at': '${date}T08:00:00'},
        {'kind': 'morning_exit', 'expected_at': '${date}T12:00:00'},
        {'kind': 'afternoon_entry', 'expected_at': '${date}T14:00:00'},
        {'kind': 'final_exit', 'expected_at': '${night ? nextKey : date}T22:00:00'},
      ],
    },
    'morning_entry': '${date}T08:01:00',
    'morning_exit': '${date}T12:00:00',
    'afternoon_entry': '${date}T14:02:00',
    'final_exit': '${night ? nextKey : date}T22:05:00',
    'late_minutes': 2.0,
    'early_exit_minutes': 0.0,
    'overtime_minutes': 5.0,
    'pending_configuration': [],
    'justification_observation': null,
    'exit_authorizations': [],
    'original_records': [
      {
        'record_id': 'r1',
        'timestamp': '${date}T08:01:00',
        'status': 89,
        'punch': 42,
        'source': 'SOURCE_API'
      },
      {
        'record_id': 'r2',
        'timestamp': '${date}T12:00:00',
        'status': 89,
        'punch': 42,
        'source': 'SOURCE_API'
      },
      {
        'record_id': 'r3',
        'timestamp': '${date}T14:02:00',
        'status': 89,
        'punch': 42,
        'source': 'SOURCE_API'
      },
      {
        'record_id': 'r4',
        'timestamp': '${night ? nextKey : date}T22:05:00',
        'status': 89,
        'punch': 42,
        'source': 'SOURCE_API'
      },
    ],
    'incidents': [],
    'suggestions': [],
  };
}

Map<String, dynamic> _longObservationDay() => {
      ...dayJson(),
      'justification_observation':
          'Hoja de salida autorizada N. 45/2026. Salida institucional prolongada con retorno verificado. '
          'Observacion adicional para validar el salto de linea en el PDF vertical sin desbordar el ancho util.',
      'exit_authorizations': [
        {
          'id': 'exit-1',
          'authorized_from': '2026-10-01T12:00:00',
          'authorized_to': '2026-10-01T16:00:00',
          'is_active': true,
          'observation':
              'Comision de servicio en La Paz. Retorno confirmado por Recursos Humanos.',
          'reason': 'Comision',
        },
      ],
    };

int _pageCount(List<int> bytes) =>
    RegExp(r'/Type\s*/Page\b').allMatches(String.fromCharCodes(bytes)).length;

Future<List<int>> _build(Map<String, dynamic> reportJson, WorkShift shift) async {
  final report = AttendanceReport.fromJson(reportJson);
  return buildAttendancePdf(report, shift);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('genera PDF vertical carta: turno continuo', () async {
    final bytes = await _build(
      reportJson(singleShift: true),
      _shift(
        name: 'Continuo',
        blocks: [
          {
            'entry_time': '08:00',
            'exit_time': '18:00',
            'entry_tolerance': 5,
          },
        ],
      ),
    );
    expect(bytes.length, greaterThan(800));
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    expect(PdfPageFormat.letter.width < PdfPageFormat.letter.height, isTrue);
  });

  test('genera PDF con turno dividido y columnas de doble jornada', () async {
    final bytes = await _build(
      {
        ...reportJson(singleShift: false),
        'days': [_splitDayJson(date: '2026-10-01')],
      },
      _shift(
        name: 'Dividido',
        blocks: [
          {'entry_time': '08:00', 'exit_time': '12:00', 'entry_tolerance': 5},
          {'entry_time': '14:00', 'exit_time': '18:00', 'entry_tolerance': 5},
        ],
      ),
    );
    expect(bytes, isNotEmpty);
    expect(_pageCount(bytes), greaterThanOrEqualTo(1));
  });

  test('genera PDF con marca nocturna que cruza de dia', () async {
    final bytes = await _build(
      {
        ...reportJson(singleShift: false),
        'days': [_splitDayJson(date: '2026-10-07', night: true)],
      },
      _shift(
        name: 'Nocturno',
        blocks: [
          {
            'entry_time': '22:00',
            'exit_time': '06:00',
            'entry_tolerance': 10,
            'ends_next_day': true,
          },
        ],
      ),
    );
    expect(bytes, isNotEmpty);
  });

  test('periodo mensual completo produce varias paginas', () async {
    final days = [
      for (var day = 1; day <= 31; day++)
        dayJson(
          date:
              '2026-10-${day.toString().padLeft(2, '0')}',
          status: day.isEven ? 'NORMAL' : 'OBSERVATION',
        ),
    ];
    final bytes = await _build(
      {
        ...reportJson(singleShift: true),
        'period': {'start_date': '2026-10-01', 'end_exclusive': '2026-11-01'},
        'days': days,
      },
      _shift(
        name: 'Mensual',
        blocks: [
          {'entry_time': '08:00', 'exit_time': '18:00', 'entry_tolerance': 5},
        ],
      ),
    );
    expect(_pageCount(bytes), greaterThan(1));
  });

  test('observaciones extensas y hoja de salida no abortan la generacion', () async {
    final bytes = await _build(
      {
        ...reportJson(singleShift: true),
        'days': [_longObservationDay()],
      },
      _shift(
        name: 'Continuo',
        blocks: [
          {'entry_time': '08:00', 'exit_time': '18:00', 'entry_tolerance': 5},
        ],
      ),
    );
    expect(bytes.length, greaterThan(1000));
  });
}