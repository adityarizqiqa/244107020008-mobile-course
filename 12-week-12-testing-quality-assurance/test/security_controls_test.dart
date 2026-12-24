import 'dart:convert';
import 'dart:typed_data';

import 'package:clean_architecture/core/failures.dart';
import 'package:clean_architecture/core/network/pinned_dio_io.dart';
import 'package:clean_architecture/core/security/security_logger.dart';
import 'package:clean_architecture/features/ai_assistant/data/datasources/ai_local_cache_datasource.dart';
import 'package:clean_architecture/features/ai_assistant/data/datasources/api_key_secure_storage.dart';
import 'package:clean_architecture/features/ai_assistant/data/datasources/gemini_remote_datasource.dart';
import 'package:clean_architecture/features/ai_assistant/data/repositories/ai_repository_impl.dart';
import 'package:clean_architecture/features/ai_assistant/domain/usecases/sanitize_prompt.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeApiKeyStore implements ApiKeyStore {
  String? _value;
  Object? error;

  @override
  Future<String?> readApiKey() async {
    if (error != null) throw error!;
    return _value;
  }

  @override
  Future<void> saveApiKey(String apiKey) async {
    if (error != null) throw error!;
    _value = apiKey.trim();
  }

  @override
  Future<void> deleteApiKey() async {
    if (error != null) throw error!;
    _value = null;
  }
}

class _RawErrorAdapter implements HttpClientAdapter {
  _RawErrorAdapter({this.statusCode, this.bodyText, this.thrownError});

  final int? statusCode;
  final String? bodyText;
  final Object? thrownError;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (thrownError != null) throw thrownError!;
    return ResponseBody.fromString(
      bodyText ?? '',
      statusCode ?? 500,
      headers: {
        Headers.contentTypeHeader: ['text/plain'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('ApiKeyStore lifecycle & repository redaction', () {
    test('simpan, baca, dan hapus API key via abstraksi ApiKeyStore', () async {
      final store = _FakeApiKeyStore();
      await store.saveApiKey('  AIzaFakeUnitTestKey1234  ');
      expect(await store.readApiKey(), 'AIzaFakeUnitTestKey1234');

      await store.deleteApiKey();
      expect(await store.readApiKey(), isNull);
    });

    test('error storage tidak membocorkan detail exception mentah', () async {
      final store = _FakeApiKeyStore()
        ..error = StateError('KeyStore leak AIzaSecretValue987654321');
      final repo = AiRepositoryImpl(
        secureStorage: store,
        cacheDataSource: AiLocalCacheDataSource(),
        remoteDataSource: GeminiRemoteDataSource(),
      );

      final readResult = await repo.getApiKey();
      expect(readResult.apiKey, isNull);
      expect(readResult.failure, isA<LocalFailure>());
      expect(readResult.failure!.message, isNot(contains('AIzaSecretValue')));

      final saveResult = await repo.saveApiKey('AIzaFakeKey123456789');
      expect(saveResult.success, isFalse);
      expect(saveResult.failure!.message, isNot(contains('AIzaSecretValue')));

      final deleteResult = await repo.deleteApiKey();
      expect(deleteResult.success, isFalse);
      expect(deleteResult.failure!.message, isNot(contains('AIzaSecretValue')));
    });
  });

  group('SanitizePrompt & redactSensitiveText', () {
    test('menyensor API key Google dan Bearer token pada prompt', () {
      const sanitizer = SanitizePrompt();
      final result = sanitizer(
        'Pakai key AIzaDummySecretKey12345 dan Bearer eyJhbGciOiJIUzI1NiJ9.abc',
      );

      expect(result.hasSensitiveData, isTrue);
      expect(result.sanitized, isNot(contains('AIzaDummySecretKey12345')));
      expect(result.sanitized, isNot(contains('eyJhbGciOiJIUzI1NiJ9.abc')));
      expect(
        RegExp(r'\[DATA_DISENSOR\]').allMatches(result.sanitized).length,
        2,
      );
    });

    test('redactSensitiveText menyensor kredensial dan PII', () {
      final output = redactSensitiveText(
        'key=AIzaSampleKey0000123456 auth=Bearer tok_abc.def '
        'email=mhs@polinema.ac.id nik=3573012345678901 hp=081234567890',
      );

      expect(output, isNot(contains('AIzaSampleKey0000123456')));
      expect(output, isNot(contains('tok_abc.def')));
      expect(output, isNot(contains('mhs@polinema.ac.id')));
      expect(output, isNot(contains('3573012345678901')));
      expect(output, isNot(contains('081234567890')));
      expect(RegExp(r'\[REDACTED\]').allMatches(output).length, 5);
    });
  });

  group('GeminiRemoteDataSource error redaction', () {
    test('tidak membocorkan teks server non-JSON pada HTTP 500', () async {
      final dio = Dio()
        ..httpClientAdapter = _RawErrorAdapter(
          statusCode: 500,
          bodyText: 'Internal stacktrace secret AIzaLeakedServerKey99999',
        );
      final ds = GeminiRemoteDataSource(dio: dio);

      final events = await ds
          .streamGenerateContent(
            apiKey: 'fake-key',
            systemPrompt: 'sys',
            sanitizedPrompt: 'halo',
            campusContext: 'ctx',
          )
          .toList();

      expect(events.single.failure, isA<NetworkFailure>());
      expect(events.single.failure!.message, isNot(contains('AIzaLeaked')));
      expect(events.single.failure!.message, isNot(contains('stacktrace')));
    });

    test('tidak membocorkan exception tak terduga ke UI failure', () async {
      final dio = Dio()
        ..httpClientAdapter = _RawErrorAdapter(
          thrownError: StateError('header x-goog-api-key=AIzaRawLeak123456'),
        );
      final ds = GeminiRemoteDataSource(dio: dio);

      final events = await ds
          .streamGenerateContent(
            apiKey: 'fake-key',
            systemPrompt: 'sys',
            sanitizedPrompt: 'halo',
            campusContext: 'ctx',
          )
          .toList();

      expect(events.single.failure, isA<NetworkFailure>());
      expect(events.single.failure!.message, isNot(contains('AIzaRawLeak')));
      expect(events.single.failure!.message, isNot(contains('x-goog-api-key')));
    });
  });

  group('buildPinnedDio', () {
    test('menolak byte sertifikat CA yang tidak valid', () {
      expect(
        () => buildPinnedDio(utf8.encode('not-a-valid-pem-certificate')),
        throwsA(isA<Object>()),
      );
    });

    test('menolak request HTTP cleartext dan host di luar allowlist', () async {
      final dio = Dio()
        ..interceptors.add(
          buildPinningPolicyInterceptor(allowedHost: 'api.kampus.example'),
        );

      await expectLater(
        dio.get<void>('http://api.kampus.example/notes'),
        throwsA(
          isA<DioException>().having(
            (e) => e.type,
            'type',
            DioExceptionType.badCertificate,
          ),
        ),
      );

      await expectLater(
        dio.get<void>('https://evil.example/notes'),
        throwsA(
          isA<DioException>().having(
            (e) => e.type,
            'type',
            DioExceptionType.badCertificate,
          ),
        ),
      );
    });
  });
}
