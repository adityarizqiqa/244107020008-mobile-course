import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/chat_message.dart';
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

  @override
  void initState() {
    super.initState();
    _inputController = TextEditingController();
  }

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chatState = ref.watch(aiChatProvider);

    return Scaffold(
      appBar: _buildAppBar(chatState),
      body: Column(
        children: [
          const QuotaStatusBar(),
          if (chatState.activeError != null) _buildErrorBanner(chatState),
          Expanded(child: _buildMessageArea(chatState.messages)),
          _buildInputBar(chatState.isStreaming),
        ],
      ),
    );
  }

  AppBar _buildAppBar(AiChatState chatState) {
    return AppBar(
      title: const Text('Asisten Kampus AI'),
      actions: [
        IconButton(
          key: const Key('toggle_offline_mode_button'),
          tooltip: chatState.isOfflineMode
              ? 'Matikan Mode Offline'
              : 'Aktifkan Mode Offline',
          icon: Icon(
            chatState.isOfflineMode ? Icons.cloud_off : Icons.cloud_done,
          ),
          onPressed: () {
            ref
                .read(aiChatProvider.notifier)
                .setOfflineMode(!chatState.isOfflineMode);
          },
        ),
        IconButton(
          key: const Key('ai_settings_button'),
          tooltip: 'Pengaturan API Key',
          icon: const Icon(Icons.key_outlined),
          onPressed: _openSettingsDialog,
        ),
        IconButton(
          tooltip: 'Bersihkan Percakapan',
          icon: const Icon(Icons.delete_sweep_outlined),
          onPressed: () => ref.read(aiChatProvider.notifier).clearChat(),
        ),
      ],
    );
  }

  Widget _buildErrorBanner(AiChatState chatState) {
    return AiErrorBanner(
      failure: chatState.activeError!,
      onRetry: () => ref.read(aiChatProvider.notifier).retryLastMessage(),
      onUseOffline: () =>
          ref.read(aiChatProvider.notifier).activateOfflineFallback(),
      onOpenSettings: _openSettingsDialog,
    );
  }

  Widget _buildMessageArea(List<ChatMessage> messages) {
    if (messages.isEmpty) {
      return _buildWelcomeSuggestions();
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: messages.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, idx) => ChatBubble(message: messages[idx]),
    );
  }

  Widget _buildWelcomeSuggestions() {
    const prompts = [
      'Ringkas catatan penting saya',
      'Kapan jadwal UTS berlangsung?',
      'Ada pengumuman workshop atau maintenance?',
    ];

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
              children: prompts.map(_buildSuggestionChip).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSuggestionChip(String text) {
    return ActionChip(
      label: Text(text, style: const TextStyle(fontSize: 12)),
      onPressed: () => _submitText(text),
    );
  }

  Widget _buildInputBar(bool isStreaming) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('ai_prompt_field'),
                controller: _inputController,
                enabled: !isStreaming,
                textInputAction: TextInputAction.send,
                onSubmitted: _submitText,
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
              onPressed: isStreaming
                  ? null
                  : () => _submitText(_inputController.text),
              icon: isStreaming
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send),
            ),
          ],
        ),
      ),
    );
  }

  void _submitText(String value) {
    final trimmed = value.trim();
    _inputController.clear();
    ref.read(aiChatProvider.notifier).sendMessage(trimmed);
  }

  void _openSettingsDialog() {
    showDialog<void>(
      context: context,
      builder: (_) => const AiSettingsDialog(),
    );
  }
}
