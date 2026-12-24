import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

import '../../../../core/failures.dart';
import '../../../../core/network/dio_factory.dart';
import '../../../../core/security/security_logger.dart';

/// Remote datasource calling Google Gemini 3.5 Flash-Lite SSE streaming API.
class GeminiRemoteDataSource {
  GeminiRemoteDataSource({Dio? dio})
    : _dio =
          dio ??
          DioFactory.create(
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 45),
          );

  final Dio _dio;

  static const String _endpoint =
      'https://generativelanguage.googleapis.com/v1beta/models/'
      'gemini-3.5-flash-lite:streamGenerateContent?alt=sse';

  /// Streams text fragments from Gemini SSE response.
  Stream<({String textChunk, Failure? failure})> streamGenerateContent({
    required String apiKey,
    required String systemPrompt,
    required String sanitizedPrompt,
    required String campusContext,
  }) async* {
    try {
      final response = await _dio.post<ResponseBody>(
        _endpoint,
        options: Options(
          responseType: ResponseType.stream,
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'text/event-stream',
            'x-goog-api-key': apiKey.trim(),
          },
        ),
        data: _buildPayload(
          systemPrompt: systemPrompt,
          sanitizedPrompt: sanitizedPrompt,
          campusContext: campusContext,
        ),
      );

      final body = response.data;
      if (body == null) {
        yield (
          textChunk: '',
          failure: const NetworkFailure('Respons stream AI kosong.'),
        );
        return;
      }

      yield* _parseSseStream(body.stream.cast<List<int>>());
    } on DioException catch (e) {
      yield (textChunk: '', failure: await _mapDioFailure(e));
    } on SocketException {
      yield (
        textChunk: '',
        failure: const OfflineFailure(
          'Tidak ada koneksi internet. Gunakan Mode Offline atau coba lagi.',
        ),
      );
    } catch (e) {
      logDebugRedacted('Gemini unexpected error: $e', name: 'ai.remote');
      yield (
        textChunk: '',
        failure: const NetworkFailure(
          'Terjadi kesalahan saat menghubungi layanan AI.',
        ),
      );
    }
  }

  Map<String, dynamic> _buildPayload({
    required String systemPrompt,
    required String sanitizedPrompt,
    required String campusContext,
  }) {
    return {
      'systemInstruction': {
        'parts': [
          {'text': systemPrompt},
        ],
      },
      'contents': [
        {
          'role': 'user',
          'parts': [
            {
              'text':
                  'Konteks Kampus:\n$campusContext\n\n'
                  'Pertanyaan Pengguna:\n$sanitizedPrompt',
            },
          ],
        },
      ],
      'generationConfig': {
        'maxOutputTokens': 512,
        'thinkingConfig': {'thinkingLevel': 'MINIMAL'},
      },
    };
  }

  Stream<({String textChunk, Failure? failure})> _parseSseStream(
    Stream<List<int>> byteStream,
  ) async* {
    final lines = byteStream
        .transform(utf8.decoder)
        .transform(const LineSplitter());

    await for (final line in lines) {
      if (!line.startsWith('data:')) continue;
      final payload = line.substring(5).trim();
      if (payload.isEmpty || payload == '[DONE]') continue;

      final text = _extractTextFromJson(payload);
      if (text.isNotEmpty) {
        yield (textChunk: text, failure: null);
      }
    }
  }

  String _extractTextFromJson(String jsonLine) {
    try {
      final decoded = jsonDecode(jsonLine);
      if (decoded is! Map<String, dynamic>) return '';
      final candidates = decoded['candidates'];
      if (candidates is! List || candidates.isEmpty) return '';
      final content = candidates.first['content'];
      if (content is! Map<String, dynamic>) return '';
      final parts = content['parts'];
      if (parts is! List || parts.isEmpty) return '';
      return parts
          .whereType<Map<String, dynamic>>()
          .map((p) => (p['text'] as String?) ?? '')
          .join();
    } catch (_) {
      return '';
    }
  }

  Future<Failure> _mapDioFailure(DioException e) async {
    final status = e.response?.statusCode;
    final detail = await _extractErrorDetail(e.response?.data);

    if (status == 401 || status == 403 || _isInvalidApiKeyError(detail)) {
      return const UnauthorizedFailure(
        'API Key Gemini tidak valid atau ditolak. '
        'Periksa kembali kunci di Pengaturan API Key (ikon kunci).',
      );
    }
    if (status == 429) {
      return const QuotaExceededFailure(
        'Batas kuota API Gemini tercapai (HTTP 429). '
        'Tunggu beberapa saat atau gunakan Mode Offline.',
      );
    }
    if (e.error is SocketException ||
        e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout) {
      return const OfflineFailure(
        'Koneksi internet terputus atau timeout. Gunakan Mode Offline.',
      );
    }
    if (detail.isNotEmpty) {
      logDebugRedacted(
        'Gemini HTTP ${status ?? '-'}: $detail',
        name: 'ai.remote',
      );
    }
    return NetworkFailure(
      'Gagal terhubung ke Gemini API (HTTP ${status ?? '-'}).',
    );
  }

  bool _isInvalidApiKeyError(String detail) {
    final lower = detail.toLowerCase();
    return lower.contains('api_key_invalid') ||
        lower.contains('api key not valid') ||
        lower.contains('api key expired');
  }

  Future<String> _extractErrorDetail(dynamic data) async {
    try {
      String raw = '';
      if (data is ResponseBody) {
        raw = await utf8.decoder.bind(data.stream.cast<List<int>>()).join();
      } else if (data is String) {
        raw = data;
      } else if (data is Map<String, dynamic>) {
        return _parseErrorMap(data);
      }
      if (raw.trim().isEmpty) return '';
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return _parseErrorMap(decoded);
      if (decoded is List &&
          decoded.isNotEmpty &&
          decoded.first is Map<String, dynamic>) {
        return _parseErrorMap(decoded.first as Map<String, dynamic>);
      }
      return '';
    } catch (_) {
      return '';
    }
  }

  String _parseErrorMap(Map<String, dynamic> map) {
    final error = map['error'];
    if (error is Map<String, dynamic>) {
      final msg = error['message'] as String? ?? '';
      final status = error['status'] as String? ?? '';
      return status.isNotEmpty ? '$msg ($status)' : msg;
    }
    return '';
  }
}
