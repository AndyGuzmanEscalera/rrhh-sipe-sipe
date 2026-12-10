import 'package:rrhh_repository/rrhh_repository.dart';

/// Normaliza texto para búsqueda local (minúsculas, sin tildes).
String normalizeEmployeeSearchText(String input) {
  var text = input.trim().toLowerCase();
  const replacements = {
    'á': 'a',
    'à': 'a',
    'ä': 'a',
    'â': 'a',
    'ã': 'a',
    'é': 'e',
    'è': 'e',
    'ë': 'e',
    'ê': 'e',
    'í': 'i',
    'ì': 'i',
    'ï': 'i',
    'î': 'i',
    'ó': 'o',
    'ò': 'o',
    'ö': 'o',
    'ô': 'o',
    'õ': 'o',
    'ú': 'u',
    'ù': 'u',
    'ü': 'u',
    'û': 'u',
    'ñ': 'n',
  };
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    final char = String.fromCharCode(rune);
    buffer.write(replacements[char] ?? char);
  }
  return buffer.toString();
}

bool employeeMatchesSearch(EmployeeAdmin employee, String query) {
  final normalized = normalizeEmployeeSearchText(query);
  if (normalized.isEmpty) return true;
  final tokens = normalized.split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
  final haystack = normalizeEmployeeSearchText(
    '${employee.firstName} ${employee.lastName} ${employee.fullName} '
    '${employee.documentNumber ?? ''} ${employee.positionName ?? ''}',
  );
  for (final token in tokens) {
    if (!haystack.contains(token)) return false;
  }
  return true;
}

List<EmployeeAdmin> filterAndSortEmployees(
  List<EmployeeAdmin> source,
  String query,
) {
  final filtered = source.where((e) => employeeMatchesSearch(e, query)).toList();
  filtered.sort(
    (a, b) => normalizeEmployeeSearchText(a.fullName)
        .compareTo(normalizeEmployeeSearchText(b.fullName)),
  );
  return filtered;
}