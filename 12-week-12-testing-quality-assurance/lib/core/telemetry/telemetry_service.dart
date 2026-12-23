import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Compile-time flag to expose isolated beta telemetry test controls.
const bool kEnableTelemetryTest = bool.fromEnvironment('ENABLE_TELEMETRY_TEST');

/// Abstraction for non-PII analytics and crash reporting so tests stay isolated.
abstract interface class TelemetryService {
  Future<void> logEvent(String name, {Map<String, Object>? parameters});

  Future<void> recordNonFatalError(
    Object error,
    StackTrace stack, {
    String? reason,
  });

  void triggerTestCrash();
}

/// Production implementation backed by Firebase Analytics and Crashlytics.
class FirebaseTelemetryService implements TelemetryService {
  const FirebaseTelemetryService();

  bool get _isInitialized => Firebase.apps.isNotEmpty;

  @override
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {
    if (!_isInitialized) return;
    await FirebaseAnalytics.instance.logEvent(
      name: name,
      parameters: parameters,
    );
  }

  @override
  Future<void> recordNonFatalError(
    Object error,
    StackTrace stack, {
    String? reason,
  }) async {
    if (!_isInitialized) return;
    await FirebaseCrashlytics.instance.recordError(
      error,
      stack,
      reason: reason,
      fatal: false,
    );
  }

  @override
  void triggerTestCrash() {
    if (!_isInitialized) return;
    FirebaseCrashlytics.instance.crash();
  }
}

/// Safe no-op telemetry implementation for unit and widget tests.
class NoopTelemetryService implements TelemetryService {
  const NoopTelemetryService();

  @override
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {}

  @override
  Future<void> recordNonFatalError(
    Object error,
    StackTrace stack, {
    String? reason,
  }) async {}

  @override
  void triggerTestCrash() {}
}

final telemetryServiceProvider = Provider<TelemetryService>((ref) {
  if (Firebase.apps.isEmpty) {
    return const NoopTelemetryService();
  }
  return const FirebaseTelemetryService();
});
