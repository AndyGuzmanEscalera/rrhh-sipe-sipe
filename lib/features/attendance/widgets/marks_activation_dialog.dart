import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:failures/failures.dart';
import 'package:intl/intl.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/auth/permissions.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';
import 'package:rrhh_sipe_sipe/features/app/cubit/app_session_cubit.dart';
import 'package:rrhh_sipe_sipe/injection/get_it.dart';

class MarkReviewDialog extends StatefulWidget {
  const MarkReviewDialog({
    required this.day,
    required this.employeeId,
    required this.save,
    super.key,
  });

  final ServerAttendanceDay day;
  final String employeeId;
  final Future<Result<void, Failure>> Function(Map<String, String>, String)
      save;

  @override
  State<MarkReviewDialog> createState() => _MarkReviewDialogState();
}

class _MarkReviewDialogState extends State<MarkReviewDialog> {
  late final _decisions = Map<String, String>.of(widget.day.manualDecisions);
  late final _explicitlyActive = {
    for (final entry in widget.day.manualDecisions.entries)
      if (entry.value == 'active') entry.key,
  };
  final _beforeExclusion = <String, String?>{};
  final _form = GlobalKey<FormState>();
  final _reasonField = GlobalKey<FormFieldState<String>>();
  final _sheetNumber = TextEditingController();
  String _reason = '';
  String? _error;
  bool _saving = false;
  late bool _justifyExitSheet;
  late DateTime _authFrom;
  late DateTime _authTo;
  bool _voidExitSheet = false;

  @override
  void initState() {
    super.initState();
    final auth = widget.day.exitAuthorization;
    _justifyExitSheet = auth?.isActive == true;
    _authFrom = auth?.authorizedFrom ??
        DateTime(widget.day.date.year, widget.day.date.month, widget.day.date.day,
            9);
    _authTo = auth?.authorizedTo ??
        DateTime(widget.day.date.year, widget.day.date.month, widget.day.date.day,
            17);
    if (auth?.reason.isNotEmpty == true) {
      _reason = auth!.reason;
    }
    _sheetNumber.text = auth?.sheetNumber ?? '';
  }

  @override
  void dispose() {
    _sheetNumber.dispose();
    super.dispose();
  }

  bool _hasMark(String kind) => switch (kind) {
        'morning_entry' => widget.day.morningEntry != null,
        'morning_exit' => widget.day.morningExit != null,
        'afternoon_entry' => widget.day.afternoonEntry != null,
        'final_exit' => widget.day.finalExit != null,
        _ => false,
      };

  Future<void> _pickMoment(bool start) async {
    final base = start ? _authFrom : _authTo;
    final date = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: widget.day.date.subtract(const Duration(days: 1)),
      lastDate: widget.day.date.add(const Duration(days: 1)),
      locale: const Locale('es', 'BO'),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
    );
    if (time == null || !mounted) return;
    final value = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    setState(() {
      if (start) {
        _authFrom = value;
      } else {
        _authTo = value;
      }
    });
  }

  bool _isActive(String recordId) {
    final decision = _decisions[recordId];
    return decision == null
        ? !widget.day.excludedRecordIds.contains(recordId)
        : decision != 'inactive';
  }

  void _setActive(String recordId, bool active) => setState(() {
        if (!active) {
          _beforeExclusion[recordId] = _decisions[recordId];
          _decisions[recordId] = 'inactive';
        } else if (_beforeExclusion.containsKey(recordId)) {
          final previous = _beforeExclusion.remove(recordId);
          if (previous == null) {
            _decisions.remove(recordId);
          } else {
            _decisions[recordId] = previous;
          }
        } else {
          _explicitlyActive.add(recordId);
          _decisions[recordId] = 'active';
        }
      });

  void _classify(String recordId, String value) => setState(() {
        if (value != 'automatic') {
          _decisions[recordId] = value;
        } else if (_explicitlyActive.contains(recordId) ||
            widget.day.excludedRecordIds.contains(recordId)) {
          _decisions[recordId] = 'active';
        } else {
          _decisions.remove(recordId);
        }
      });

  Future<void> _save({bool reset = false}) async {
    if (_saving) return;
    if (!_form.currentState!.validate()) {
      final field = _reasonField.currentContext;
      if (field != null) {
        await Scrollable.ensureVisible(field,
            duration: const Duration(milliseconds: 180));
      }
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final repository = sl<AttendanceRepository>();
    final dayKey = DateFormat('yyyy-MM-dd').format(widget.day.date);
    final markChanged = reset || _decisions.isNotEmpty;
    if (markChanged) {
      final markResult =
          await widget.save(reset ? {} : Map.of(_decisions), _reason.trim());
      if (!mounted) return;
      final markOk = markResult.when(ok: (_) => true, err: (_) => false);
      if (!markOk) {
        markResult.when(
          ok: (_) {},
          err: (failure) => setState(() {
            _error = failure.message;
            _saving = false;
          }),
        );
        return;
      }
    }
    if (_voidExitSheet) {
      final voidResult =
          await repository.voidExitAuthorization(widget.employeeId, dayKey);
      if (!mounted) return;
      return voidResult.when(
        ok: (_) => Navigator.pop(context, true),
        err: (failure) => setState(() {
          _error = failure.message;
          _saving = false;
        }),
      );
    }
    if (_justifyExitSheet) {
      final exitResult = await repository.saveExitAuthorization(
        widget.employeeId,
        dayKey,
        authorizedFrom: _authFrom,
        authorizedTo: _authTo,
        reason: _reason.trim(),
        sheetNumber: _sheetNumber.text,
      );
      if (!mounted) return;
      return exitResult.when(
        ok: (_) => Navigator.pop(context, true),
        err: (failure) => setState(() {
          _error = failure.message;
          _saving = false;
        }),
      );
    }
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final day = widget.day;
    final theme = Theme.of(context);
    final labels = {
      'morning_entry': 'Entrada 1',
      'morning_exit': 'Salida 1',
      'afternoon_entry': 'Entrada 2',
      'final_exit': day.eventKinds.length > 2 ? 'Salida 2' : 'Salida 1',
    };
    final classifications = {
      'automatic': 'Automática',
      for (final kind in day.eventKinds)
        if (labels.containsKey(kind)) kind: labels[kind]!,
    };
    final fullDate = DateFormat('dd/MM/yyyy');
    final clock = DateFormat('HH:mm:ss');
    final actionText = theme.textTheme.labelLarge?.copyWith(
      fontSize: 13,
      fontWeight: FontWeight.w600,
    );

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
      backgroundColor: UiColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: 680,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ColoredBox(
              color: UiColors.primarySoft,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(children: [
                  const Icon(Icons.fact_check_outlined,
                      color: UiColors.primary, size: 26),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Revisar marcaciones',
                          style: theme.textTheme.titleLarge?.copyWith(
                              fontSize: 20, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text('Asistencia del ${fullDate.format(day.date)}',
                          style: const TextStyle(
                              fontSize: 13, color: UiColors.textSecondary)),
                    ],
                  )),
                ]),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ReviewSchedule(day: day, labels: labels),
                      const SizedBox(height: 10),
                      for (final kind in day.eventKinds)
                        if (labels.containsKey(kind) && !_hasMark(kind))
                          _MissingMarkRow(
                            label: labels[kind]!,
                            justified: day.exitAuthorization?.isActive == true &&
                                (day.exitAuthorization?.justifiedMissingEvents
                                        .contains(kind) ??
                                    false),
                          ),
                      const SizedBox(height: 10),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        value: _justifyExitSheet,
                        activeColor: UiColors.primary,
                        onChanged: _saving
                            ? null
                            : (value) => setState(() {
                                  _justifyExitSheet = value;
                                  _voidExitSheet = false;
                                }),
                        title: const Text('Justificar por hoja de salida',
                            style: TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700)),
                      ),
                      if (_justifyExitSheet) ...[
                        Row(children: [
                          Expanded(
                              child: _DateTimeField(
                                  label: 'Desde',
                                  value: _authFrom,
                                  onTap: _saving ? null : () => _pickMoment(true))),
                          const SizedBox(width: 8),
                          Expanded(
                              child: _DateTimeField(
                                  label: 'Hasta',
                                  value: _authTo,
                                  onTap: _saving ? null : () => _pickMoment(false))),
                        ]),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _sheetNumber,
                          decoration: const InputDecoration(
                            labelText: 'N.º de hoja de salida (opcional)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          maxLength: 100,
                          enabled: !_saving,
                        ),
                      ] else if (day.exitAuthorization?.isActive == true) ...[
                        TextButton.icon(
                          onPressed: _saving
                              ? null
                              : () => setState(() => _voidExitSheet = true),
                          icon: const Icon(Icons.cancel_outlined, size: 18),
                          label: Text(_voidExitSheet
                              ? 'Se anulará al guardar'
                              : 'Anular justificación activa'),
                        ),
                      ],
                      const SizedBox(height: 8),
                      if (day.records.isEmpty)
                        const Text('No hay marcaciones para este día.'),
                      for (final mark in day.records)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _ReviewMarkCard(
                            date: fullDate.format(mark.timestamp),
                            time: clock.format(mark.timestamp),
                            active: _isActive(mark.recordId),
                            automaticLabel: labels.containsKey(
                                    day.manualDecisions[mark.recordId])
                                ? null
                                : labels[
                                    day.evaluatedRecordKinds[mark.recordId]],
                            options: classifications,
                            classification: classifications
                                    .containsKey(_decisions[mark.recordId])
                                ? _decisions[mark.recordId]!
                                : 'automatic',
                            onToggle: _saving
                                ? null
                                : (active) => _setActive(mark.recordId, active),
                            onClassify: _saving || !_isActive(mark.recordId)
                                ? null
                                : (value) => _classify(mark.recordId, value!),
                          ),
                        ),
                      const SizedBox(height: 6),
                      TextFormField(
                        key: _reasonField,
                        decoration: const InputDecoration(
                          labelText: 'Motivo de la corrección',
                          hintText:
                              'Describe por qué se corrigen las marcaciones',
                          border: OutlineInputBorder(),
                          alignLabelWithHint: true,
                        ),
                        enabled: !_saving,
                        minLines: 2,
                        maxLines: 3,
                        maxLength: 300,
                        onChanged: (value) => _reason = value,
                        validator: (value) {
                          final needsReason = _justifyExitSheet ||
                              _voidExitSheet ||
                              _decisions.isNotEmpty;
                          if (!needsReason) return null;
                          if (value == null || value.trim().isEmpty) {
                            return 'Ingrese un motivo.';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1, color: UiColors.border),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(_error!,
                          style: TextStyle(color: theme.colorScheme.error)),
                    ),
                  OverflowBar(
                    alignment: MainAxisAlignment.end,
                    overflowAlignment: OverflowBarAlignment.end,
                    spacing: 8,
                    overflowSpacing: 4,
                    children: [
                      TextButton(
                        style: TextButton.styleFrom(textStyle: actionText),
                        onPressed:
                            _saving ? null : () => Navigator.pop(context),
                        child: const Text('Cancelar'),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          textStyle: actionText,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                        ),
                        onPressed: _saving || day.manualDecisions.isEmpty
                            ? null
                            : () => _save(reset: true),
                        icon: const Icon(Icons.restart_alt, size: 17),
                        label: const Text('Restablecer evaluación automática'),
                      ),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          textStyle: actionText,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                        ),
                        onPressed: _saving ? null : _save,
                        icon: const Icon(Icons.save_outlined, size: 17),
                        label: Text(
                            _saving ? 'Guardando…' : 'Guardar correcciones'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MissingMarkRow extends StatelessWidget {
  const _MissingMarkRow({required this.label, required this.justified});
  final String label;
  final bool justified;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Icon(
            justified ? Icons.verified_outlined : Icons.warning_amber_rounded,
            size: 18,
            color: justified ? UiColors.primary : UiColors.warning,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              justified
                  ? '$label sin marcación — justificada por hoja de salida'
                  : '$label esperada sin marcación',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: justified ? UiColors.primary : UiColors.textSecondary,
              ),
            ),
          ),
        ]),
      );
}

class _DateTimeField extends StatelessWidget {
  const _DateTimeField(
      {required this.label, required this.value, required this.onTap});
  final String label;
  final DateTime value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
            isDense: true,
            enabled: onTap != null,
          ),
          child: Text(
            DateFormat('dd/MM/yyyy HH:mm').format(value),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      );
}

class _ReviewSchedule extends StatelessWidget {
  const _ReviewSchedule({required this.day, required this.labels});
  final ServerAttendanceDay day;
  final Map<String, String> labels;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: UiColors.background,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            day.shift == null
                ? 'Horarios programados'
                : 'Horarios programados · ${day.shift}',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 4),
          if (day.expectedTimes.isEmpty)
            const Text('Sin horario programado para esta fecha.',
                style: TextStyle(fontSize: 12))
          else
            Wrap(spacing: 14, runSpacing: 4, children: [
              for (final (index, time) in day.expectedTimes.indexed)
                if (index < day.eventKinds.length &&
                    labels.containsKey(day.eventKinds[index]))
                  Text(
                    '${labels[day.eventKinds[index]]}: '
                    '${DateFormat(DateUtils.isSameDay(time, day.date) ? 'HH:mm' : 'dd/MM HH:mm').format(time)}',
                    style: const TextStyle(
                        fontSize: 12, color: UiColors.textSecondary),
                  ),
            ]),
        ]),
      );
}

class _ReviewMarkCard extends StatelessWidget {
  const _ReviewMarkCard({
    required this.date,
    required this.time,
    required this.active,
    required this.automaticLabel,
    required this.options,
    required this.classification,
    required this.onToggle,
    required this.onClassify,
  });

  final String date, time;
  final bool active;
  final String? automaticLabel;
  final Map<String, String> options;
  final String classification;
  final ValueChanged<bool>? onToggle;
  final ValueChanged<String?>? onClassify;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: active ? UiColors.surface : UiColors.background,
          border: Border.all(color: UiColors.border),
          borderRadius: BorderRadius.circular(10),
        ),
        child: LayoutBuilder(builder: (context, constraints) {
          final info = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(time,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      fontFeatures: [FontFeature.tabularFigures()])),
              Text(date,
                  style: const TextStyle(
                      fontSize: 12, color: UiColors.textSecondary)),
              if (automaticLabel case final label?)
                Text('Automática en la consulta: $label',
                    style: const TextStyle(
                        fontSize: 12, color: UiColors.textSecondary)),
            ],
          );
          final toggle = Row(mainAxisSize: MainAxisSize.min, children: [
            Text(active ? 'Activa' : 'Excluida',
                style: TextStyle(
                    color: active ? UiColors.success : UiColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700)),
            const SizedBox(width: 4),
            Switch.adaptive(
                value: active,
                onChanged: onToggle,
                activeColor: UiColors.primary),
          ]);
          final select = InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Clasificación',
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              isDense: true,
            ).copyWith(enabled: onClassify != null),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: classification,
                isDense: true,
                isExpanded: true,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 13,
                      color: UiColors.textPrimary,
                    ),
                items: [
                  for (final option in options.entries)
                    DropdownMenuItem(
                        value: option.key, child: Text(option.value)),
                ],
                onChanged: onClassify,
              ),
            ),
          );
          if (constraints.maxWidth < 460) {
            return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [Expanded(child: info), toggle]),
                  const SizedBox(height: 8),
                  select,
                ]);
          }
          return Row(children: [
            Expanded(child: info),
            const SizedBox(width: 12),
            toggle,
            const SizedBox(width: 12),
            SizedBox(width: 166, child: select),
          ]);
        }),
      );
}

/// Diálogo de marcaciones del día con activación y desactivación individual.
///
/// El registro RAW no se modifica: la decisión se guarda en RRHH y el informe
/// se recalcula sin salir de la pantalla.
class MarksActivationDialog extends StatefulWidget {
  const MarksActivationDialog({
    required this.day,
    required this.onChanged,
    this.readOnly = false,
    super.key,
  });

  final ServerAttendanceDay day;

  /// Recalcula el informe, el calendario y los totales.
  final Future<void> Function() onChanged;
  final bool readOnly;

  @override
  State<MarksActivationDialog> createState() => _MarksActivationDialogState();
}

class _MarksActivationDialogState extends State<MarksActivationDialog> {
  final Map<String, bool> _active = {};
  final Set<String> _pending = {};
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final mark in widget.day.records) {
      _active[mark.recordId] =
          !widget.day.excludedRecordIds.contains(mark.recordId);
    }
  }

  /// El control de activacion exige permiso de gestion; el servidor vuelve a
  /// validarlo. Sin contexto de sesion disponible el control se oculta.
  bool get _canEdit {
    if (widget.readOnly) return false;
    UserSession? session;
    try {
      session = context.read<AppSessionCubit>().state.userSession;
    } catch (_) {
      try {
        session = sl<AppSessionCubit>().state.userSession;
      } catch (_) {
        session = null;
      }
    }
    return hasPermission(session, Permissions.attendanceManage);
  }

  Future<void> _toggle(AttendanceMark mark) async {
    if (_pending.contains(mark.recordId)) return;
    final next = !(_active[mark.recordId] ?? true);
    setState(() {
      _pending.add(mark.recordId);
      _active[mark.recordId] = next;
      _error = null;
    });
    final result = await sl<AttendanceRepository>()
        .setRecordActivation(mark.recordId, next);
    if (!mounted) return;
    final ok = result.when(ok: (_) => true, err: (_) => false);
    if (!ok) {
      setState(() {
        _active[mark.recordId] = !next;
        _error = 'No se pudo guardar el cambio de la marcación.';
      });
      return;
    }
    setState(() => _pending.remove(mark.recordId));
    // Recalcula el informe sin perder el contexto de la pantalla.
    await widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final marks = widget.day.records.toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return AlertDialog(
      title: Text(
          'Marcaciones · ${DateFormat('yyyy-MM-dd').format(widget.day.date)}'),
      scrollable: true,
      content: SizedBox(
        width: 380,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Puede desactivar una marcación que no corresponde al funcionario. '
              'La marcación se conserva y puede volver a activarse.',
              style: TextStyle(color: UiColors.textSecondary, fontSize: 12),
            ),
            const SizedBox(height: 12),
            if (marks.isEmpty)
              const Text('No hay marcaciones para este día.')
            else
              for (var index = 0; index < marks.length; index++)
                _MarkRow(
                  index: index,
                  mark: marks[index],
                  active: _active[marks[index].recordId] ?? true,
                  pending: _pending.contains(marks[index].recordId),
                  canEdit: _canEdit,
                  onToggle: () => _toggle(marks[index]),
                ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!,
                  style: const TextStyle(color: UiColors.danger, fontSize: 12)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cerrar'),
        ),
      ],
    );
  }
}

class _MarkRow extends StatelessWidget {
  const _MarkRow({
    required this.index,
    required this.mark,
    required this.active,
    required this.pending,
    required this.canEdit,
    required this.onToggle,
  });

  final int index;
  final AttendanceMark mark;
  final bool active;
  final bool pending;
  final bool canEdit;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Marcación ${index + 1}: ${DateFormat('HH:mm:ss').format(mark.timestamp)}',
              style: TextStyle(
                color: active ? null : UiColors.textMuted,
                decoration: active ? null : TextDecoration.lineThrough,
              ),
            ),
          ),
          if (pending)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else if (canEdit)
            Tooltip(
              message: active ? 'Desactivar marcación' : 'Activar marcación',
              child: Switch.adaptive(
                value: active,
                onChanged: (_) => onToggle(),
              ),
            )
          else
            Text(active ? 'Activa' : 'Inactiva',
                style: TextStyle(
                    fontSize: 12,
                    color: active ? UiColors.success : UiColors.textMuted)),
        ],
      ),
    );
  }
}
