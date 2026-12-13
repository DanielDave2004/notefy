import 'package:notefy/rich_note.dart';
import 'package:notefy/note_format.dart';
import 'package:notefy/note_lock.dart';
import 'package:flutter/material.dart';
import 'package:notefy/edit.dart';
import 'package:notefy/note_transfer.dart';
import 'package:notefy/storage.dart';
import 'package:notefy/theme.dart';
import 'package:notefy/widgets.dart';

class NoteDetail extends StatefulWidget {
  final Map<String, String> note;

  const NoteDetail({super.key, required this.note});

  @override
  State<NoteDetail> createState() => _NoteDetailState();
}

class _NoteDetailState extends State<NoteDetail> {
  late Map<String, String> _note;

  bool _busy = false;

  Future<void> _action(String action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (action == 'pin') {
        await togglePin(_note['path']!);
        if (mounted)
          setState(
            () => _note = {
              ..._note,
              'pinned': _note['pinned'] == '1' ? '0' : '1',
            },
          );
      } else if (action == 'archive') {
        await setArchived(_note['path']!, _note['archived'] != '1');
        if (mounted) Navigator.pop(context, false);
      } else if (action == 'duplicate') {
        await saveButton(
          '${_note['title']} (Copy)',
          _note['description'] ?? '',
        );
        _message('Note Duplicated');
      } else if (action == 'lock') {
        final password = await requestPassword(context, creating: true);
        if (password == null || !mounted) return;
        await lockNote(_note, password);
        if (mounted) Navigator.pop(context, false);
      } else if (action == 'pdf') {
        if (await exportPdf(_note)) _message('Note Exported');
      } else if (action == 'share') {
        await shareNote(_note);
      } else if (action == 'export') {
        if (await exportNote(_note)) _message('Note Exported');
      } else if (action == 'delete') {
        await _confirmDelete();
      }
    } catch (_) {
      _message('Could not complete the action');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String text) {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    clearPageSnackBars(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 19),
        content: Text(text),
      ),
    );
  }

  bool get _isFavorite => _note['favorite'] == '1';

  @override
  void initState() {
    super.initState();
    _note = widget.note;
  }

  // ===== UPDATE =====
  Future<void> _edit() async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => EditNote(note: _note)),
    );

    if (changed == true) {
      // re-read the file so the screen shows the new text
      final notes = [...await loadNotes(), ...await loadArchivedNotes()];
      final updated = notes.where((n) => n['path'] == _note['path']).toList();
      if (!mounted) return;
      if (updated.isNotEmpty) {
        setState(() => _note = updated.first);
        if (ModalRoute.of(context)?.isCurrent == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 19),
              content: Text('Note Updated'),
            ),
          );
        }
      }
    }
  }

  // ===== FAVORITE =====
  Future<void> _toggleFavorite() async {
    await toggleFavorite(_note['path']!);
    if (!mounted) return;
    setState(() {
      _note = {..._note, 'favorite': _isFavorite ? '0' : '1'};
    });
  }

  // ===== DELETE =====
  Future<void> _confirmDelete() async {
    final confirm = await showConfirmDialog(
      context,
      title: 'Delete Note?',
      message: '"${_note['title']}" will move to Recently Deleted for 30 days.',
      confirmText: 'Delete',
      icon: Icons.delete_outline,
    );

    if (confirm && mounted) {
      await deleteNote(_note['path']!);
      if (!mounted) return;
      Navigator.pop(context, true); // true = deleted, the list shows a message
    }
  }

  int _wordCount(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return 0;
    return trimmed.split(RegExp(r'\s+')).length;
  }

  Widget _lockedScreen() {
    final scheme = Theme.of(context).colorScheme;
    final muted = mutedColorOf(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Locked Note'),
        actions: const [ThemeToggleButton()],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: borderColorOf(context)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          color: selectedTintOf(context),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Icon(
                          Icons.lock_outline,
                          size: 38,
                          color: selectedColorOf(context),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'This Note Is Locked',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Enter your password to view its contents. Your note stays locked when you close it.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: muted, height: 1.5),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: _busy ? null : () => _unlock(false),
                      icon: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.lock_open_outlined),
                      label: const Text('Unlock Note'),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _unlock(true),
                      icon: const Icon(Icons.lock_open_outlined),
                      label: const Text('Remove Lock'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        foregroundColor: selectedColorOf(context),
                        side: BorderSide(color: borderColorOf(context)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: _busy ? null : _confirmDelete,
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Delete Note'),
                      style: TextButton.styleFrom(
                        foregroundColor: scheme.error,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _unlock(bool remove) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final password = await requestPassword(context, creating: false);
      if (password == null || !mounted) return;
      if (remove) {
        final ok = await showConfirmDialog(
          context,
          title: 'Remove Lock?',
          message: 'This note will be stored as ordinary text again.',
          confirmText: 'Remove',
        );
        if (!ok || !mounted) return;
        await removeNoteLock(_note, password);
        if (mounted) Navigator.pop(context, false);
      } else {
        final plain = await decryptNote(_note, password);
        if (!mounted) return;
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => Scaffold(
              appBar: AppBar(
                title: const Text('Protected Note'),
                actions: const [ThemeToggleButton()],
              ),
              body: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 12, 22, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        plain['title']!,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Icon(Icons.lock_outline, size: 16),
                          const SizedBox(width: 6),
                          Text(
                            'Read-only · Protected',
                            style: TextStyle(
                              color: mutedColorOf(context),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Divider(color: borderColorOf(context)),
                      const SizedBox(height: 12),
                      FormattedNote(plain['description'] ?? ''),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }
    } catch (_) {
      _message('Could not unlock note. Check the password.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLocked(_note)) return _lockedScreen();
    final scheme = Theme.of(context).colorScheme;
    final description = _note['description'] ?? '';
    final muted = mutedColorOf(context);
    final words = _wordCount(plainNoteText(description));

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined),
            onPressed: _busy ? null : _edit,
          ),
          IconButton(
            tooltip: _isFavorite ? 'Remove from Favorites' : 'Favorite',
            icon: Icon(
              _isFavorite ? Icons.star : Icons.star_border,
              color: _isFavorite ? scheme.secondary : null,
            ),
            onPressed: _busy ? null : _toggleFavorite,
          ),
          const ThemeToggleButton(),
          PopupMenuButton<String>(
            tooltip: 'Note Actions',
            enabled: !_busy,
            onSelected: _action,
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'delete', child: Text('Delete Note')),
              PopupMenuItem(
                value: 'pin',
                child: Text(_note['pinned'] == '1' ? 'Unpin Note' : 'Pin Note'),
              ),
              PopupMenuItem(
                value: 'archive',
                child: Text(
                  _note['archived'] == '1' ? 'Unarchive Note' : 'Archive Note',
                ),
              ),
              const PopupMenuItem(
                value: 'duplicate',
                child: Text('Duplicate Note'),
              ),
              const PopupMenuItem(value: 'lock', child: Text('Lock Note')),
              const PopupMenuItem(value: 'share', child: Text('Share Note')),
              const PopupMenuItem(value: 'export', child: Text('Export TXT')),
              const PopupMenuItem(value: 'pdf', child: Text('Export PDF')),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 32),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // title
                SelectableText(
                  _note['title'] ?? '',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 14),

                // accent bar + word count
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 4,
                      decoration: BoxDecoration(
                        color: scheme.secondary,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      words == 1 ? '1 word' : '$words words',
                      style: TextStyle(fontSize: 13, color: muted),
                    ),
                  ],
                ),
                const SizedBox(height: 22),

                Text(
                  'Created: ${formatDate(_note['created'] ?? '')}',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
                Text(
                  'Modified: ${formatDate(_note['modified'] ?? '')}',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
                const SizedBox(height: 18),
                if (plainNoteText(description).isEmpty)
                  Text('No description', style: TextStyle(color: muted))
                else
                  FormattedNote(description),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
