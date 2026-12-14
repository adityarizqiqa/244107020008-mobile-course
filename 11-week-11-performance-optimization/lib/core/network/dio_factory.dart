import 'package:dio/dio.dart';

import 'retry_interceptor.dart';

/// Factory creating performance-tuned [Dio] instances with timeouts,
/// gzip compression headers, and automatic [RetryInterceptor].
class DioFactory {
  const DioFactory._();

  static Dio create({
    Duration connectTimeout = const Duration(seconds: 10),
    Duration receiveTimeout = const Duration(seconds: 15),
    HttpClientAdapter? adapter,
    List<Duration> retryDelays = const [
      Duration(seconds: 1),
      Duration(seconds: 2),
      Duration(seconds: 5),
    ],
    Future<void> Function(Duration delay)? delayFn,
  }) {
    final dio = Dio(
      BaseOptions(
        connectTimeout: connectTimeout,
        receiveTimeout: receiveTimeout,
        headers: const {'Accept-Encoding': 'gzip'},
      ),
    );
    if (adapter != null) {
      dio.httpClientAdapter = adapter;
    }
    dio.interceptors.add(
      RetryInterceptor(dio: dio, retryDelays: retryDelays, delayFn: delayFn),
    );
    return dio;
  }
}
