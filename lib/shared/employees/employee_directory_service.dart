import 'package:rrhh_repository/rrhh_repository.dart';

import 'employee_directory_catalog.dart';
import 'employee_search_normalize.dart';

/// Catálogo compartido en sesión (memoria). Sin persistencia en navegador.
class EmployeeDirectoryService {
  final EmployeeDirectoryCatalog catalog = EmployeeDirectoryCatalog();
  Future<void>? _inFlight;
  String? _sessionKey;

  void bindSession(String? sessionKey) {
    if (sessionKey == _sessionKey) return;
    reset();
    _sessionKey = sessionKey;
  }

  void reset() {
    _inFlight = null;
    _sessionKey = null;
    catalog.clear();
  }

  Future<void> ensureLoaded(AttendanceRepository repository) async {
    if (catalog.ready) return;
    if (_inFlight != null) {
      await _inFlight;
      return;
    }
    final load = catalog.load(repository);
    _inFlight = load;
    try {
      await load;
    } finally {
      if (identical(_inFlight, load)) _inFlight = null;
    }
  }

  Future<void> refresh(AttendanceRepository repository) =>
      catalog.load(repository, force: true);

  /// Incluye funcionarios inactivos u omitidos necesarios para edición.
  List<EmployeeAdmin> itemsIncluding(Iterable<EmployeeAdmin> extras) {
    final byId = {for (final row in catalog.items) row.id: row};
    for (final extra in extras) {
      byId.putIfAbsent(extra.id, () => extra);
    }
    final merged = byId.values.toList();
    merged.sort(
      (a, b) => normalizeEmployeeSearchText(a.fullName)
          .compareTo(normalizeEmployeeSearchText(b.fullName)),
    );
    return merged;
  }
}
