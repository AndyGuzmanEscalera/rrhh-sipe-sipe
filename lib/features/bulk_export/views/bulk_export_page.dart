import 'package:rrhh_sipe_sipe/shared/widgets/searchable_list_toolbar.dart';
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/auth/permission_guard.dart';
import 'package:rrhh_sipe_sipe/core/auth/permissions.dart';
import 'package:rrhh_sipe_sipe/core/platform/file_download_service.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';
import 'package:rrhh_sipe_sipe/features/app/cubit/app_session_cubit.dart';
import 'package:rrhh_sipe_sipe/core/datetime/institutional_clock.dart';
import 'package:rrhh_sipe_sipe/features/bulk_export/bulk_export_labels.dart';
import 'package:rrhh_sipe_sipe/features/bulk_export/cubit/bulk_export_cubit.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/pickers/institutional_date_fields.dart';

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
  String _query = '';
  String? _status;
  String _outputFormat = 'pdf';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final month = InstitutionalClock.currentMonth();
      final cubit = context.read<BulkExportCubit>();
      cubit.setRange(
        from: month.start,
        to: month.end,
      );
      cubit.loadHistory();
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
        final from = state.dateFrom;
        final to = state.dateTo;
        final date = DateFormat('dd/MM/yyyy');
        final history = state.history
            .where((job) =>
                (_status == null || job.status == _status) &&
                matchesListSearch(_query, [
                  date.format(job.dateFrom),
                  date.format(job.dateTo),
                  job.contractFilters.isEmpty
                      ? 'Todos'
                      : job.contractFilters.join(' '),
                  bulkExportStatusLabel(job.status),
                ]))
            .toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Exportación masiva',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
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
                  if (from != null && to != null)
                    InstitutionalDateRangeField(
                      start: from,
                      end: to,
                      label: null,
                      onChanged: (range) =>
                          cubit.setRange(from: range.start, to: range.end),
                    )
                  else
                    const Text('Seleccione un periodo.'),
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
                          selected: state.contractFilters.contains(entry.key),
                          onSelected: (_) => cubit.toggleContract(entry.key),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    value: _outputFormat,
                    decoration: const InputDecoration(labelText: 'Formato'),
                    items: const [
                      DropdownMenuItem(
                          value: 'pdf', child: Text('PDF consolidado')),
                      DropdownMenuItem(
                          value: 'zip',
                          child: Text('ZIP con PDF individuales')),
                    ],
                    onChanged: state.loading
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() => _outputFormat = value);
                            }
                          },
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
                          onPressed: state.loading
                              ? null
                              : () =>
                                  cubit.startJob(outputFormat: _outputFormat),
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
            const SizedBox(height: 16),
            const Text('Historial de exportaciones'),
            const SizedBox(height: 8),
            InstitutionalDateRangeField(
                start: cubit.historyPeriod.start,
                end: cubit.historyPeriod.end,
                onChanged: cubit.setHistoryPeriod),
            const SizedBox(height: 8),
            SearchableListToolbar(
                label: 'Periodo, contrato o estado',
                query: _query,
                onChanged: (value) => setState(() => _query = value),
                onRefresh: cubit.loadHistory,
                loading: state.historyLoading,
                count: history.length),
            Wrap(spacing: 8, children: [
              for (final status in [
                'pending',
                'processing',
                'completed',
                'failed',
                'expired'
              ])
                FilterChip(
                    label: Text(bulkExportStatusLabel(status)),
                    selected: _status == status,
                    onSelected: (value) =>
                        setState(() => _status = value ? status : null)),
            ]),
            if (state.historyLoading) const LinearProgressIndicator(),
            if (state.historyError.isNotEmpty) Text(state.historyError),
            if (!state.historyLoading &&
                state.historyError.isEmpty &&
                state.history.isEmpty)
              const Text('Aún no hay exportaciones solicitadas.'),
            for (final job in history) ...[
              const SizedBox(height: 8),
              _JobCard(
                job: job,
                onDownload: state.loading
                    ? null
                    : () async {
                        final bytes = await cubit.download(job);
                        if (bytes == null || !context.mounted) return;
                        await const PlatformFileDownloadService().downloadBytes(
                          filename: job.filename ?? 'asistencia_${job.id}.zip',
                          bytes: bytes,
                          mimeType: job.outputFormat == 'pdf'
                              ? 'application/pdf'
                              : 'application/zip',
                        );
                      },
              ),
            ],
          ],
        );
      },
    );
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
            Text(
                '${_contractOptions[row.contractType] ?? row.contractType}: ${row.count}'),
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
    final day = DateFormat('dd/MM/yyyy');
    final timestamp = DateFormat('dd/MM/yyyy HH:mm');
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
          Text(
            'Estado: ${bulkExportStatusLabel(job.status)}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          if (job.createdAt != null)
            Text('Solicitud: ${timestamp.format(job.createdAt!.toLocal())}'),
          Text(
              'Periodo: ${day.format(job.dateFrom)} al ${day.format(job.dateTo)}'),
          Text(
              'Contratos: ${job.contractFilters.isEmpty ? 'Todos' : job.contractFilters.map((value) => _contractOptions[value] ?? value).join(', ')}'),
          Text('Funcionarios: ${job.totalEmployees}'),
          if (job.expiresAt != null)
            Text('Expiración: ${timestamp.format(job.expiresAt!.toLocal())}'),
          const SizedBox(height: 8),
          Text(
            'Procesados: ${job.processedCount} · Generados: ${job.generatedCount} · '
            'Omitidos: ${job.skippedCount} · Errores: ${job.errorCount}',
            style: const TextStyle(fontSize: 12, color: UiColors.textSecondary),
          ),
          if (job.status == 'failed') ...[
            const SizedBox(height: 6),
            const Text(
                'No se pudo generar el ZIP. Intente iniciar una nueva exportación.',
                style: TextStyle(color: UiColors.danger, fontSize: 12)),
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
