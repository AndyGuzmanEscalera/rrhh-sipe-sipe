import 'package:flutter/material.dart';
import 'package:rrhh_sipe_sipe/core/datetime/institutional_clock.dart';
import 'institutional_date_format.dart';
import 'institutional_date_range_picker.dart';
import 'institutional_single_date_picker.dart';

class InstitutionalDateRangeField extends StatelessWidget {
  const InstitutionalDateRangeField({
    required this.start,
    required this.end,
    required this.onChanged,
    this.firstDate,
    this.lastDate,
    this.label,
    this.compact = false,
    super.key,
  });

  final DateTime start;
  final DateTime end;
  final ValueChanged<DateTimeRange> onChanged;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final String? label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final anchorKey = GlobalKey();
    final text =
        '${formatInstitutionalDate(start)} — ${formatInstitutionalDate(end)}';
    return OutlinedButton.icon(
        key: anchorKey,
        style: OutlinedButton.styleFrom(
          minimumSize: Size(compact ? 0 : 220, 36),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        ),
        icon: const Icon(Icons.date_range, size: 18),
        label: Text(label ?? text, style: const TextStyle(fontSize: 13)),
        onPressed: () async {
          final range = await showInstitutionalDateRangePicker(
            context: context,
            anchorKey: anchorKey,
            initialStart: start,
            initialEnd: end,
            firstDate: firstDate,
            lastDate: lastDate,
          );
          if (range != null) onChanged(range);
        },
      );
  }
}

class InstitutionalDateField extends StatelessWidget {
  const InstitutionalDateField({
    required this.value,
    required this.onChanged,
    this.firstDate,
    this.lastDate,
    this.label = 'Fecha',
    this.clearable = false,
    super.key,
  });

  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final String label;
  final bool clearable;

  @override
  Widget build(BuildContext context) {
    final anchorKey = GlobalKey();
    final display = value == null ? 'Seleccionar…' : formatInstitutionalDate(value!);
    return InkWell(
      onTap: () async {
        final picked = await showInstitutionalSingleDatePicker(
          context: context,
          anchorKey: anchorKey,
          initialDate: value ?? InstitutionalClock.today(),
          firstDate: firstDate,
          lastDate: lastDate,
          title: label,
          clearable: clearable,
        );
        if (picked == null) return;
        if (picked.cleared) {
          onChanged(null);
        } else if (picked.date != null) {
          onChanged(picked.date);
        }
      },
      child: InputDecorator(
        key: anchorKey,
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          suffixIcon: const Icon(Icons.calendar_month_outlined, size: 18),
          border: const OutlineInputBorder(),
        ),
        child: Text(display, style: const TextStyle(fontSize: 13)),
      ),
    );
  }
}