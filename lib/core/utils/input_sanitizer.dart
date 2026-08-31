/// Normalizes user input before validation or persistence.
class InputSanitizer {
  InputSanitizer._();

  static final _htmlTag = RegExp(r'<[^>]*>', multiLine: true);
  static final _controlChars = RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]');
  static final _multiSpace = RegExp(r'\s+');

  static String trim(String? value) => value?.trim() ?? '';

  /// Trim and lowercase — emails are compared case-insensitively.
  static String normalizeEmail(String? value) => trim(value).toLowerCase();

  static String stripHtml(String value) => value.replaceAll(_htmlTag, '');

  static String stripControlChars(String value) =>
      value.replaceAll(_controlChars, '');

  static String escapeHtml(String value) {
    return value
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#x27;');
  }

  /// Trim, drop HTML, and strip control characters. Use for free-text fields.
  static String sanitizeText(String? value) {
    return stripControlChars(stripHtml(trim(value)));
  }

  /// Same as [sanitizeText], then collapse internal whitespace for names.
  static String sanitizeName(String? value) {
    return sanitizeText(value).replaceAll(_multiSpace, ' ');
  }

  static bool looksUnsafe(String? value) {
    if (value == null || value.isEmpty) return false;
    final lower = value.toLowerCase();
    return value.contains('\u0000') ||
        lower.contains('<script') ||
        lower.contains('javascript:') ||
        lower.contains('onerror=') ||
        lower.contains('onload=');
  }
}
