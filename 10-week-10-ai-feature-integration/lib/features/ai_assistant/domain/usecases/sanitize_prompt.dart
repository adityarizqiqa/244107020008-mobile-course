/// Pure domain use case that masks sensitive PII before sending prompts to AI.
class SanitizePrompt {
  const SanitizePrompt();

  static const String maskedPlaceholder = '[DATA_DISENSOR]';

  static final RegExp _emailRegex = RegExp(
    r'[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}',
  );

  // Matches 16-digit Indonesian NIK numbers bounded by non-digits.
  static final RegExp _nikRegex = RegExp(r'(?<!\d)\d{16}(?!\d)');

  // Matches Indonesian mobile/phone numbers starting with 08, +62, or 62.
  static final RegExp _phoneRegex = RegExp(
    r'(?<!\d)(?:\+62|62|0)[\s\-]?8[1-9](?:[\s\-]?\d){6,11}(?!\d)',
  );

  /// Masks NIK, phone numbers, and email addresses in [input].
  ({String sanitized, bool hasSensitiveData}) call(String input) {
    var result = input.trim();
    var masked = false;

    for (final pattern in [_emailRegex, _nikRegex, _phoneRegex]) {
      if (pattern.hasMatch(result)) {
        masked = true;
        result = result.replaceAll(pattern, maskedPlaceholder);
      }
    }

    return (sanitized: result, hasSensitiveData: masked);
  }
}
