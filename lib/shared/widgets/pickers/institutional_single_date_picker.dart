import 'package:flutter/material.dart';
import 'package:rrhh_sipe_sipe/core/datetime/institutional_clock.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';
import 'institutional_date_format.dart';
import 'picker_shell.dart';

typedef InstitutionalDatePickerResult = ({DateTime? date, bool cleared});

Future<InstitutionalDatePickerResult?> showInstitutionalSingleDatePicker({
  required BuildContext context,
  required GlobalKey anchorKey,
  required DateTime initialDate,
  DateTime? firstDate,
  DateTime? lastDate,
  String title = 'Fecha',
  bool clearable = false,
}) async {
  return showInstitutionalPickerShell<InstitutionalDatePickerResult>(
    context: context,
    anchorKey: anchorKey,
    builder: (dialogContext, onClose) => _SingleDatePanel(
      title: title,
      initialDate: initialDate,
      firstDate: firstDate ?? DateTime(1901),
      lastDate: lastDate ?? DateTime(9998, 12, 31),
      onCancel: onClose,
      onApply: (value) =>
          Navigator.pop(dialogContext, (date: value, cleared: false)),
      onClear: clearable
          ? () => Navigator.pop(dialogContext, (date: null, cleared: true))
          : null,
    ),
  );
}

class _SingleDatePanel extends StatefulWidget {
  const _SingleDatePanel({
    required this.title,
    required this.initialDate,
    required this.firstDate,
    required this.lastDate,
    required this.onCancel,
    required this.onApply,
    this.onClear,
  });

  final String title;
  final DateTime initialDate;
  final DateTime firstDate;
  final DateTime lastDate;
  final VoidCallback onCancel;
  final void Function(DateTime date) onApply;
  final VoidCallback? onClear;

  @override
  State<_SingleDatePanel> createState() => _SingleDatePanelState();
}

class _SingleDatePanelState extends State<_SingleDatePanel> {
  late DateTime _selected;
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _selected = InstitutionalClock.dateOnly(widget.initialDate);
    _controller = TextEditingController(text: formatInstitutionalDate(_selected));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _commitField() {
    final parsed = parseInstitutionalDate(_controller.text);
    if (parsed == null) {
      _invalid();
      return false;
    }
    if (parsed.isBefore(widget.firstDate) || parsed.isAfter(widget.lastDate)) {
      _invalid();
      return false;
    }
    setState(() => _selected = parsed);
    return true;
  }

  void _invalid() {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(content: Text('Fecha inválida o fuera del rango permitido.')),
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
          const SizedBox(height: 10),
          TextField(
            controller: _controller,
            decoration: const InputDecoration(
              labelText: 'DD/MM/AAAA',
              isDense: true,
              suffixIcon: Icon(Icons.calendar_month_outlined, size: 18),
            ),
            onSubmitted: (_) => _commitField(),
          ),
          const SizedBox(height: 8),
          Theme(
            data: theme.copyWith(
              colorScheme: theme.colorScheme.copyWith(
                primary: UiColors.primary,
                onPrimary: Colors.white,
              ),
            ),
            child: CalendarDatePicker(
              initialDate: _selected,
              firstDate: widget.firstDate,
              lastDate: widget.lastDate,
              currentDate: InstitutionalClock.today(),
              onDateChanged: (day) {
                setState(() {
                  _selected = InstitutionalClock.dateOnly(day);
                  _controller.text = formatInstitutionalDate(_selected);
                });
              },
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (widget.onClear != null)
                TextButton(onPressed: widget.onClear, child: const Text('Limpiar')),
              TextButton(onPressed: widget.onCancel, child: const Text('Cancelar')),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: UiColors.primary),
                onPressed: () {
                  if (!_commitField()) return;
                  widget.onApply(_selected);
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