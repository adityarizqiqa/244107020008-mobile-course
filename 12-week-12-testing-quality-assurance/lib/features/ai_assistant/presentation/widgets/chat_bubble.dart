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
    final maxBubbleWidth = MediaQuery.sizeOf(context).width * 0.82;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxBubbleWidth),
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
              children: [
                _BubbleBadges(message: message),
                _BubbleBody(
                  message: message,
                  textColor: isUser
                      ? colors.onPrimaryContainer
                      : colors.onSurface,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BubbleBadges extends StatelessWidget {
  const _BubbleBadges({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    if (!message.isFromCache &&
        !message.isOfflineFallback &&
        !message.hasMaskedPii) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          if (message.isFromCache)
            const _BadgeChip(
              label: 'Dari Cache Lokal',
              icon: Icons.bolt,
              color: Colors.teal,
            ),
          if (message.isOfflineFallback)
            const _BadgeChip(
              label: 'Mode Offline Lokal',
              icon: Icons.cloud_off,
              color: Colors.orange,
            ),
          if (message.hasMaskedPii)
            const _BadgeChip(
              label: 'PII Disensor',
              icon: Icons.shield_outlined,
              color: Colors.indigo,
            ),
        ],
      ),
    );
  }
}

class _BubbleBody extends StatelessWidget {
  const _BubbleBody({required this.message, required this.textColor});

  final ChatMessage message;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    if (message.isStreaming && message.text.isEmpty) {
      return _StreamingIndicator(textColor: textColor);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SelectableText(message.text, style: TextStyle(color: textColor)),
        if (message.isStreaming)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: RepaintBoundary(
              child: LinearProgressIndicator(minHeight: 2),
            ),
          ),
      ],
    );
  }
}

class _StreamingIndicator extends StatelessWidget {
  const _StreamingIndicator({required this.textColor});

  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const RepaintBoundary(
          child: SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          'Asisten sedang mengetik...',
          style: TextStyle(color: textColor, fontStyle: FontStyle.italic),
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
