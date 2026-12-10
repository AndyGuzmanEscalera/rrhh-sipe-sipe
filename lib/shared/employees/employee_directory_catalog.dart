import 'package:flutter/foundation.dart';
import 'package:rrhh_repository/rrhh_repository.dart';

import 'employee_directory_loader.dart';

/// Catálogo en memoria durante la permanencia en un módulo (no persistente).
class EmployeeDirectoryCatalog extends ChangeNotifier {
  List<EmployeeAdmin> items = const [];
  bool loading = false;
  String error = '';

  bool get ready => items.isNotEmpty && error.isEmpty;

  void clear() {
    items = const [];
    loading = false;
    error = '';
    notifyListeners();
  }

  Future<void> load(AttendanceRepository repository, {bool force = false}) async {
    if (loading) return;
    if (!force && items.isNotEmpty) return;
    loading = true;
    error = '';
    notifyListeners();
    final result = await loadActiveEmployeeDirectory(repository);
    result.when(
      ok: (value) {
        items = value;
        error = '';
      },
      err: (failure) {
        items = const [];
        error = failure.message;
      },
    );
    loading = false;
    notifyListeners();
  }
}