import 'package:flutter/foundation.dart';
import 'package:rrhh_repository/rrhh_repository.dart';

import 'employee_directory_loader.dart';

/// Catálogo en memoria durante la permanencia en un módulo (no persistente).
class EmployeeDirectoryCatalog extends ChangeNotifier {
  List<EmployeeAdmin> items = const [];
  bool loading = false;
  String error = '';

  bool _loaded = false;
  int _generation = 0;

  bool get ready => _loaded && error.isEmpty;

  void clear() {
    _generation++;
    _loaded = false;
    items = const [];
    loading = false;
    error = '';
    notifyListeners();
  }

  Future<void> load(AttendanceRepository repository,
      {bool force = false}) async {
    if (loading) return;
    if (!force && ready) return;
    final generation = _generation;
    loading = true;
    error = '';
    notifyListeners();
    final result = await loadActiveEmployeeDirectory(repository);
    if (generation != _generation) return;
    result.when(
      ok: (value) {
        items = value;
        _loaded = true;
        error = '';
      },
      err: (failure) {
        items = const [];
        _loaded = false;
        error = failure.message;
      },
    );
    loading = false;
    notifyListeners();
  }
}
