import 'package:flutter/material.dart';

import '../../domain/entities/chat_message.dart';

/// Modular chat bubble displaying user or AI assistant messages and badges.
class ChatBubble extends StatelessWidget {
  const ChatBubble({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == ChatRole.user;
    final colors = Theme.of(context).colorScheme;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.82,
        ),
        child: Card(
          elevation: isUser ? 0 : 1,
          color: isUser ? colors.primaryContainer : colors.surfaceContainerHigh,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [_buildBadges(context), _buildBody(context, isUser)],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBadges(BuildContext context) {
    final badges = <Widget>[];
    if (message.isFromCache) {
      badges.add(
        _BadgeChip(
          label: 'Dari Cache Lokal',
          icon: Icons.bolt,
          color: Colors.teal,
        ),
      );
    }
    if (message.isOfflineFallback) {
      badges.add(
        _BadgeChip(
          label: 'Mode Offline Lokal',
          icon: Icons.cloud_off,
          color: Colors.orange,
        ),
      );
    }
    if (message.hasMaskedPii) {
      badges.add(
        _BadgeChip(
          label: 'PII Disensor',
          icon: Icons.shield_outlined,
          color: Colors.indigo,
        ),
      );
    }
    if (badges.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Wrap(spacing: 6, runSpacing: 4, children: badges),
    );
  }

  Widget _buildBody(BuildContext context, bool isUser) {
    final textColor = isUser
        ? Theme.of(context).colorScheme.onPrimaryContainer
        : Theme.of(context).colorScheme.onSurface;

    if (message.isStreaming && message.text.isEmpty) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 8),
          Text(
            'Asisten sedang mengetik...',
            style: TextStyle(color: textColor, fontStyle: FontStyle.italic),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SelectableText(message.text, style: TextStyle(color: textColor)),
        if (message.isStreaming)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: LinearProgressIndicator(minHeight: 2),
          ),
      ],
    );
  }
}

class _BadgeChip extends StatelessWidget {
  const _BadgeChip({
    required this.label,
    required this.icon,
    required this.color,
  });

  final String label;
  final IconData icon;
  final MaterialColor color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.shade300),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color.shade800),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color.shade900,
            ),
          ),
        ],
      ),
    );
  }
}
