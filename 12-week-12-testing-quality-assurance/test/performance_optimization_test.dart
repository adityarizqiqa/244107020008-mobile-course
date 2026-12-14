import 'dart:convert';
import 'dart:typed_data';

import 'package:clean_architecture/core/failures.dart';
import 'package:clean_architecture/core/network/dio_factory.dart';
import 'package:clean_architecture/features/announcements/data/datasources/announcement_local_cache_datasource.dart';
import 'package:clean_architecture/features/announcements/data/models/announcement_model.dart';
import 'package:clean_architecture/features/announcements/data/repositories/announcement_repository_impl.dart';
import 'package:clean_architecture/features/announcements/domain/entities/announcement.dart';
import 'package:clean_architecture/features/announcements/domain/repositories/announcement_repository.dart';
import 'package:clean_architecture/features/announcements/presentation/pages/announcements_page.dart';
import 'package:clean_architecture/features/announcements/presentation/providers/announcement_providers.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _SequenceHttpAdapter implements HttpClientAdapter {
  _SequenceHttpAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options, int callIndex)
  handler;
  int calls = 0;
  final List<Map<String, dynamic>> seenHeaders = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    seenHeaders.add(Map<String, dynamic>.from(options.headers));
    return handler(options, calls);
  }

  @override
  void close({bool force = false}) {}
}

class _PaginatedFakeRepo implements AnnouncementRepository {
  _PaginatedFakeRepo(this.allItems);

  final List<Announcement> allItems;
  final List<int> requestedPages = [];

  @override
  Future<({List<Announcement> announcements, bool hasMore, Failure? failure})>
  getAnnouncements({
    int page = 1,
    int limit = 10,
    bool forceRefresh = false,
  }) async {
    requestedPages.add(page);
    final start = ((page - 1) * limit).clamp(0, allItems.length);
    final end = (start + limit).clamp(0, allItems.length);
    return (
      announcements: allItems.sublist(start, end),
      hasMore: end < allItems.length,
      failure: null,
    );
  }

  @override
  Stream<AnnouncementPageResult> watchAnnouncements({
    int page = 1,
    int limit = 10,
    bool forceRefresh = false,
  }) async* {
    final res = await getAnnouncements(
      page: page,
      limit: limit,
      forceRefresh: forceRefresh,
    );
    yield (
      announcements: res.announcements,
      hasMore: res.hasMore,
      isFromCache: false,
      failure: res.failure,
    );
  }

  @override
  Future<({Announcement? announcement, Failure? failure})> getAnnouncementById(
    int id,
  ) async {
    return (announcement: allItems.first, failure: null);
  }
}

void main() {
  group('Dio RetryInterceptor & Gzip Tests', () {
    test('Mengirim header Accept-Encoding: gzip dan retry 1s, 2s, 5s pada 503 hingga berhasil', () async {
      final recordedDelays = <Duration>[];
      final adapter = _SequenceHttpAdapter((options, callIndex) async {
        if (callIndex < 3) {
          return ResponseBody.fromString(
            '{"error":"temporary"}',
            503,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }
        return ResponseBody.fromString(
          jsonEncode({'ok': true}),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      final dio = DioFactory.create(
        adapter: adapter,
        delayFn: (d) async => recordedDelays.add(d),
      );

      final response = await dio.get<Map<String, dynamic>>('/ping');
      expect(response.statusCode, 200);
      expect(response.data?['ok'], isTrue);
      expect(adapter.calls, 3);
      expect(recordedDelays, const [
        Duration(seconds: 1),
        Duration(seconds: 2),
      ]);
      expect(adapter.seenHeaders.first['Accept-Encoding'], 'gzip');
    });
  });

  group('AnnouncementRepositoryImpl Stale-While-Revalidate Tests', () {
    test(
      'Mengeluarkan cache lokal segera lalu memperbarui dari jaringan (SWR)',
      () async {
        final cache = AnnouncementLocalCacheDataSource(useInMemory: true);
        await cache.savePage([
          AnnouncementModel(
            id: 1,
            title: 'Judul Lama (Cache)',
            content: 'Konten lama',
            publishedAt: DateTime(2026, 10, 10),
          ),
        ]);

        final adapter = _SequenceHttpAdapter((options, _) async {
          return ResponseBody.fromString(
            jsonEncode({
              'items': [
                AnnouncementModel(
                  id: 1,
                  title: 'Judul Baru (Remote)',
                  content: 'Konten segar dari API',
                  publishedAt: DateTime(2026, 10, 10),
                ).toMap(),
              ],
              'hasMore': false,
            }),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        });

        final dio = DioFactory.create(adapter: adapter, delayFn: (_) async {});
        final repo = AnnouncementRepositoryImpl(
          dioClient: dio,
          localCache: cache,
        );

        final emissions = await repo
            .watchAnnouncements(page: 1, limit: 10)
            .toList();

        expect(emissions.length, 2);
        expect(emissions[0].isFromCache, isTrue);
        expect(emissions[0].announcements.first.title, 'Judul Lama (Cache)');
        expect(emissions[1].isFromCache, isFalse);
        expect(emissions[1].announcements.first.title, 'Judul Baru (Remote)');

        final cachedAfter = await cache.getCachedPage(page: 1, limit: 10);
        expect(cachedAfter.first.title, 'Judul Baru (Remote)');
      },
    );

    test(
      'Fallback ke cache lokal saat jaringan gagal tanpa error fatal ke UI',
      () async {
        final cache = AnnouncementLocalCacheDataSource(useInMemory: true);
        await cache.savePage([
          AnnouncementModel(
            id: 1,
            title: 'Pengumuman Offline Cache',
            content: 'Tersedia offline',
            publishedAt: DateTime(2026, 10, 10),
          ),
        ]);

        final adapter = _SequenceHttpAdapter((options, _) async {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          );
        });

        final dio = DioFactory.create(
          adapter: adapter,
          retryDelays: const [Duration.zero],
          delayFn: (_) async {},
        );
        final repo = AnnouncementRepositoryImpl(
          dioClient: dio,
          localCache: cache,
        );

        final emissions = await repo
            .watchAnnouncements(page: 1, limit: 10)
            .toList();

        expect(emissions.length, 1);
        expect(emissions.first.isFromCache, isTrue);
        expect(emissions.first.failure, isNull);
        expect(
          emissions.first.announcements.first.title,
          'Pengumuman Offline Cache',
        );
      },
    );
  });

  group('AnnouncementsPage Infinite Scroll Widget Test', () {
    testWidgets(
      'Memuat halaman ke-2 secara otomatis saat scroll mendekati akhir daftar',
      (tester) async {
        final items = List.generate(
          15,
          (i) => Announcement(
            id: i + 1,
            title: 'Pengumuman Kampus #${i + 1}',
            content: 'Konten pengumuman ke-${i + 1}',
            publishedAt: DateTime(2026, 10, 10).add(Duration(hours: i)),
          ),
        );
        final fakeRepo = _PaginatedFakeRepo(items);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              announcementRepositoryProvider.overrideWithValue(fakeRepo),
            ],
            child: const MaterialApp(home: AnnouncementsPage()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Pengumuman Kampus #1'), findsOneWidget);
        expect(fakeRepo.requestedPages, [1]);

        await tester.scrollUntilVisible(
          find.text('Pengumuman Kampus #15'),
          300,
          scrollable: find.byType(Scrollable),
        );
        await tester.pumpAndSettle();

        expect(fakeRepo.requestedPages, containsAll([1, 2]));
        expect(find.text('Pengumuman Kampus #15'), findsOneWidget);
      },
    );
  });
}
