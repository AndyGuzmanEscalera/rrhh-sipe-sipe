import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';

/// Calendario flotante compacto para elegir un rango sin pantalla completa.
Future<DateTimeRange?> showCompactDateRangePicker({
  required BuildContext context,
  required GlobalKey anchorKey,
  required DateTime initialStart,
  required DateTime initialEnd,
  DateTime? firstDate,
  DateTime? lastDate,
}) async {
  final anchor = anchorKey.currentContext;
  if (anchor == null) return null;
  final box = anchor.findRenderObject() as RenderBox?;
  if (box == null || !box.hasSize) return null;

  final origin = box.localToGlobal(Offset.zero);
  final anchorSize = box.size;
  final screen = MediaQuery.sizeOf(context);
  final compact = screen.width < 520;
  const panelWidth = 400.0;
  final width = compact ? (screen.width - 24).clamp(320.0, panelWidth) : panelWidth;

  double? left;
  double? top;
  if (!compact) {
    left = origin.dx;
    if (left + width > screen.width - 12) {
      left = (screen.width - width - 12).clamp(8.0, screen.width);
    }
    top = origin.dy + anchorSize.height + 6;
    const estimatedHeight = 460.0;
    if (top + estimatedHeight > screen.height - 12) {
      top = (origin.dy - estimatedHeight - 6).clamp(8.0, screen.height);
    }
  }

  return showGeneralDialog<DateTimeRange>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Periodo',
    barrierColor: Colors.black26,
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (dialogContext, _, __) {
      final panel = _CompactDateRangePanel(
        initialStart: initialStart,
        initialEnd: initialEnd,
        firstDate: firstDate ?? DateTime(1901),
        lastDate: lastDate ?? DateTime(9998, 12, 31),
        onCancel: () => Navigator.pop(dialogContext),
        onApply: (range) => Navigator.pop(dialogContext, range),
      );
      if (compact) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
            child: Material(
              elevation: 10,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: UiColors.border),
              ),
              child: SizedBox(width: width, child: panel),
            ),
          ),
        );
      }
      return Stack(
        children: [
          Positioned(
            left: left,
            top: top,
            width: width,
            child: Material(
              elevation: 10,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: UiColors.border),
              ),
              child: panel,
            ),
          ),
        ],
      );
    },
  );
}

class _CompactDateRangePanel extends StatefulWidget {
  const _CompactDateRangePanel({
    required this.initialStart,
    required this.initialEnd,
    required this.firstDate,
    required this.lastDate,
    required this.onCancel,
    required this.onApply,
  });

  final DateTime initialStart;
  final DateTime initialEnd;
  final DateTime firstDate;
  final DateTime lastDate;
  final VoidCallback onCancel;
  final void Function(DateTimeRange range) onApply;

  @override
  State<_CompactDateRangePanel> createState() => _CompactDateRangePanelState();
}

class _CompactDateRangePanelState extends State<_CompactDateRangePanel> {
  late DateTime _start;
  late DateTime _end;
  late DateTime _focusedDay;
  late final TextEditingController _fromCtrl;
  late final TextEditingController _toCtrl;
  final _dateFormat = DateFormat('dd/MM/yyyy');

  @override
  void initState() {
    super.initState();
    _start = _dateOnly(widget.initialStart);
    _end = _dateOnly(widget.initialEnd);
    if (_start.isAfter(_end)) {
      final swap = _start;
      _start = _end;
      _end = swap;
    }
    _focusedDay = _start;
    _fromCtrl = TextEditingController(text: _dateFormat.format(_start));
    _toCtrl = TextEditingController(text: _dateFormat.format(_end));
  }

  @override
  void dispose() {
    _fromCtrl.dispose();
    _toCtrl.dispose();
    super.dispose();
  }

  DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  void _syncFields() {
    _fromCtrl.text = _dateFormat.format(_start);
    _toCtrl.text = _dateFormat.format(_end);
  }

  void _setRange(DateTime start, DateTime end) {
    final a = _dateOnly(start);
    var b = _dateOnly(end);
    if (a.isAfter(b)) b = a;
    setState(() {
      _start = a;
      _end = b;
      _focusedDay = a;
      _syncFields();
    });
  }

  void _onDaySelected(DateTime day) {
    final picked = _dateOnly(day);
    setState(() {
      if (_start == _end) {
        if (picked.isBefore(_start)) {
          _start = picked;
        } else if (picked.isAfter(_start)) {
          _end = picked;
        }
      } else {
        _start = picked;
        _end = picked;
      }
      _focusedDay = picked;
      _syncFields();
    });
  }

  bool _commitFields() {
    final from = _parseField(_fromCtrl.text);
    final to = _parseField(_toCtrl.text);
    if (from == null || to == null) {
      _showInvalid();
      return false;
    }
    if (from.isBefore(widget.firstDate) ||
        to.isAfter(widget.lastDate) ||
        from.isAfter(to)) {
      _showInvalid();
      return false;
    }
    _setRange(from, to);
    return true;
  }

  DateTime? _parseField(String text) {
    try {
      return _dateOnly(_dateFormat.parseStrict(text.trim()));
    } catch (_) {
      return null;
    }
  }

  void _showInvalid() {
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
          Text('Periodo de consulta',
              style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700, color: UiColors.textPrimary)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _fromCtrl,
                decoration: const InputDecoration(
                  labelText: 'Desde',
                  isDense: true,
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                ),
                style: const TextStyle(fontSize: 13),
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
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                ),
                style: const TextStyle(fontSize: 13),
                onSubmitted: (_) => _commitFields(),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _QuickChip(
                label: 'Hoy',
                onTap: () {
                  final now = DateTime.now();
                  _setRange(now, now);
                },
              ),
              _QuickChip(
                label: 'Este mes',
                onTap: () {
                  final now = DateTime.now();
                  _setRange(
                    DateTime(now.year, now.month),
                    DateTime(now.year, now.month + 1, 0),
                  );
                },
              ),
              _QuickChip(
                label: 'Mes anterior',
                onTap: () {
                  final now = DateTime.now();
                  final first = DateTime(now.year, now.month - 1);
                  _setRange(first, DateTime(now.year, now.month, 0));
                },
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
              currentDate: DateTime.now(),
              onDateChanged: _onDaySelected,
            ),
          ),
          const SizedBox(height: 4),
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
                child: const Text('Aplicar periodo'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      visualDensity: VisualDensity.compact,
      label: Text(label, style: const TextStyle(fontSize: 12)),
      backgroundColor: UiColors.primarySoft,
      side: BorderSide(color: UiColors.primaryMuted.withOpacity(.6)),
      onPressed: onTap,
    );
  }
}