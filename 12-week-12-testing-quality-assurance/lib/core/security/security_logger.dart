import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

final RegExp _googleApiKeyRegex = RegExp(r'AIza[0-9A-Za-z_\-]{12,}');
final RegExp _bearerRegex = RegExp(
  r'Bearer\s+[A-Za-z0-9\-._~+/]+=*',
  caseSensitive: false,
);
final RegExp _emailRegex = RegExp(
  r'[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}',
);
final RegExp _nikRegex = RegExp(r'(?<!\d)\d{16}(?!\d)');
final RegExp _phoneRegex = RegExp(
  r'(?<!\d)(?:\+62|62|0)[\s\-]?8[1-9](?:[\s\-]?\d){6,11}(?!\d)',
);

String redactSensitiveText(String input) {
  var result = input;
  for (final pattern in [
    _googleApiKeyRegex,
    _bearerRegex,
    _emailRegex,
    _nikRegex,
    _phoneRegex,
  ]) {
    result = result.replaceAll(pattern, '[REDACTED]');
  }
  return result;
}

void logDebugRedacted(String message, {String name = 'app.security'}) {
  if (kDebugMode) {
    developer.log(redactSensitiveText(message), name: name);
  }
}
