import 'package:flutter/material.dart';
import 'package:rrhh_sipe_sipe/core/datetime/institutional_clock.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';

import 'institutional_date_fields.dart';
import 'institutional_date_format.dart';
import 'institutional_datetime.dart';
import 'institutional_time_picker.dart';

enum InstitutionalIntervalMode { fullDay, specific }

/// Intervalo institucional: jornada completa o rango con fecha/hora separadas.
class InstitutionalDateTimeIntervalSection extends StatelessWidget {
  const InstitutionalDateTimeIntervalSection({
    required this.mode,
    required this.onModeChanged,
    required this.start,
    required this.end,
    required this.onIntervalChanged,
    super.key,
  });

  final InstitutionalIntervalMode mode;
  final ValueChanged<InstitutionalIntervalMode> onModeChanged;
  final DateTime start;
  final DateTime end;
  final void Function(DateTime start, DateTime end) onIntervalChanged;

  Future<void> _pickTime(
    BuildContext context, {
    required DateTime current,
    required String title,
    required void Function(int hour, int minute) onPicked,
  }) async {
    final picked = await showInstitutionalTimePicker(
      context: context,
      initialValue: formatInstitutionalTime(current.hour, current.minute),
      title: title,
    );
    if (picked == null) return;
    final parts = picked.split(':');
    onPicked(int.parse(parts[0]), int.parse(parts[1]));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<InstitutionalIntervalMode>(
          segments: const [
            ButtonSegment(
              value: InstitutionalIntervalMode.fullDay,
              label: Text('Jornada completa'),
            ),
            ButtonSegment(
              value: InstitutionalIntervalMode.specific,
              label: Text('Intervalo específico'),
            ),
          ],
          selected: {mode},
          onSelectionChanged: (values) {
            final next = values.first;
            onModeChanged(next);
            if (next == InstitutionalIntervalMode.fullDay) {
              final range = institutionalFullDayRange(start);
              onIntervalChanged(range.start, range.end);
            }
          },
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: UiColors.primarySoft,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            formatInstitutionalInterval(start, end),
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
          ),
        ),
        const SizedBox(height: 12),
        if (mode == InstitutionalIntervalMode.fullDay) ...[
          InstitutionalDateField(
            label: 'Fecha de la jornada',
            value: InstitutionalClock.dateOnly(start),
            onChanged: (date) {
              if (date == null) return;
              final range = institutionalFullDayRange(date);
              onIntervalChanged(range.start, range.end);
            },
          ),
        ] else ...[
          InstitutionalDateField(
            label: 'Fecha inicial',
            value: InstitutionalClock.dateOnly(start),
            onChanged: (date) {
              if (date == null) return;
              onIntervalChanged(
                institutionalDateTime(date, start.hour, start.minute),
                end,
              );
            },
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _pickTime(
              context,
              current: start,
              title: 'Hora inicial',
              onPicked: (h, m) => onIntervalChanged(
                institutionalDateTime(start, h, m),
                end,
              ),
            ),
            icon: const Icon(Icons.schedule, size: 18),
            label: Text(
              'Hora inicial: ${formatInstitutionalTime(start.hour, start.minute)}',
              style: const TextStyle(fontSize: 13),
            ),
          ),
          const SizedBox(height: 12),
          InstitutionalDateField(
            label: 'Fecha final',
            value: InstitutionalClock.dateOnly(end),
            onChanged: (date) {
              if (date == null) return;
              onIntervalChanged(
                start,
                institutionalDateTime(date, end.hour, end.minute),
              );
            },
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _pickTime(
              context,
              current: end,
              title: 'Hora final',
              onPicked: (h, m) => onIntervalChanged(
                start,
                institutionalDateTime(end, h, m),
              ),
            ),
            icon: const Icon(Icons.schedule_outlined, size: 18),
            label: Text(
              'Hora final: ${formatInstitutionalTime(end.hour, end.minute)}',
              style: const TextStyle(fontSize: 13),
            ),
          ),
        ],
      ],
    );
  }
}