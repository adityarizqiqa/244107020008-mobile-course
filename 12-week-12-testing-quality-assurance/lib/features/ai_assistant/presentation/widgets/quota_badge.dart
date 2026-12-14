import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/ai_providers.dart';

/// Compact indicator showing remaining daily AI request quota and mode.
class QuotaStatusBar extends ConsumerWidget {
  const QuotaStatusBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOffline = ref.watch(aiChatProvider.select((s) => s.isOfflineMode));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      child: Row(
        children: [
          Icon(
            isOffline ? Icons.cloud_off : Icons.auto_awesome,
            size: 15,
            color: isOffline ? Colors.orange : Colors.indigo,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              isOffline
                  ? 'Mode Offline Aktif (Pencarian Lokal)'
                  : 'Gemini 3.5 Flash-Lite • Privasi PII Terlindungi',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          const SizedBox(width: 8),
          const _QuotaCountLabel(),
        ],
      ),
    );
  }
}

class _QuotaCountLabel extends ConsumerWidget {
  const _QuotaCountLabel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quotaAsync = ref.watch(aiQuotaProvider);

    return quotaAsync.when(
      data: (status) => Text(
        'Kuota: ${status.remaining}/${status.dailyLimit}',
        key: const Key('ai_quota_indicator'),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: status.isExhausted ? Colors.red : Colors.indigo,
        ),
      ),
      loading: () => const Text('Kuota: ...', style: TextStyle(fontSize: 12)),
      error: (_, _) => const SizedBox.shrink(),
    );
  }
}
