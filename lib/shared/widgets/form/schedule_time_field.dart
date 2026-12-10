import 'package:flutter/material.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/pickers/institutional_time_picker.dart';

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
          final picked = await showInstitutionalTimePicker(
            context: context,
            initialValue: controller.text,
            title: label,
          );
          if (picked == null || !context.mounted) return;
          controller.text = picked;
        },
      );
}
