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
  const MarkReviewDialog({required this.day, required this.save, super.key});

  final ServerAttendanceDay day;
  final Future<Result<void, Failure>> Function(Map<String, String>, String)
      save;

  @override
  State<MarkReviewDialog> createState() => _MarkReviewDialogState();
}

class _MarkReviewDialogState extends State<MarkReviewDialog> {
  late final _decisions = Map<String, String>.of(widget.day.manualDecisions);
  final _form = GlobalKey<FormState>();
  String _reason = '';
  String? _error;
  bool _saving = false;

  Future<void> _save({bool reset = false}) async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final result =
        await widget.save(reset ? {} : Map.of(_decisions), _reason.trim());
    if (!mounted) return;
    result.when(
      ok: (_) => Navigator.pop(context, true),
      err: (failure) => setState(() {
        _error = failure.message;
        _saving = false;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final day = widget.day;
    final labels = {
      'morning_entry': 'Entrada 1',
      'morning_exit': 'Salida 1',
      'afternoon_entry': 'Entrada 2',
      'final_exit': day.eventKinds.length > 2 ? 'Salida 2' : 'Salida 1',
    };
    final options = {
      'automatic': 'Automática',
      'active': 'Activar',
      'inactive': 'Desactivar',
      for (final kind in day.eventKinds)
        if (labels.containsKey(kind)) kind: labels[kind]!,
    };
    return AlertDialog(
      title: Text(
          'Revisar marcaciones · ${DateFormat('dd/MM/yyyy').format(day.date)}'),
      scrollable: true,
      content: SizedBox(
        width: 440,
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final mark in day.records)
                DropdownButtonFormField<String>(
                  value: options.containsKey(_decisions[mark.recordId])
                      ? _decisions[mark.recordId]
                      : 'automatic',
                  decoration: InputDecoration(
                    labelText:
                        DateFormat('dd/MM HH:mm:ss').format(mark.timestamp),
                  ),
                  isExpanded: true,
                  items: [
                    for (final option in options.entries)
                      DropdownMenuItem(
                          value: option.key,
                          child: Text(option.key == 'automatic' &&
                                  day.excludedRecordIds.contains(mark.recordId)
                              ? 'Automática (inactiva en la consulta)'
                              : option.value)),
                  ],
                  onChanged: _saving
                      ? null
                      : (value) => setState(() {
                            if (value == null || value == 'automatic') {
                              _decisions.remove(mark.recordId);
                            } else {
                              _decisions[mark.recordId] = value;
                            }
                          }),
                ),
              const SizedBox(height: 12),
              TextFormField(
                decoration:
                    const InputDecoration(labelText: 'Motivo de la corrección'),
                enabled: !_saving,
                maxLength: 300,
                onChanged: (value) => _reason = value,
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Ingrese un motivo.'
                    : null,
              ),
              if (_error != null)
                Text(_error!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Cancelar')),
        TextButton(
            onPressed: _saving || day.manualDecisions.isEmpty
                ? null
                : () => _save(reset: true),
            child: const Text('Restablecer automática')),
        FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Guardando…' : 'Guardar')),
      ],
    );
  }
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
