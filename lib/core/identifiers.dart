/// C.I. e identificadores biométricos como texto (solo trim en extremos).
String normalizeInstitutionalIdentifier(String? value) => (value ?? '').trim();

bool isValidInstitutionalIdentifier(String? value) =>
    normalizeInstitutionalIdentifier(value).isNotEmpty;