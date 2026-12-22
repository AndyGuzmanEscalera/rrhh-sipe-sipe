import 'package:flutter/material.dart';
import 'package:rrhh_sipe_sipe/core/l10n/rrhh_format.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';

class ShiftRoleStatusChip extends StatelessWidget {
  const ShiftRoleStatusChip({super.key, required this.statusCode});

  final String? statusCode;

  @override
  Widget build(BuildContext context) {
    final code = statusCode ?? '';
    final label = RrhhFormat.estadoRolTurno(code);
    final (bg, fg) = switch (code) {
      'published' => (UiColors.success.withOpacity(0.15), UiColors.success),
      'cancelled' => (UiColors.textMuted.withOpacity(0.2), UiColors.textSecondary),
      _ => (Theme.of(context).colorScheme.surfaceContainerHighest, UiColors.textSecondary),
    };
    return Chip(
      label: Text('Estado: $label', style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
      backgroundColor: bg,
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
    );
  }
}