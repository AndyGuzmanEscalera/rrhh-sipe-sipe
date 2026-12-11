import 'package:failures/failures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/features/bulk_export/cubit/bulk_export_cubit.dart';

BulkExportJob job(String id, String status) => BulkExportJob.fromJson({
      'id': id,
      'status': status,
      'date_from': '2026-02-01',
      'date_to': '2026-02-28',
      'created_at': DateTime.now().toUtc().toIso8601String(),
      'contract_filters': ['planta'],
    });

class _Repository extends Fake implements AttendanceRepository {
  final offsets = <int>[];
  final statusCalls = <String>[];

  @override
  Future<Result<List<BulkExportJob>, Failure>> bulkExportHistory({
    required int offset,
    required int limit,
  }) async {
    offsets.add(offset);
    return Ok(offset == 0
        ? [
            job('activo', 'pending'),
            for (var i = 1; i < limit; i++) job('$i', 'completed')
          ]
        : [job('último', 'completed')]);
  }

  @override
  Future<Result<BulkExportJob, Failure>> bulkExportStatus(String jobId) async {
    statusCalls.add(jobId);
    return Ok(job(jobId, 'completed'));
  }
}

void main() {
  testWidgets(
      'el historial conserva las páginas al actualizar un trabajo activo',
      (tester) async {
    final repository = _Repository();
    final cubit = BulkExportCubit(repository);
    addTearDown(cubit.close);
    await cubit.loadHistory();
    expect(repository.offsets, [0, 100]);
    expect(cubit.state.history, hasLength(101));

    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
    expect(repository.statusCalls, ['activo']);
    expect(repository.offsets, [0, 100]);
    expect(cubit.state.history.first.status, 'completed');
    expect(cubit.state.history.last.id, 'último');
    expect(cubit.state.history, hasLength(101));
  });
}
