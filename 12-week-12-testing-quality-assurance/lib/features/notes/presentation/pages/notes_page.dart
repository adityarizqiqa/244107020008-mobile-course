import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/format.dart';
import '../../../../core/security/security_logger.dart';
import '../../../../core/telemetry/telemetry_service.dart';
import '../../domain/entities/note.dart';
import '../providers/notes_providers.dart';

class NotesPage extends ConsumerStatefulWidget {
  const NotesPage({super.key});

  @override
  ConsumerState<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends ConsumerState<NotesPage> {
  late final TextEditingController _searchController;
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _openAiChat() {
    ref
        .read(telemetryServiceProvider)
        .logEvent('ai_assistant_opened', parameters: {'screen_name': 'notes'});
    context.push('/ai-chat');
  }

  void _refreshNotes() {
    ref.invalidate(notesProvider);
    ref.invalidate(dirtyCountProvider);
  }

  void _onSearchChanged(String value) {
    ref.read(searchQueryProvider.notifier).setQuery(value);
  }

  void _clearSearch() {
    _searchController.clear();
    ref.read(searchQueryProvider.notifier).clear();
  }

  void _openCreateDialog() => _showNoteDialog();

  @override
  Widget build(BuildContext context) {
    ref.listen<String>(searchQueryProvider, (_, next) {
      if (_searchController.text != next) {
        _searchController.text = next;
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Track Notes'),
        actions: [
          IconButton(
            key: const Key('open_ai_chat_button'),
            tooltip: 'Asisten Kampus AI',
            icon: const Icon(Icons.auto_awesome),
            onPressed: _openAiChat,
          ),
          _DirtySyncActionButton(onSync: _handleSync),
          IconButton(
            key: const Key('notes_refresh_button'),
            tooltip: 'Muat Ulang',
            icon: const Icon(Icons.refresh),
            onPressed: _refreshNotes,
          ),
          if (kEnableTelemetryTest)
            PopupMenuButton<String>(
              key: const Key('beta_telemetry_menu'),
              tooltip: 'Uji Telemetry Beta',
              icon: const Icon(Icons.bug_report_outlined),
              onSelected: _handleTelemetryTestAction,
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: 'analytics',
                  child: Text('Kirim Event Analytics Beta'),
                ),
                PopupMenuItem(
                  value: 'non_fatal',
                  child: Text('Simulasi Error Non-Fatal'),
                ),
                PopupMenuItem(
                  value: 'fatal',
                  child: Text('Simulasi Crash Fatal (Uji)'),
                ),
              ],
            ),
        ],
      ),
      body: Column(
        children: [
          _NotesSearchBar(
            controller: _searchController,
            onChanged: _onSearchChanged,
            onClear: _clearSearch,
          ),
          Expanded(
            child: _NotesListBody(
              scrollController: _scrollController,
              onRefresh: _refreshList,
              onClearSearch: _clearSearch,
              onEditNote: _showEditDialog,
              onDeleteNote: _confirmDelete,
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add_note_fab'),
        onPressed: _openCreateDialog,
        icon: const Icon(Icons.add),
        label: const Text('Tambah Catatan'),
      ),
    );
  }

  Future<void> _refreshList() async {
    ref.invalidate(notesProvider);
    ref.invalidate(dirtyCountProvider);
  }

  void _showEditDialog(Note note) => _showNoteDialog(note: note);

  Future<void> _handleSync() async {
    final messenger = ScaffoldMessenger.of(context);
    final telemetry = ref.read(telemetryServiceProvider);
    try {
      final syncResult = await ref.read(syncNotesUseCaseProvider).call();
      if (syncResult.failure != null) {
        await telemetry.logEvent(
          'notes_synced',
          parameters: {'screen_name': 'notes', 'status': 'failure'},
        );
        messenger.showSnackBar(
          SnackBar(content: Text(syncResult.failure!.message)),
        );
        return;
      }
      await telemetry.logEvent(
        'notes_synced',
        parameters: {'screen_name': 'notes', 'status': 'success'},
      );
      ref.invalidate(notesProvider);
      ref.invalidate(dirtyCountProvider);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${syncResult.syncedCount} catatan berhasil disinkronkan!',
          ),
        ),
      );
    } catch (e, stack) {
      await telemetry.logEvent(
        'notes_synced',
        parameters: {'screen_name': 'notes', 'status': 'failure'},
      );
      await telemetry.recordNonFatalError(
        e,
        stack,
        reason: 'notes_sync_unexpected_error',
      );
      logDebugRedacted('Notes sync failed: $e', name: 'notes.sync');
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Gagal sinkronisasi catatan. Silakan coba lagi.'),
        ),
      );
    }
  }

  Future<void> _handleTelemetryTestAction(String action) async {
    final messenger = ScaffoldMessenger.of(context);
    final telemetry = ref.read(telemetryServiceProvider);
    switch (action) {
      case 'analytics':
        await telemetry.logEvent(
          'beta_feedback_sent',
          parameters: {
            'screen_name': 'notes',
            'feedback_type': 'telemetry_check',
          },
        );
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Event beta_feedback_sent dikirim (non-PII).'),
          ),
        );
      case 'non_fatal':
        try {
          throw StateError('Simulasi error non-fatal beta (Minggu 14)');
        } catch (error, stack) {
          await telemetry.recordNonFatalError(
            error,
            stack,
            reason: 'beta_telemetry_verification',
          );
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Error non-fatal tercatat ke Crashlytics.'),
            ),
          );
        }
      case 'fatal':
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Konfirmasi Uji Crash Fatal'),
            content: const Text(
              'Hanya jalankan pada perangkat uji untuk memverifikasi laporan Crashlytics.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Picu Crash'),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          telemetry.triggerTestCrash();
        }
    }
  }

  Future<void> _showNoteDialog({Note? note}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _NoteEditorDialog(
        note: note,
        onSubmit: (title, body) => _submitNote(note, title, body),
      ),
    );
    if (saved == true) {
      ref.invalidate(notesProvider);
      ref.invalidate(dirtyCountProvider);
    }
  }

  Future<String?> _submitNote(Note? note, String title, String body) async {
    try {
      final result = note != null
          ? await ref
                .read(updateNoteUseCaseProvider)
                .call(id: note.id!, title: title, body: body)
          : await ref
                .read(addNoteUseCaseProvider)
                .call(title: title, body: body);

      return result.failure?.message;
    } catch (e) {
      return e.toString();
    }
  }

  void _confirmDelete(Note note) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Catatan?'),
        content: Text('Yakin ingin menghapus "${note.title}"?'),
        actions: [
          TextButton(
            key: const Key('cancel_delete_button'),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            key: const Key('confirm_delete_button'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(ctx);
              await _executeDelete(note.id!);
            },
            child: const Text('Hapus', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _executeDelete(int id) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await ref.read(deleteNoteUseCaseProvider).call(id);
      if (result.failure != null) {
        messenger.showSnackBar(
          SnackBar(content: Text(result.failure!.message)),
        );
        return;
      }
      ref.invalidate(notesProvider);
      ref.invalidate(dirtyCountProvider);
      messenger.showSnackBar(
        const SnackBar(content: Text('Catatan berhasil dihapus')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Gagal menghapus catatan: $e')),
      );
    }
  }
}

class _DirtySyncActionButton extends ConsumerWidget {
  const _DirtySyncActionButton({required this.onSync});

  final VoidCallback onSync;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dirtyCount = ref.watch(
      dirtyCountProvider.select((asyncVal) => asyncVal.value ?? 0),
    );

    return IconButton(
      key: const Key('notes_sync_button'),
      tooltip: 'Sinkronisasi Catatan',
      icon: Badge(
        isLabelVisible: dirtyCount > 0,
        label: Text('$dirtyCount'),
        child: const Icon(Icons.sync),
      ),
      onPressed: onSync,
    );
  }
}

class _NotesSearchBar extends ConsumerWidget {
  const _NotesSearchBar({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasQuery = ref.watch(searchQueryProvider.select((q) => q.isNotEmpty));

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: TextField(
        key: const Key('notes_search_field'),
        controller: controller,
        decoration: InputDecoration(
          hintText: 'Cari catatan berdasarkan judul...',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: hasQuery
              ? IconButton(
                  key: const Key('notes_search_clear_button'),
                  icon: const Icon(Icons.clear),
                  onPressed: onClear,
                )
              : null,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
        ),
        onChanged: onChanged,
      ),
    );
  }
}

class _NotesListBody extends ConsumerWidget {
  const _NotesListBody({
    required this.scrollController,
    required this.onRefresh,
    required this.onClearSearch,
    required this.onEditNote,
    required this.onDeleteNote,
  });

  final ScrollController scrollController;
  final Future<void> Function() onRefresh;
  final VoidCallback onClearSearch;
  final ValueChanged<Note> onEditNote;
  final ValueChanged<Note> onDeleteNote;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notesState = ref.watch(filteredNotesProvider);
    final query = ref.watch(searchQueryProvider);

    return notesState.when(
      loading: () => const Center(
        key: Key('notes_loading_indicator'),
        child: RepaintBoundary(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Center(
        key: const Key('notes_error_view'),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.red),
              const SizedBox(height: 12),
              Text(
                'Terjadi Kesalahan:\n$e',
                key: const Key('notes_error_text'),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                key: const Key('notes_retry_button'),
                onPressed: onRefresh,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      ),
      data: (notes) {
        if (notes.isEmpty) {
          return query.trim().isNotEmpty
              ? _SearchEmptyState(query: query, onClear: onClearSearch)
              : const _InitialEmptyState();
        }
        return RefreshIndicator(
          onRefresh: onRefresh,
          child: ListView.builder(
            controller: scrollController,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            itemCount: notes.length,
            itemBuilder: (_, index) {
              final note = notes[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: RepaintBoundary(
                  child: _NoteCard(
                    key: ValueKey(note.id ?? '${note.title}-$index'),
                    note: note,
                    onEdit: onEditNote,
                    onDelete: onDeleteNote,
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _SearchEmptyState extends StatelessWidget {
  const _SearchEmptyState({required this.query, required this.onClear});

  final String query;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const Key('notes_search_empty_state'),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off_rounded, size: 64, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          const Text(
            'Tidak ada catatan ditemukan',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Tidak ada hasil untuk "$query"',
            style: const TextStyle(fontSize: 13, color: Colors.grey),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            key: const Key('notes_reset_search_button'),
            onPressed: onClear,
            icon: const Icon(Icons.clear, size: 16),
            label: const Text('Reset Pencarian'),
          ),
        ],
      ),
    );
  }
}

class _InitialEmptyState extends StatelessWidget {
  const _InitialEmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const Key('notes_initial_empty_state'),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.note_alt_outlined, size: 64, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          const Text(
            'Belum ada catatan.',
            style: TextStyle(fontSize: 16, color: Colors.grey),
          ),
          const SizedBox(height: 8),
          const Text(
            'Tekan tombol + di bawah untuk menambah catatan baru.',
            style: TextStyle(fontSize: 13, color: Colors.grey),
          ),
        ],
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({
    super.key,
    required this.note,
    required this.onEdit,
    required this.onDelete,
  });

  final Note note;
  final ValueChanged<Note> onEdit;
  final ValueChanged<Note> onDelete;

  static const List<PopupMenuEntry<String>> _menuItems = [
    PopupMenuItem(
      key: Key('note_edit_menu_item'),
      value: 'edit',
      child: Text('Edit'),
    ),
    PopupMenuItem(
      key: Key('note_delete_menu_item'),
      value: 'delete',
      child: Text('Hapus', style: TextStyle(color: Colors.red)),
    ),
  ];

  void _onMenuSelected(String value) {
    if (value == 'edit') onEdit(note);
    if (value == 'delete') onDelete(note);
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        title: Text(
          note.title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (note.body.isNotEmpty)
              Text(note.body, maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 4),
            Text(
              formatRelativeDate(note.updatedAt),
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
        trailing: PopupMenuButton<String>(
          key: Key('note_menu_${note.id ?? note.title}'),
          onSelected: _onMenuSelected,
          itemBuilder: (_) => _menuItems,
        ),
      ),
    );
  }
}

/// Stateful dialog ensuring title & body TextEditingControllers are always disposed.
class _NoteEditorDialog extends StatefulWidget {
  const _NoteEditorDialog({required this.note, required this.onSubmit});

  final Note? note;
  final Future<String?> Function(String title, String body) onSubmit;

  @override
  State<_NoteEditorDialog> createState() => _NoteEditorDialogState();
}

class _NoteEditorDialogState extends State<_NoteEditorDialog> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _bodyCtrl;
  bool _submitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.note?.title ?? '');
    _bodyCtrl = TextEditingController(text: widget.note?.body ?? '');
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });
    final error = await widget.onSubmit(_titleCtrl.text, _bodyCtrl.text);
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _submitting = false;
        _errorMessage = error;
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  void _handleCancel() => Navigator.of(context).pop(false);

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.note != null;
    return AlertDialog(
      key: const Key('note_editor_dialog'),
      title: Text(isEditing ? 'Edit Catatan' : 'Tambah Catatan Baru'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            key: const Key('note_title_field'),
            controller: _titleCtrl,
            decoration: InputDecoration(
              labelText: 'Judul',
              errorText: _errorMessage,
            ),
            onChanged: (_) {
              if (_errorMessage != null) {
                setState(() => _errorMessage = null);
              }
            },
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('note_body_field'),
            controller: _bodyCtrl,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Isi'),
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              _errorMessage!,
              key: const Key('note_dialog_error_text'),
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          key: const Key('note_cancel_button'),
          onPressed: _handleCancel,
          child: const Text('Batal'),
        ),
        ElevatedButton(
          key: const Key('note_submit_button'),
          onPressed: _submitting ? null : _handleSave,
          child: Text(isEditing ? 'Simpan' : 'Tambah'),
        ),
      ],
    );
  }
}
