import 'package:flutter/material.dart';
import 'package:rrhh_sipe_sipe/core/datetime/institutional_clock.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';
import 'institutional_date_format.dart';
import 'picker_shell.dart';

typedef DateRangePreset = ({String label, DateTimeRange range});

List<DateRangePreset> defaultInstitutionalRangePresets() {
  final today = InstitutionalClock.today();
  final yesterday = today.subtract(const Duration(days: 1));
  return [
    (label: 'Hoy', range: DateTimeRange(start: today, end: today)),
    (label: 'Ayer', range: DateTimeRange(start: yesterday, end: yesterday)),
    (
      label: 'Esta semana',
      range: InstitutionalClock.currentWeekToToday(),
    ),
    (
      label: 'Semana anterior',
      range: InstitutionalClock.previousWeek(),
    ),
    (label: 'Este mes', range: InstitutionalClock.currentMonth()),
    (label: 'Mes anterior', range: InstitutionalClock.previousMonth()),
  ];
}

Future<DateTimeRange?> showInstitutionalDateRangePicker({
  required BuildContext context,
  required GlobalKey anchorKey,
  required DateTime initialStart,
  required DateTime initialEnd,
  DateTime? firstDate,
  DateTime? lastDate,
  List<DateRangePreset>? presets,
  String title = 'Periodo',
}) async {
  return showInstitutionalPickerShell<DateTimeRange>(
    context: context,
    anchorKey: anchorKey,
    builder: (dialogContext, onClose) => _RangePanel(
      title: title,
      initialStart: initialStart,
      initialEnd: initialEnd,
      firstDate: firstDate ?? DateTime(1901),
      lastDate: lastDate ?? DateTime(9998, 12, 31),
      presets: presets ?? defaultInstitutionalRangePresets(),
      onCancel: onClose,
      onApply: (range) => Navigator.pop(dialogContext, range),
    ),
  );
}

/// Compatibilidad con el nombre anterior.
Future<DateTimeRange?> showCompactDateRangePicker({
  required BuildContext context,
  required GlobalKey anchorKey,
  required DateTime initialStart,
  required DateTime initialEnd,
  DateTime? firstDate,
  DateTime? lastDate,
}) =>
    showInstitutionalDateRangePicker(
      context: context,
      anchorKey: anchorKey,
      initialStart: initialStart,
      initialEnd: initialEnd,
      firstDate: firstDate,
      lastDate: lastDate,
    );

class _RangePanel extends StatefulWidget {
  const _RangePanel({
    required this.title,
    required this.initialStart,
    required this.initialEnd,
    required this.firstDate,
    required this.lastDate,
    required this.presets,
    required this.onCancel,
    required this.onApply,
  });

  final String title;
  final DateTime initialStart;
  final DateTime initialEnd;
  final DateTime firstDate;
  final DateTime lastDate;
  final List<DateRangePreset> presets;
  final VoidCallback onCancel;
  final void Function(DateTimeRange range) onApply;

  @override
  State<_RangePanel> createState() => _RangePanelState();
}

class _RangePanelState extends State<_RangePanel> {
  late DateTime _start;
  late DateTime _end;
  late DateTime _focusedDay;
  DateTime? _pendingStart;
  late final TextEditingController _fromCtrl;
  late final TextEditingController _toCtrl;

  @override
  void initState() {
    super.initState();
    _start = InstitutionalClock.dateOnly(widget.initialStart);
    _end = InstitutionalClock.dateOnly(widget.initialEnd);
    if (_start.isAfter(_end)) {
      final swap = _start;
      _start = _end;
      _end = swap;
    }
    _focusedDay = _start;
    _fromCtrl = TextEditingController(text: formatInstitutionalDate(_start));
    _toCtrl = TextEditingController(text: formatInstitutionalDate(_end));
  }

  @override
  void dispose() {
    _fromCtrl.dispose();
    _toCtrl.dispose();
    super.dispose();
  }

  int get _dayCount => _end.difference(_start).inDays + 1;

  void _syncFields() {
    _fromCtrl.text = formatInstitutionalDate(_start);
    _toCtrl.text = formatInstitutionalDate(_end);
  }

  void _setRange(DateTime start, DateTime end) {
    var a = InstitutionalClock.dateOnly(start);
    var b = InstitutionalClock.dateOnly(end);
    if (a.isAfter(b)) {
      final swap = a;
      a = b;
      b = swap;
    }
    setState(() {
      _start = a;
      _end = b;
      _focusedDay = a;
      _pendingStart = null;
      _syncFields();
    });
  }

  void _onDaySelected(DateTime day) {
    final picked = InstitutionalClock.dateOnly(day);
    setState(() {
      if (_pendingStart == null) {
        _pendingStart = picked;
        _start = picked;
        _end = picked;
      } else {
        _setRange(_pendingStart!, picked);
        return;
      }
      _focusedDay = picked;
      _syncFields();
    });
  }

  bool _commitFields() {
    final from = parseInstitutionalDate(_fromCtrl.text);
    final to = parseInstitutionalDate(_toCtrl.text);
    if (from == null || to == null) {
      _invalid();
      return false;
    }
    if (from.isBefore(widget.firstDate) ||
        to.isAfter(widget.lastDate) ||
        from.isAfter(to)) {
      _invalid();
      return false;
    }
    _setRange(from, to);
    return true;
  }

  void _invalid() {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(content: Text('Revise las fechas del periodo.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.title,
              style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700, color: UiColors.textPrimary)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _fromCtrl,
                decoration: const InputDecoration(
                  labelText: 'Desde',
                  isDense: true,
                ),
                onSubmitted: (_) => _commitFields(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _toCtrl,
                decoration: const InputDecoration(
                  labelText: 'Hasta',
                  isDense: true,
                ),
                onSubmitted: (_) => _commitFields(),
              ),
            ),
          ]),
          const SizedBox(height: 6),
          Text(
            '${formatInstitutionalDate(_start)} — ${formatInstitutionalDate(_end)} · $_dayCount día${_dayCount == 1 ? '' : 's'}',
            style: theme.textTheme.bodySmall?.copyWith(color: UiColors.textSecondary),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final preset in widget.presets)
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(preset.label, style: const TextStyle(fontSize: 12)),
                  backgroundColor: UiColors.primarySoft,
                  side: BorderSide(color: UiColors.primaryMuted.withOpacity(.5)),
                  onPressed: () => _setRange(preset.range.start, preset.range.end),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Theme(
            data: theme.copyWith(
              colorScheme: theme.colorScheme.copyWith(
                primary: UiColors.primary,
                onPrimary: Colors.white,
              ),
            ),
            child: CalendarDatePicker(
              initialDate: _focusedDay,
              firstDate: widget.firstDate,
              lastDate: widget.lastDate,
              currentDate: InstitutionalClock.today(),
              onDateChanged: _onDaySelected,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(onPressed: widget.onCancel, child: const Text('Cancelar')),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: UiColors.primary),
                onPressed: () {
                  if (!_commitFields()) return;
                  widget.onApply(DateTimeRange(start: _start, end: _end));
                },
                child: const Text('Aplicar'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}