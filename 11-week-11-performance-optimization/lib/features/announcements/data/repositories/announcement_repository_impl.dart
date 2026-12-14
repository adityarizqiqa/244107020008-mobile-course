import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../../core/failures.dart';
import '../../../../core/network/dio_factory.dart';
import '../../domain/entities/announcement.dart';
import '../../domain/repositories/announcement_repository.dart';
import '../datasources/announcement_local_cache_datasource.dart';
import '../models/announcement_model.dart';

class AnnouncementRepositoryImpl implements AnnouncementRepository {
  AnnouncementRepositoryImpl({
    Dio? dioClient,
    AnnouncementLocalCacheDataSource? localCache,
    this.endpoint = '/announcements',
  }) : _dio =
           dioClient ??
           DioFactory.create(adapter: _CampusAnnouncementDemoAdapter()),
       _localCache = localCache ?? AnnouncementLocalCacheDataSource();

  final Dio _dio;
  final AnnouncementLocalCacheDataSource _localCache;
  final String endpoint;

  @override
  Stream<AnnouncementPageResult> watchAnnouncements({
    int page = 1,
    int limit = 10,
    bool forceRefresh = false,
  }) async* {
    List<Announcement> cachedEntities = const [];

    if (!forceRefresh) {
      final cachedModels = await _safeReadCachedPage(page: page, limit: limit);
      if (cachedModels.isNotEmpty) {
        cachedEntities = cachedModels.map((m) => m.toEntity()).toList();
        final cachedTotal = await _safeReadCachedCount();
        yield (
          announcements: cachedEntities,
          hasMore: page * limit < cachedTotal || cachedModels.length >= limit,
          isFromCache: true,
          failure: null,
        );
      }
    }

    try {
      final remote = await _fetchRemotePage(page: page, limit: limit);
      await _safeSavePage(
        remote.items,
        clearExisting: page == 1 && forceRefresh,
      );
      yield (
        announcements: remote.items.map((m) => m.toEntity()).toList(),
        hasMore: remote.hasMore,
        isFromCache: false,
        failure: null,
      );
    } catch (e) {
      if (cachedEntities.isNotEmpty) {
        // Fallback ke cache lokal secara senyap saat jaringan gagal/offline
        return;
      }
      final fallbackModels = await _safeReadCachedPage(
        page: page,
        limit: limit,
      );
      if (fallbackModels.isNotEmpty) {
        yield (
          announcements: fallbackModels.map((m) => m.toEntity()).toList(),
          hasMore: fallbackModels.length >= limit,
          isFromCache: true,
          failure: null,
        );
        return;
      }
      yield (
        announcements: const <Announcement>[],
        hasMore: false,
        isFromCache: false,
        failure: NetworkFailure('Gagal memuat pengumuman: $e'),
      );
    }
  }

  @override
  Future<({List<Announcement> announcements, bool hasMore, Failure? failure})>
  getAnnouncements({
    int page = 1,
    int limit = 10,
    bool forceRefresh = false,
  }) async {
    try {
      final remote = await _fetchRemotePage(page: page, limit: limit);
      await _safeSavePage(
        remote.items,
        clearExisting: page == 1 && forceRefresh,
      );
      return (
        announcements: remote.items.map((m) => m.toEntity()).toList(),
        hasMore: remote.hasMore,
        failure: null,
      );
    } catch (e) {
      final cachedModels = await _safeReadCachedPage(page: page, limit: limit);
      if (cachedModels.isNotEmpty) {
        return (
          announcements: cachedModels.map((m) => m.toEntity()).toList(),
          hasMore: cachedModels.length >= limit,
          failure: null,
        );
      }
      return (
        announcements: const <Announcement>[],
        hasMore: false,
        failure: NetworkFailure('Gagal memuat pengumuman: $e'),
      );
    }
  }

  @override
  Future<({Announcement? announcement, Failure? failure})> getAnnouncementById(
    int id,
  ) async {
    try {
      final cached = await _safeReadCachedById(id);
      if (cached != null) {
        return (announcement: cached.toEntity(), failure: null);
      }

      final response = await _dio.get<Map<String, dynamic>>('$endpoint/$id');
      final data = response.data;
      if (data == null) {
        return (
          announcement: null,
          failure: NotFoundFailure('Pengumuman dengan ID $id tidak ditemukan.'),
        );
      }
      final model = AnnouncementModel.fromMap(data.cast<String, Object?>());
      await _safeSavePage([model]);
      return (announcement: model.toEntity(), failure: null);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        return (
          announcement: null,
          failure: NotFoundFailure('Pengumuman dengan ID $id tidak ditemukan.'),
        );
      }
      return (
        announcement: null,
        failure: NetworkFailure(
          'Gagal membaca detail pengumuman: ${e.message}',
        ),
      );
    } catch (e) {
      return (
        announcement: null,
        failure: NetworkFailure('Gagal membaca detail pengumuman: $e'),
      );
    }
  }

  Future<({List<AnnouncementModel> items, bool hasMore})> _fetchRemotePage({
    required int page,
    required int limit,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      endpoint,
      queryParameters: {'page': page, 'limit': limit},
    );
    final data = response.data ?? const <String, dynamic>{};
    final rawItems = (data['items'] as List<dynamic>?) ?? const [];
    final items = rawItems
        .whereType<Map<String, dynamic>>()
        .map((m) => AnnouncementModel.fromMap(m.cast<String, Object?>()))
        .toList();
    final hasMore = (data['hasMore'] as bool?) ?? (items.length >= limit);
    return (items: items, hasMore: hasMore);
  }

  Future<List<AnnouncementModel>> _safeReadCachedPage({
    required int page,
    required int limit,
  }) async {
    try {
      return await _localCache.getCachedPage(page: page, limit: limit);
    } catch (_) {
      return const [];
    }
  }

  Future<int> _safeReadCachedCount() async {
    try {
      return await _localCache.getCachedCount();
    } catch (_) {
      return 0;
    }
  }

  Future<AnnouncementModel?> _safeReadCachedById(int id) async {
    try {
      return await _localCache.getCachedById(id);
    } catch (_) {
      return null;
    }
  }

  Future<void> _safeSavePage(
    List<AnnouncementModel> items, {
    bool clearExisting = false,
  }) async {
    try {
      await _localCache.savePage(items, clearExisting: clearExisting);
    } catch (_) {
      // Cache write failure should never fail the primary network result
    }
  }
}

/// Built-in Dio adapter serving 25 paginated JTI Polinema campus announcements
/// through the full Dio + RetryInterceptor pipeline when no live API is set.
class _CampusAnnouncementDemoAdapter implements HttpClientAdapter {
  static final List<AnnouncementModel> _seedAnnouncements = List.generate(25, (
    index,
  ) {
    final id = index + 1;
    const categories = ['Akademik', 'Workshop', 'Pemeliharaan', 'Beasiswa'];
    const authors = [
      'Bagian Akademik JTI',
      'Lab Pemrograman Mobile',
      'UPT Komputer & Jaringan',
      'Kemahasiswaan Polinema',
    ];
    final titles = [
      'Jadwal Ujian Tengah Semester Ganjil 2026/2027',
      'Pendaftaran Workshop Clean Architecture & Flutter Riverpod',
      'Pemeliharaan Server SIAKAD & E-Learning',
      'Pembukaan Beasiswa Prestasi Akademik Semester Genap',
      'Sosialisasi Tugas Akhir & Magang Industri MBKM',
    ];
    return AnnouncementModel(
      id: id,
      title: id <= 3
          ? titles[id - 1]
          : '${titles[index % titles.length]} (#$id)',
      content:
          'Informasi resmi Jurusan Teknologi Informasi Polinema nomor #$id. '
          'Harap mahasiswa memeriksa jadwal dan kelengkapan administrasi di portal SIAKAD secara berkala.',
      publishedAt: DateTime(2026, 10, 10, 8, 30).add(Duration(hours: id * 6)),
      author: authors[index % authors.length],
      category: categories[index % categories.length],
      imageUrl: 'https://picsum.photos/seed/jti_polinema_$id/640/360',
    );
  });

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    await Future<void>.delayed(const Duration(milliseconds: 180));
    final path = options.path;

    if (path.startsWith('/announcements/')) {
      final id = int.tryParse(path.split('/').last) ?? 0;
      final match = _seedAnnouncements.where((e) => e.id == id);
      if (match.isEmpty) {
        return ResponseBody.fromString(
          jsonEncode({'error': 'Not found'}),
          404,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }
      return ResponseBody.fromString(
        jsonEncode(match.first.toMap()),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }

    final page = (options.queryParameters['page'] as int?) ?? 1;
    final limit = (options.queryParameters['limit'] as int?) ?? 10;
    final start = ((page - 1) * limit).clamp(0, _seedAnnouncements.length);
    final end = (start + limit).clamp(0, _seedAnnouncements.length);
    final slice = _seedAnnouncements.sublist(start, end);

    final payload = jsonEncode({
      'items': slice.map((e) => e.toMap()).toList(),
      'hasMore': end < _seedAnnouncements.length,
    });
    return ResponseBody.fromString(
      payload,
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
