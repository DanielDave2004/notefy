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
      } else if (action == 'theme') {
        await toggleTheme();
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
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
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
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Note Updated')));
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
    return Scaffold(
      appBar: AppBar(title: const Text('Locked Note')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, size: 54),
              const SizedBox(height: 16),
              const Text('This note is password protected.'),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _busy ? null : () => _unlock(false),
                child: const Text('View Note'),
              ),
              TextButton(
                onPressed: _busy ? null : () => _unlock(true),
                child: const Text('Remove Lock'),
              ),
              TextButton(
                onPressed: _busy ? null : _confirmDelete,
                child: const Text('Delete Note'),
              ),
              if (_busy) const CircularProgressIndicator(),
            ],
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
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(plain['title']!),
            content: SingleChildScrollView(
              child: FormattedNote(plain['description'] ?? ''),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Close'),
              ),
            ],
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
    final words = _wordCount(description);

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
          PopupMenuButton<String>(
            tooltip: 'Note Actions',
            enabled: !_busy,
            onSelected: _action,
            itemBuilder: (_) => [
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
              const PopupMenuItem(value: 'pdf', child: Text('Export PDF')),
              const PopupMenuItem(value: 'share', child: Text('Share Note')),
              const PopupMenuItem(value: 'export', child: Text('Export TXT')),
              const PopupMenuItem(
                value: 'theme',
                child: Text('Toggle Dark Mode'),
              ),
              const PopupMenuItem(value: 'delete', child: Text('Delete Note')),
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
                if (description.isEmpty)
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
