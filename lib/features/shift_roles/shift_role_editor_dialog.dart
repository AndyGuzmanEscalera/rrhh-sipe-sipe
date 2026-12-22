import 'package:flutter/material.dart';

import 'shift_role_editor_page.dart';

/// Diálogo amplio para crear o editar un rol de turno (todo el flujo en una sola ventana).
Future<bool?> showShiftRoleEditorDialog(
  BuildContext context, {
  String? campaignId,
  bool amendPublished = false,
}) {
  final media = MediaQuery.sizeOf(context);
  final width = media.width > 1240 ? 1200.0 : (media.width - 32).clamp(320.0, 1200.0);
  final height = (media.height * 0.92).clamp(480.0, media.height);

  return showDialog<bool>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: false,
    builder: (dialogContext) => Dialog(
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: SizedBox(
        width: width,
        height: height,
        child: ShiftRoleEditorPage(
          campaignId: campaignId,
          embeddedInDialog: true,
          amendPublished: amendPublished,
        ),
      ),
    ),
  );
}