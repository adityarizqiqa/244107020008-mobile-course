import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/ai_providers.dart';
import '../widgets/ai_error_banner.dart';
import '../widgets/ai_settings_dialog.dart';
import '../widgets/chat_bubble.dart';
import '../widgets/quota_badge.dart';

/// Main conversational UI for AI Campus Assistant.
class AiChatPage extends ConsumerStatefulWidget {
  const AiChatPage({super.key});

  @override
  ConsumerState<AiChatPage> createState() => _AiChatPageState();
}

class _AiChatPageState extends ConsumerState<AiChatPage> {
  late final TextEditingController _inputController;
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _inputController = TextEditingController();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _clearChat() => ref.read(aiChatProvider.notifier).clearChat();

  void _openSettingsDialog() {
    showDialog<void>(
      context: context,
      builder: (_) => const AiSettingsDialog(),
    );
  }

  void _submitText(String value) {
    final trimmed = value.trim();
    _inputController.clear();
    ref.read(aiChatProvider.notifier).sendMessage(trimmed);
  }

  void _submitCurrentInput() => _submitText(_inputController.text);

  void _scrollToBottomIfAttached() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final maxExtent = _scrollController.position.maxScrollExtent;
      if (maxExtent > 0) {
        _scrollController.animateTo(
          maxExtent,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(aiChatProvider.select((s) => s.messages.length), (
      prev,
      next,
    ) {
      if (next > (prev ?? 0)) _scrollToBottomIfAttached();
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Asisten Kampus AI'),
        actions: [
          const _OfflineModeToggleButton(),
          IconButton(
            key: const Key('ai_settings_button'),
            tooltip: 'Pengaturan API Key',
            icon: const Icon(Icons.key_outlined),
            onPressed: _openSettingsDialog,
          ),
          IconButton(
            tooltip: 'Bersihkan Percakapan',
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: _clearChat,
          ),
        ],
      ),
      body: Column(
        children: [
          const QuotaStatusBar(),
          _AiErrorBannerSlot(onOpenSettings: _openSettingsDialog),
          Expanded(
            child: _ChatMessageArea(
              scrollController: _scrollController,
              onPromptSelected: _submitText,
            ),
          ),
          _ChatInputBar(
            controller: _inputController,
            onSubmitText: _submitText,
            onSendPressed: _submitCurrentInput,
          ),
        ],
      ),
    );
  }
}

class _OfflineModeToggleButton extends ConsumerWidget {
  const _OfflineModeToggleButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOffline = ref.watch(aiChatProvider.select((s) => s.isOfflineMode));

    return IconButton(
      key: const Key('toggle_offline_mode_button'),
      tooltip: isOffline ? 'Matikan Mode Offline' : 'Aktifkan Mode Offline',
      icon: Icon(isOffline ? Icons.cloud_off : Icons.cloud_done),
      onPressed: () =>
          ref.read(aiChatProvider.notifier).setOfflineMode(!isOffline),
    );
  }
}

class _AiErrorBannerSlot extends ConsumerWidget {
  const _AiErrorBannerSlot({required this.onOpenSettings});

  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeError = ref.watch(aiChatProvider.select((s) => s.activeError));
    if (activeError == null) return const SizedBox.shrink();

    final notifier = ref.read(aiChatProvider.notifier);
    return AiErrorBanner(
      failure: activeError,
      onRetry: notifier.retryLastMessage,
      onUseOffline: notifier.activateOfflineFallback,
      onOpenSettings: onOpenSettings,
    );
  }
}

class _ChatMessageArea extends ConsumerWidget {
  const _ChatMessageArea({
    required this.scrollController,
    required this.onPromptSelected,
  });

  final ScrollController scrollController;
  final ValueChanged<String> onPromptSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(aiChatProvider.select((s) => s.messages));
    if (messages.isEmpty) {
      return _WelcomeSuggestions(onPromptSelected: onPromptSelected);
    }

    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.all(16),
      itemCount: messages.length,
      itemBuilder: (_, idx) {
        final msg = messages[idx];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: RepaintBoundary(
            child: ChatBubble(key: ValueKey(msg.id), message: msg),
          ),
        );
      },
    );
  }
}

class _WelcomeSuggestions extends StatelessWidget {
  const _WelcomeSuggestions({required this.onPromptSelected});

  final ValueChanged<String> onPromptSelected;

  static const List<String> _prompts = [
    'Ringkas catatan penting saya',
    'Kapan jadwal UTS berlangsung?',
    'Ada pengumuman workshop atau maintenance?',
  ];

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.auto_awesome, size: 52, color: Colors.indigo),
            const SizedBox(height: 12),
            const Text(
              'Asisten Kampus AI Siap Membantu',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'Tanyakan ringkasan catatan atau info pengumuman kampus Anda.',
              style: TextStyle(fontSize: 13, color: Colors.grey),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final prompt in _prompts)
                  ActionChip(
                    label: Text(prompt, style: const TextStyle(fontSize: 12)),
                    onPressed: () => onPromptSelected(prompt),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatInputBar extends ConsumerWidget {
  const _ChatInputBar({
    required this.controller,
    required this.onSubmitText,
    required this.onSendPressed,
  });

  final TextEditingController controller;
  final ValueChanged<String> onSubmitText;
  final VoidCallback onSendPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isStreaming = ref.watch(aiChatProvider.select((s) => s.isStreaming));

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('ai_prompt_field'),
                controller: controller,
                enabled: !isStreaming,
                textInputAction: TextInputAction.send,
                onSubmitted: onSubmitText,
                decoration: InputDecoration(
                  hintText: 'Tanya seputar catatan atau pengumuman...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              key: const Key('send_ai_button'),
              onPressed: isStreaming ? null : onSendPressed,
              icon: isStreaming
                  ? const RepaintBoundary(
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : const Icon(Icons.send),
            ),
          ],
        ),
      ),
    );
  }
}
