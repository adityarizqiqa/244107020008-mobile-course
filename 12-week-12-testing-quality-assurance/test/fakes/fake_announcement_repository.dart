import 'dart:async';

import 'package:clean_architecture/core/failures.dart';
import 'package:clean_architecture/features/announcements/domain/entities/announcement.dart';
import 'package:clean_architecture/features/announcements/domain/repositories/announcement_repository.dart';

/// Controllable in-memory fake for [AnnouncementRepository].
///
/// Supports:
/// - **Success mode**: paginated slices from [items] (and optional SWR cache first).
/// - **Exception mode** ([error] != null): throws the configured [Exception].
/// - **Domain failure mode** ([failure] != null): emits/returns [failure].
/// - **Loading gate** ([fetchBlocker]): pauses loading deterministically.
class FakeAnnouncementRepository implements AnnouncementRepository {
  FakeAnnouncementRepository({
    this.items = const [],
    this.cachedItems = const [],
    this.error,
    this.failure,
    this.fetchBlocker,
  });

  final List<Announcement> items;
  final List<Announcement> cachedItems;
  Exception? error;
  Failure? failure;
  Completer<void>? fetchBlocker;
  final List<int> requestedPages = [];

  @override
  Future<({List<Announcement> announcements, bool hasMore, Failure? failure})>
  getAnnouncements({
    int page = 1,
    int limit = 10,
    bool forceRefresh = false,
  }) async {
    requestedPages.add(page);
    if (fetchBlocker != null && !fetchBlocker!.isCompleted) {
      await fetchBlocker!.future;
    }
    if (error != null) {
      throw error!;
    }
    if (failure != null) {
      return (
        announcements: const <Announcement>[],
        hasMore: false,
        failure: failure,
      );
    }
    final start = ((page - 1) * limit).clamp(0, items.length);
    final end = (start + limit).clamp(0, items.length);
    return (
      announcements: items.sublist(start, end),
      hasMore: end < items.length,
      failure: null,
    );
  }

  @override
  Stream<AnnouncementPageResult> watchAnnouncements({
    int page = 1,
    int limit = 10,
    bool forceRefresh = false,
  }) async* {
    if (!forceRefresh && cachedItems.isNotEmpty) {
      yield (
        announcements: cachedItems,
        hasMore: cachedItems.length >= limit,
        isFromCache: true,
        failure: null,
      );
    }

    final result = await getAnnouncements(
      page: page,
      limit: limit,
      forceRefresh: forceRefresh,
    );
    yield (
      announcements: result.announcements,
      hasMore: result.hasMore,
      isFromCache: false,
      failure: result.failure,
    );
  }

  @override
  Future<({Announcement? announcement, Failure? failure})> getAnnouncementById(
    int id,
  ) async {
    if (error != null) {
      throw error!;
    }
    if (failure != null) {
      return (announcement: null, failure: failure);
    }
    final found = items.where((a) => a.id == id);
    if (found.isEmpty) {
      return (
        announcement: null,
        failure: const NotFoundFailure('Pengumuman tidak ditemukan'),
      );
    }
    return (announcement: found.first, failure: null);
  }
}
