import 'package:flutter/material.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';

class BiometricServerRejectionsDialog extends StatelessWidget {
  const BiometricServerRejectionsDialog({required this.rows, super.key});
  final List<BiometricRejectedRow> rows;

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Rechazados en servidor (${rows.length})'),
        content: SizedBox(
          width: 760,
          height: MediaQuery.sizeOf(context).height * .6,
          child: ListView.separated(
            itemCount: rows.length,
            separatorBuilder: (_, __) => const Divider(),
            itemBuilder: (_, index) {
              final row = rows[index];
              final line = row.lineNumber;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line == null
                          ? row.reason
                          : 'Línea $line: ${row.reason}',
                      style: const TextStyle(
                        color: UiColors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (row.userId != null && row.userId!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text('CI/usuario: ${row.userId}'),
                    ],
                    if (row.rawLine != null && row.rawLine!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      SelectableText(
                        row.rawLine!,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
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