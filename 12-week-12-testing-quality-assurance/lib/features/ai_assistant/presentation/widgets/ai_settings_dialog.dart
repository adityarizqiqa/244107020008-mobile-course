import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/ai_providers.dart';

/// Dialog for managing the user's Gemini API key securely via Secure Storage.
class AiSettingsDialog extends ConsumerStatefulWidget {
  const AiSettingsDialog({super.key});

  @override
  ConsumerState<AiSettingsDialog> createState() => _AiSettingsDialogState();
}

class _AiSettingsDialogState extends ConsumerState<AiSettingsDialog> {
  late final TextEditingController _controller;
  bool _obscure = true;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggleObscure() => setState(() => _obscure = !_obscure);

  void _closeDialog() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    final keyState = ref.watch(apiKeyProvider);
    final existingKey = keyState.value;

    return AlertDialog(
      title: const Text('Pengaturan Gemini API Key'),
      content: _buildContent(existingKey),
      actions: _buildActions(existingKey),
    );
  }

  Widget _buildContent(String? existingKey) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Kunci API disimpan secara terenkripsi di perangkat '
          '(Flutter Secure Storage) dan tidak pernah di-hardcode.',
          style: TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('gemini_api_key_field'),
          controller: _controller,
          obscureText: _obscure,
          enableSuggestions: false,
          autocorrect: false,
          enableIMEPersonalizedLearning: false,
          decoration: InputDecoration(
            labelText: 'Gemini API Key',
            hintText: existingKey != null && existingKey.isNotEmpty
                ? 'Masukkan kunci baru untuk mengganti'
                : 'AIza...',
            errorText: _validationError,
            border: const OutlineInputBorder(),
            suffixIcon: IconButton(
              icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
              onPressed: _toggleObscure,
            ),
          ),
        ),
        if (existingKey != null && existingKey.isNotEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Status: API Key tersimpan aman.',
              style: TextStyle(fontSize: 12, color: Colors.green),
            ),
          ),
      ],
    );
  }

  List<Widget> _buildActions(String? existingKey) {
    return [
      if (existingKey != null && existingKey.isNotEmpty)
        TextButton(
          onPressed: _handleDelete,
          child: const Text('Hapus', style: TextStyle(color: Colors.red)),
        ),
      TextButton(onPressed: _closeDialog, child: const Text('Batal')),
      ElevatedButton(
        key: const Key('save_api_key_button'),
        onPressed: _handleSave,
        child: const Text('Simpan'),
      ),
    ];
  }

  Future<void> _handleSave() async {
    final failure = await ref
        .read(apiKeyProvider.notifier)
        .saveKey(_controller.text);

    if (!mounted) return;
    if (failure != null) {
      setState(() => _validationError = failure.message);
      return;
    }
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('API Key Gemini berhasil disimpan aman.')),
    );
  }

  Future<void> _handleDelete() async {
    final failure = await ref.read(apiKeyProvider.notifier).deleteKey();
    if (!mounted) return;
    if (failure != null) {
      setState(() => _validationError = failure.message);
      return;
    }
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('API Key Gemini dihapus.')));
  }
}
