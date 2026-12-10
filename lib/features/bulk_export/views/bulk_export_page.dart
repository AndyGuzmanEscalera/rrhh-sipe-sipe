import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/auth/permission_guard.dart';
import 'package:rrhh_sipe_sipe/core/auth/permissions.dart';
import 'package:rrhh_sipe_sipe/core/platform/file_download_service.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';
import 'package:rrhh_sipe_sipe/features/app/cubit/app_session_cubit.dart';
import 'package:rrhh_sipe_sipe/features/bulk_export/cubit/bulk_export_cubit.dart';

const _contractOptions = {
  'planta': 'Planta',
  'consultor': 'Consultor',
  'eventual': 'Eventual',
};

class BulkExportPage extends StatelessWidget {
  const BulkExportPage({super.key});

  @override
  Widget build(BuildContext context) => const PermissionGuard(
        permission: Permissions.attendanceRead,
        child: _BulkExportForm(),
      );
}

class _BulkExportForm extends StatefulWidget {
  const _BulkExportForm();

  @override
  State<_BulkExportForm> createState() => _BulkExportFormState();
}

class _BulkExportFormState extends State<_BulkExportForm> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final now = DateTime.now();
      context.read<BulkExportCubit>().setRange(
            from: DateTime(now.year, now.month, 1),
            to: DateTime(now.year, now.month, now.day),
          );
    });
  }

  @override
  Widget build(BuildContext context) {
    final canManage = hasPermission(
        context.watch<AppSessionCubit>().state.userSession,
        Permissions.attendanceManage);
    return BlocConsumer<BulkExportCubit, BulkExportState>(
      listener: (context, state) {
        if (state.error.isNotEmpty) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(
              content: Text(state.error),
              backgroundColor: UiColors.danger,
            ));
        } else if (state.notice.isNotEmpty) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(state.notice)));
          context.read<BulkExportCubit>().clearNotice();
        }
      },
      builder: (context, state) {
        final cubit = context.read<BulkExportCubit>();
        final fmt = DateFormat('dd/MM/yyyy');
        final from = state.dateFrom;
        final to = state.dateTo;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Exportación masiva',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Genere informes PDF de asistencia por contrato en un archivo ZIP.',
              style: TextStyle(color: UiColors.textSecondary),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: UiColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: UiColors.borderLight),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Desde'),
                          subtitle: Text(from == null ? '—' : fmt.format(from)),
                          onTap: () => _pickDate(context, cubit, true),
                        ),
                      ),
                      Expanded(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Hasta'),
                          subtitle: Text(to == null ? '—' : fmt.format(to)),
                          onTap: () => _pickDate(context, cubit, false),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text('Contratos',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final entry in _contractOptions.entries)
                        FilterChip(
                          label: Text(entry.value),
                          selected:
                              state.contractFilters.contains(entry.key),
                          onSelected: (_) =>
                              cubit.toggleContract(entry.key),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      OutlinedButton.icon(
                        onPressed: state.loading ? null : cubit.preview,
                        icon: const Icon(Icons.analytics_outlined, size: 18),
                        label: const Text('Vista previa'),
                      ),
                      if (canManage)
                        FilledButton.icon(
                          onPressed: state.loading ? null : cubit.startJob,
                          icon: const Icon(Icons.play_arrow_rounded, size: 18),
                          label: const Text('Iniciar exportación'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (state.preview != null) ...[
              const SizedBox(height: 14),
              _PreviewCard(preview: state.preview!),
            ],
            if (state.job != null) ...[
              const SizedBox(height: 14),
              _JobCard(
                job: state.job!,
                onDownload: canManage
                    ? () async {
                        final bytes = await cubit.download();
                        if (bytes == null || !context.mounted) return;
                        await const PlatformFileDownloadService().downloadBytes(
                          filename:
                              'asistencia_${state.job!.id.substring(0, 8)}.zip',
                          bytes: bytes,
                          mimeType: 'application/zip',
                        );
                      }
                    : null,
              ),
            ],
          ],
        );
      },
    );
  }

  Future<void> _pickDate(
      BuildContext context, BulkExportCubit cubit, bool start) async {
    final state = cubit.state;
    final initial = start ? state.dateFrom : state.dateTo;
    final value = await showDatePicker(
      context: context,
      initialDate: initial ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (value == null) return;
    final from = start ? value : (state.dateFrom ?? value);
    final to = start ? (state.dateTo ?? value) : value;
    cubit.setRange(from: from, to: to);
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.preview});
  final BulkExportPreview preview;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: UiColors.primarySoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Vista previa: ${preview.totalEmployees} funcionarios',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          for (final row in preview.contracts)
            Text('${_contractOptions[row.contractType] ?? row.contractType}: ${row.count}'),
        ],
      ),
    );
  }
}

class _JobCard extends StatelessWidget {
  const _JobCard({required this.job, required this.onDownload});
  final BulkExportJob job;
  final VoidCallback? onDownload;

  @override
  Widget build(BuildContext context) {
    final progress = job.totalEmployees == 0
        ? null
        : job.processedCount / job.totalEmployees;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: UiColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: UiColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Estado: ${job.status}',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (progress != null)
            LinearProgressIndicator(
              value: job.isCompleted ? 1 : progress.clamp(0.0, 1.0),
              color: UiColors.primary,
            ),
          const SizedBox(height: 8),
          Text(
            'Procesados: ${job.processedCount} · Generados: ${job.generatedCount} · '
            'Omitidos: ${job.skippedCount} · Errores: ${job.errorCount}',
            style: const TextStyle(fontSize: 12, color: UiColors.textSecondary),
          ),
          if (job.errorMessage?.isNotEmpty == true) ...[
            const SizedBox(height: 6),
            Text(job.errorMessage!,
                style: const TextStyle(color: UiColors.danger, fontSize: 12)),
          ],
          if (job.isCompleted && onDownload != null) ...[
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: onDownload,
              icon: const Icon(Icons.download_outlined, size: 18),
              label: const Text('Descargar ZIP'),
            ),
          ],
        ],
      ),
    );
  }
}