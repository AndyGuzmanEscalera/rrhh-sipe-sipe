import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';
import 'institutional_date_format.dart';

/// Selector compacto de hora (24 h, HH:mm).
Future<String?> showInstitutionalTimePicker({
  required BuildContext context,
  required String initialValue,
  String title = 'Hora',
}) async {
  final parsed = parseTimeParts(initialValue);
  var hour = parsed?.hour ?? 8;
  var minute = parsed?.minute ?? 0;
  final controller =
      TextEditingController(text: formatInstitutionalTime(hour, minute));

  return showDialog<String>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: Text(title, style: const TextStyle(fontSize: 16)),
        content: SizedBox(
          width: 280,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                keyboardType: TextInputType.datetime,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9:]')),
                ],
                decoration: const InputDecoration(
                  labelText: 'HH:mm',
                  isDense: true,
                  hintText: '08:30',
                ),
                onChanged: (value) {
                  final parts = parseTimeParts(value);
                  if (parts != null) {
                    hour = parts.hour;
                    minute = parts.minute;
                  }
                },
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 16,
                runSpacing: 4,
                children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    _SpinButton(
                      icon: Icons.remove,
                      onPressed: () {
                        hour = (hour - 1 + 24) % 24;
                        controller.text = formatInstitutionalTime(hour, minute);
                      },
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: ValueListenableBuilder(
                        valueListenable: controller,
                        builder: (context, value, _) => Text(value.text,
                            style: const TextStyle(
                                fontSize: 22, fontWeight: FontWeight.w700)),
                      ),
                    ),
                    _SpinButton(
                      icon: Icons.add,
                      onPressed: () {
                        hour = (hour + 1) % 24;
                        controller.text = formatInstitutionalTime(hour, minute);
                      },
                    ),
                  ]),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    _SpinButton(
                      icon: Icons.remove,
                      onPressed: () {
                        minute = (minute - 5 + 60) % 60;
                        controller.text = formatInstitutionalTime(hour, minute);
                      },
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text('min',
                          style: TextStyle(color: UiColors.textSecondary)),
                    ),
                    _SpinButton(
                      icon: Icons.add,
                      onPressed: () {
                        minute = (minute + 5) % 60;
                        controller.text = formatInstitutionalTime(hour, minute);
                      },
                    ),
                  ]),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: UiColors.primary),
            onPressed: () {
              final value = controller.text.trim();
              if (parseTimeParts(value) == null) {
                ScaffoldMessenger.maybeOf(dialogContext)?.showSnackBar(
                  const SnackBar(content: Text('Hora inválida. Use HH:mm.')),
                );
                return;
              }
              Navigator.pop(dialogContext, value);
            },
            child: const Text('Aplicar'),
          ),
        ],
      );
    },
  );
}

class _SpinButton extends StatelessWidget {
  const _SpinButton({required this.icon, required this.onPressed});
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        constraints: const BoxConstraints.tightFor(width: 36, height: 40),
        padding: EdgeInsets.zero,
        icon: Icon(icon, size: 18),
        onPressed: onPressed,
      );
}
