import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/format.dart';
import '../../domain/entities/announcement.dart';
import '../providers/announcement_providers.dart';

class AnnouncementsPage extends ConsumerStatefulWidget {
  const AnnouncementsPage({super.key});

  @override
  ConsumerState<AnnouncementsPage> createState() => _AnnouncementsPageState();
}

class _AnnouncementsPageState extends ConsumerState<AnnouncementsPage> {
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController()..addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 200) {
      final state = ref.read(announcementsPaginatedProvider);
      if (!state.isInitialLoading && !state.isLoadingMore && state.hasMore) {
        ref.read(announcementsPaginatedProvider.notifier).loadNextPage();
      }
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _openAiChat() => context.push('/ai-chat');

  Future<void> _refresh() =>
      ref.read(announcementsPaginatedProvider.notifier).refresh();

  void _retryInitial() =>
      ref.read(announcementsPaginatedProvider.notifier).loadInitial();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengumuman Kampus'),
        actions: [
          IconButton(
            tooltip: 'Asisten Kampus AI',
            icon: const Icon(Icons.auto_awesome),
            onPressed: _openAiChat,
          ),
          IconButton(
            key: const Key('announcements_refresh_button'),
            tooltip: 'Muat Ulang',
            icon: const Icon(Icons.refresh),
            onPressed: _refresh,
          ),
        ],
      ),
      body: Column(
        children: [
          const _StaleCacheBanner(),
          Expanded(
            child: _AnnouncementsBody(
              scrollController: _scrollController,
              onRefresh: _refresh,
              onRetry: _retryInitial,
            ),
          ),
        ],
      ),
    );
  }
}

class _StaleCacheBanner extends ConsumerWidget {
  const _StaleCacheBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFromCache = ref.watch(
      announcementsPaginatedProvider.select((s) => s.isFromCache),
    );
    if (!isFromCache) return const SizedBox.shrink();

    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: colors.secondaryContainer,
      child: Row(
        children: [
          Icon(Icons.bolt, size: 14, color: colors.onSecondaryContainer),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Menampilkan cache lokal • Memperbarui di latar belakang...',
              style: TextStyle(
                fontSize: 12,
                color: colors.onSecondaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AnnouncementsBody extends ConsumerWidget {
  const _AnnouncementsBody({
    required this.scrollController,
    required this.onRefresh,
    required this.onRetry,
  });

  final ScrollController scrollController;
  final Future<void> Function() onRefresh;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isInitialLoading = ref.watch(
      announcementsPaginatedProvider.select((s) => s.isInitialLoading),
    );
    final errorMessage = ref.watch(
      announcementsPaginatedProvider.select((s) => s.errorMessage),
    );
    final items = ref.watch(
      announcementsPaginatedProvider.select((s) => s.items),
    );
    final isLoadingMore = ref.watch(
      announcementsPaginatedProvider.select((s) => s.isLoadingMore),
    );
    final hasMore = ref.watch(
      announcementsPaginatedProvider.select((s) => s.hasMore),
    );

    if (isInitialLoading && items.isEmpty) {
      return const Center(
        key: Key('announcements_loading_indicator'),
        child: RepaintBoundary(child: CircularProgressIndicator()),
      );
    }

    if (errorMessage != null && items.isEmpty) {
      return _ErrorAnnouncementsView(message: errorMessage, onRetry: onRetry);
    }

    if (items.isEmpty) {
      return const Center(
        key: Key('announcements_empty_state'),
        child: Text('Belum ada pengumuman tersedia.'),
      );
    }

    final showFooter = isLoadingMore || hasMore;
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.builder(
        controller: scrollController,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        itemCount: items.length + (showFooter ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= items.length) {
            return isLoadingMore
                ? const _PaginationLoader()
                : const SizedBox(height: 16);
          }
          final item = items[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: RepaintBoundary(
              child: _AnnouncementCard(key: ValueKey(item.id), item: item),
            ),
          );
        },
      ),
    );
  }
}

class _ErrorAnnouncementsView extends StatelessWidget {
  const _ErrorAnnouncementsView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const Key('announcements_error_view'),
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 12),
            Text(
              'Gagal memuat pengumuman:\n$message',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.red),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              key: const Key('announcements_retry_button'),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaginationLoader extends StatelessWidget {
  const _PaginationLoader();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: RepaintBoundary(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      ),
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  const _AnnouncementCard({super.key, required this.item});

  final Announcement item;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('announcement_card_${item.id}'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push('/announcements/${item.id}'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (item.imageUrl != null) ...[
                _AnnouncementThumbnail(imageUrl: item.imageUrl!),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.secondaryContainer,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            item.category,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: colors.onSecondaryContainer,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            formatRelativeDate(item.publishedAt),
                            textAlign: TextAlign.end,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.outline,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.content,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.campaign_outlined,
                          size: 16,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            item.author,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.primary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right,
                          size: 18,
                          color: Colors.grey,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnnouncementThumbnail extends StatelessWidget {
  const _AnnouncementThumbnail({required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: RepaintBoundary(
        child: CachedNetworkImage(
          imageUrl: imageUrl,
          width: 76,
          height: 76,
          fit: BoxFit.cover,
          memCacheWidth: 160,
          memCacheHeight: 160,
          fadeInDuration: const Duration(milliseconds: 200),
          placeholder: (_, _) => ColoredBox(
            color: colors.surfaceContainerHighest,
            child: const SizedBox(
              width: 76,
              height: 76,
              child: Icon(Icons.image_outlined, size: 22, color: Colors.grey),
            ),
          ),
          errorWidget: (_, _, _) => ColoredBox(
            color: colors.surfaceContainerHigh,
            child: const SizedBox(
              width: 76,
              height: 76,
              child: Icon(
                Icons.campaign_outlined,
                size: 24,
                color: Colors.indigo,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
