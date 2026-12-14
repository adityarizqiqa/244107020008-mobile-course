import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';

/// Dio interceptor implementing exponential/stepped retry (1s, 2s, 5s)
/// on transient network errors, timeouts, and 5xx/429 responses.
class RetryInterceptor extends Interceptor {
  RetryInterceptor({
    required this.dio,
    this.retryDelays = const [
      Duration(seconds: 1),
      Duration(seconds: 2),
      Duration(seconds: 5),
    ],
    Future<void> Function(Duration delay)? delayFn,
  }) : _delayFn = delayFn ?? Future<void>.delayed;

  final Dio dio;
  final List<Duration> retryDelays;
  final Future<void> Function(Duration delay) _delayFn;

  static const String _retryAttemptKey = '_retry_attempt';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers.putIfAbsent('Accept-Encoding', () => 'gzip');
    super.onRequest(options, handler);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    final attempt = (options.extra[_retryAttemptKey] as int?) ?? 0;

    if (!_shouldRetry(err) || attempt >= retryDelays.length) {
      handler.next(err);
      return;
    }

    await _delayFn(retryDelays[attempt]);
    options.extra[_retryAttemptKey] = attempt + 1;

    try {
      final response = await dio.fetch<dynamic>(options);
      handler.resolve(response);
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }

  bool _shouldRetry(DioException err) {
    if (err.type == DioExceptionType.cancel) return false;
    if (err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.sendTimeout ||
        err.type == DioExceptionType.receiveTimeout ||
        err.type == DioExceptionType.connectionError ||
        err.error is SocketException) {
      return true;
    }
    final statusCode = err.response?.statusCode;
    if (statusCode != null && (statusCode == 429 || statusCode >= 500)) {
      return true;
    }
    return false;
  }
}
