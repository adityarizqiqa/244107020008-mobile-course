import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';

Interceptor buildPinningPolicyInterceptor({String? allowedHost}) {
  return InterceptorsWrapper(
    onRequest: (options, handler) {
      if (options.uri.scheme != 'https') {
        handler.reject(
          DioException(
            requestOptions: options,
            type: DioExceptionType.badCertificate,
            message: 'Hanya koneksi HTTPS yang diizinkan.',
          ),
        );
        return;
      }
      if (allowedHost != null && options.uri.host != allowedHost) {
        handler.reject(
          DioException(
            requestOptions: options,
            type: DioExceptionType.badCertificate,
            message: 'Host tidak sesuai kebijakan certificate pinning.',
          ),
        );
        return;
      }
      handler.next(options);
    },
  );
}

Dio buildPinnedDio(
  List<int> pinnedCaBytes, {
  Duration connectTimeout = const Duration(seconds: 10),
  Duration receiveTimeout = const Duration(seconds: 15),
  String? allowedHost,
}) {
  final context = SecurityContext(withTrustedRoots: false)
    ..setTrustedCertificatesBytes(pinnedCaBytes);

  final dio = Dio(
    BaseOptions(
      connectTimeout: connectTimeout,
      receiveTimeout: receiveTimeout,
      headers: const {'Accept-Encoding': 'gzip'},
    ),
  );

  dio.httpClientAdapter = IOHttpClientAdapter(
    createHttpClient: () {
      final client = HttpClient(context: context)
        ..badCertificateCallback = (_, _, _) => false;
      return client;
    },
  );

  dio.interceptors.add(buildPinningPolicyInterceptor(allowedHost: allowedHost));

  return dio;
}
