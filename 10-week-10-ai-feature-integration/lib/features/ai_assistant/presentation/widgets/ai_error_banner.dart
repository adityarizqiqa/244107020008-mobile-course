import 'package:flutter/material.dart';

import '../../../../core/failures.dart';

/// Friendly error banner with Retry, Offline Mode, and Settings actions.
class AiErrorBanner extends StatelessWidget {
  const AiErrorBanner({
    super.key,
    required this.failure,
    required this.onRetry,
    required this.onUseOffline,
    this.onOpenSettings,
  });

  final Failure failure;
  final VoidCallback onRetry;
  final VoidCallback onUseOffline;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isAuthError = failure is UnauthorizedFailure;

    return Container(
      key: const Key('ai_error_banner'),
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: colors.error),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  failure.message,
                  style: TextStyle(
                    color: colors.onErrorContainer,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              OutlinedButton.icon(
                key: const Key('retry_ai_button'),
                onPressed: onRetry,
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('Coba Lagi'),
              ),
              FilledButton.tonalIcon(
                key: const Key('offline_fallback_button'),
                onPressed: onUseOffline,
                icon: const Icon(Icons.cloud_off, size: 16),
                label: const Text('Gunakan Mode Offline'),
              ),
              if (isAuthError && onOpenSettings != null)
                TextButton.icon(
                  onPressed: onOpenSettings,
                  icon: const Icon(Icons.key, size: 16),
                  label: const Text('Atur API Key'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
