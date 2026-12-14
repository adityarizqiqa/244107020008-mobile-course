import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/announcement_local_cache_datasource.dart';
import '../../data/repositories/announcement_repository_impl.dart';
import '../../domain/entities/announcement.dart';
import '../../domain/repositories/announcement_repository.dart';
import '../../domain/usecases/get_announcement_detail.dart';
import '../../domain/usecases/get_announcements.dart';

// Data Layer DI
final announcementLocalCacheProvider =
    Provider<AnnouncementLocalCacheDataSource>((ref) {
      return AnnouncementLocalCacheDataSource();
    });

final announcementRepositoryProvider = Provider<AnnouncementRepository>((ref) {
  return AnnouncementRepositoryImpl(
    localCache: ref.watch(announcementLocalCacheProvider),
  );
});

// Domain Layer DI
final getAnnouncementsUseCaseProvider = Provider<GetAnnouncements>((ref) {
  return GetAnnouncements(ref.watch(announcementRepositoryProvider));
});

final getAnnouncementDetailUseCaseProvider = Provider<GetAnnouncementDetail>((
  ref,
) {
  return GetAnnouncementDetail(ref.watch(announcementRepositoryProvider));
});

// Presentation Layer State (page-1 snapshot for AI Assistant & compatibility)
final announcementsProvider = FutureProvider<List<Announcement>>((ref) async {
  final result = await ref.watch(getAnnouncementsUseCaseProvider).call();
  if (result.failure != null) {
    throw Exception(result.failure!.message);
  }
  return result.announcements;
});

final announcementDetailProvider = FutureProvider.family<Announcement, int>((
  ref,
  id,
) async {
  final result = await ref.watch(getAnnouncementDetailUseCaseProvider).call(id);
  if (result.failure != null) {
    throw Exception(result.failure!.message);
  }
  if (result.announcement == null) {
    throw Exception('Pengumuman tidak ditemukan');
  }
  return result.announcement!;
});

/// Immutable pagination + Stale-While-Revalidate state for AnnouncementsPage.
class PaginatedAnnouncementsState {
  const PaginatedAnnouncementsState({
    this.items = const [],
    this.isInitialLoading = true,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.isFromCache = false,
    this.currentPage = 1,
    this.errorMessage,
  });

  final List<Announcement> items;
  final bool isInitialLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final bool isFromCache;
  final int currentPage;
  final String? errorMessage;

  PaginatedAnnouncementsState copyWith({
    List<Announcement>? items,
    bool? isInitialLoading,
    bool? isLoadingMore,
    bool? hasMore,
    bool? isFromCache,
    int? currentPage,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PaginatedAnnouncementsState(
      items: items ?? this.items,
      isInitialLoading: isInitialLoading ?? this.isInitialLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      isFromCache: isFromCache ?? this.isFromCache,
      currentPage: currentPage ?? this.currentPage,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Manages paginated infinite scroll & Stale-While-Revalidate emissions.
class PaginatedAnnouncementsNotifier
    extends Notifier<PaginatedAnnouncementsState> {
  static const int pageSize = 10;
  StreamSubscription<AnnouncementPageResult>? _swrSubscription;
  bool _initialized = false;

  @override
  PaginatedAnnouncementsState build() {
    ref.onDispose(() {
      _swrSubscription?.cancel();
      _swrSubscription = null;
    });
    if (!_initialized) {
      _initialized = true;
      Future.microtask(loadInitial);
    }
    return const PaginatedAnnouncementsState();
  }

  Future<void> loadInitial({bool forceRefresh = false}) async {
    final previousSub = _swrSubscription;
    _swrSubscription = null;
    await previousSub?.cancel();

    if (state.items.isEmpty) {
      state = state.copyWith(isInitialLoading: true, clearError: true);
    } else {
      state = state.copyWith(clearError: true);
    }

    final completer = Completer<void>();
    final useCase = ref.read(getAnnouncementsUseCaseProvider);

    _swrSubscription = useCase
        .watch(page: 1, limit: pageSize, forceRefresh: forceRefresh)
        .listen(
          (event) {
            if (event.failure != null && state.items.isEmpty) {
              state = state.copyWith(
                isInitialLoading: false,
                isLoadingMore: false,
                errorMessage: event.failure!.message,
              );
              return;
            }
            state = state.copyWith(
              items: event.announcements,
              hasMore: event.hasMore,
              isFromCache: event.isFromCache,
              isInitialLoading: false,
              isLoadingMore: false,
              currentPage: 1,
              clearError: true,
            );
          },
          onError: (Object error) {
            _swrSubscription = null;
            if (state.items.isEmpty) {
              state = state.copyWith(
                isInitialLoading: false,
                errorMessage: error.toString(),
              );
            }
            if (!completer.isCompleted) completer.complete();
          },
          onDone: () {
            _swrSubscription = null;
            if (state.isInitialLoading) {
              state = state.copyWith(isInitialLoading: false);
            }
            if (!completer.isCompleted) completer.complete();
          },
          cancelOnError: true,
        );

    return completer.future;
  }

  Future<void> loadNextPage() async {
    if (state.isInitialLoading || state.isLoadingMore || !state.hasMore) {
      return;
    }

    state = state.copyWith(isLoadingMore: true);
    final nextPage = state.currentPage + 1;
    final result = await ref
        .read(getAnnouncementsUseCaseProvider)
        .call(page: nextPage, limit: pageSize);

    if (result.failure != null) {
      state = state.copyWith(isLoadingMore: false);
      return;
    }

    final existingIds = state.items.map((e) => e.id).toSet();
    final appended = [
      ...state.items,
      ...result.announcements.where((a) => !existingIds.contains(a.id)),
    ];

    state = state.copyWith(
      items: appended,
      currentPage: nextPage,
      hasMore: result.hasMore,
      isLoadingMore: false,
    );
  }

  Future<void> refresh() => loadInitial(forceRefresh: true);
}

final announcementsPaginatedProvider =
    NotifierProvider<
      PaginatedAnnouncementsNotifier,
      PaginatedAnnouncementsState
    >(PaginatedAnnouncementsNotifier.new);
