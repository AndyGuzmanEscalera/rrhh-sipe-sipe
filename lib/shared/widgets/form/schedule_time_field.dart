import 'package:flutter/material.dart';

class ScheduleTimeField extends StatelessWidget {
  const ScheduleTimeField({
    required this.controller,
    required this.label,
    this.validator,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final FormFieldValidator<String>? validator;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        readOnly: true,
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          hintText: 'HH:mm',
          isDense: true,
          border: const OutlineInputBorder(),
          suffixIcon: const Icon(Icons.schedule_outlined, size: 18),
        ),
        onTap: () async {
          final parts = controller.text.split(':');
          final initial = parts.length == 2
              ? TimeOfDay(
                  hour: int.parse(parts.first), minute: int.parse(parts.last))
              : const TimeOfDay(hour: 0, minute: 0);
          final picked = await showTimePicker(
            context: context,
            initialTime: initial,
            builder: (context, child) => MediaQuery(
              data:
                  MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
              child: child!,
            ),
          );
          if (picked == null || !context.mounted) return;
          controller.text = '${picked.hour.toString().padLeft(2, '0')}:'
              '${picked.minute.toString().padLeft(2, '0')}';
        },
      );
}
