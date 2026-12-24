class SanitizePrompt {
  const SanitizePrompt();

  static const String maskedPlaceholder = '[DATA_DISENSOR]';

  static final RegExp _googleApiKeyRegex = RegExp(r'AIza[0-9A-Za-z_\-]{12,}');
  static final RegExp _bearerRegex = RegExp(
    r'Bearer\s+[A-Za-z0-9\-._~+/]+=*',
    caseSensitive: false,
  );
  static final RegExp _emailRegex = RegExp(
    r'[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}',
  );
  static final RegExp _nikRegex = RegExp(r'(?<!\d)\d{16}(?!\d)');
  static final RegExp _phoneRegex = RegExp(
    r'(?<!\d)(?:\+62|62|0)[\s\-]?8[1-9](?:[\s\-]?\d){6,11}(?!\d)',
  );

  ({String sanitized, bool hasSensitiveData}) call(String input) {
    var result = input.trim();
    var masked = false;

    for (final pattern in [
      _googleApiKeyRegex,
      _bearerRegex,
      _emailRegex,
      _nikRegex,
      _phoneRegex,
    ]) {
      if (pattern.hasMatch(result)) {
        masked = true;
        result = result.replaceAll(pattern, maskedPlaceholder);
      }
    }

    return (sanitized: result, hasSensitiveData: masked);
  }
}
