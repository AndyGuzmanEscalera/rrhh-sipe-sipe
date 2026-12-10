import 'package:flutter/material.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';

/// Popover en escritorio y diálogo centrado en pantallas pequeñas.
Future<T?> showInstitutionalPickerShell<T>({
  required BuildContext context,
  required GlobalKey anchorKey,
  required Widget Function(BuildContext dialogContext, VoidCallback onClose) builder,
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
    const estimatedHeight = 480.0;
    if (top + estimatedHeight > screen.height - 12) {
      top = (origin.dy - estimatedHeight - 6).clamp(8.0, screen.height);
    }
  }

  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Selector',
    barrierColor: Colors.black26,
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (dialogContext, _, __) {
      final panel = builder(dialogContext, () => Navigator.pop(dialogContext));
      final material = Material(
        elevation: 10,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: UiColors.border),
        ),
        child: SizedBox(width: width, child: panel),
      );
      if (compact) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
            child: material,
          ),
        );
      }
      return Stack(
        children: [Positioned(left: left, top: top, width: width, child: material)],
      );
    },
  );
}