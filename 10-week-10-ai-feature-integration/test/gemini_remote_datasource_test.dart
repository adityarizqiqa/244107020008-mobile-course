import 'dart:convert';
import 'dart:typed_data';

import 'package:clean_architecture/core/failures.dart';
import 'package:clean_architecture/features/ai_assistant/data/datasources/gemini_remote_datasource.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _MockAdapter implements HttpClientAdapter {
  _MockAdapter({required this.statusCode, required this.bodyText});

  final int statusCode;
  final String bodyText;
  Map<String, dynamic>? capturedBody;
  Uri? capturedUri;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    capturedUri = options.uri;
    capturedBody = options.data as Map<String, dynamic>?;
    return ResponseBody.fromString(
      bodyText,
      statusCode,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('GeminiRemoteDataSource Payload & Error Mapping', () {
    test(
      'HTTP 400 API_KEY_INVALID dipetakan ke UnauthorizedFailure ramah',
      () async {
        final errorJson = jsonEncode({
          'error': {
            'code': 400,
            'message': 'API key not valid. Please pass a valid API key.',
            'status': 'INVALID_ARGUMENT',
          },
        });
        final adapter = _MockAdapter(statusCode: 400, bodyText: errorJson);
        final dio = Dio()..httpClientAdapter = adapter;
        final ds = GeminiRemoteDataSource(dio: dio);

        final events = await ds
            .streamGenerateContent(
              apiKey: 'bad-key',
              systemPrompt: 'sys',
              sanitizedPrompt: 'halo',
              campusContext: 'ctx',
            )
            .toList();

        expect(events.single.failure, isA<UnauthorizedFailure>());
        expect(
          events.single.failure!.message,
          contains('API Key Gemini tidak valid'),
        );
        expect(
          adapter.capturedUri.toString(),
          contains('gemini-3.5-flash-lite'),
        );
        expect(adapter.capturedBody, contains('systemInstruction'));
        expect(adapter.capturedBody, isNot(contains('system_instruction')));
        expect(
          (adapter.capturedBody!['generationConfig'] as Map)['thinkingConfig'],
          {'thinkingLevel': 'MINIMAL'},
        );
      },
    );

    test('SSE stream valid menghasilkan potongan teks bertahap', () async {
      final sseBody =
          'data: {"candidates":[{"content":{"parts":[{"text":"Halo "}]}}]}\n\n'
          'data: {"candidates":[{"content":{"parts":[{"text":"Kampus!"}]}}]}\n\n';
      final adapter = _MockAdapter(statusCode: 200, bodyText: sseBody);
      final dio = Dio()..httpClientAdapter = adapter;
      final ds = GeminiRemoteDataSource(dio: dio);

      final events = await ds
          .streamGenerateContent(
            apiKey: 'valid-key',
            systemPrompt: 'sys',
            sanitizedPrompt: 'halo',
            campusContext: 'ctx',
          )
          .toList();

      expect(events.every((e) => e.failure == null), isTrue);
      expect(events.map((e) => e.textChunk).join(), 'Halo Kampus!');
    });
  });
}
