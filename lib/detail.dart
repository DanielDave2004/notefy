import 'package:flutter/material.dart';
import 'package:notefy/edit.dart';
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
      final notes = await loadNotes();
      final updated = notes.where((n) => n['path'] == _note['path']).toList();
      if (!mounted) return;
      if (updated.isNotEmpty) {
        setState(() => _note = updated.first);
        if (ModalRoute.of(context)?.isCurrent == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Note updated')),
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
      title: 'Delete note?',
      message: '"${_note['title']}" will be removed from this device.',
      confirmText: 'Delete',
      icon: Icons.delete_outline,
    );

    if (confirm) {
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

  @override
  Widget build(BuildContext context) {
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
            onPressed: _edit,
          ),
          IconButton(
            tooltip: _isFavorite ? 'Remove from favorites' : 'Favorite',
            icon: Icon(
              _isFavorite ? Icons.star : Icons.star_border,
              color: _isFavorite ? scheme.secondary : null,
            ),
            onPressed: _toggleFavorite,
          ),
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.delete_outline),
            onPressed: _confirmDelete,
          ),
          const ThemeToggleButton(),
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

                // description
                SelectableText(
                  description.isEmpty ? 'No description' : description,
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.6,
                    color: description.isEmpty ? muted : null,
                    fontStyle: description.isEmpty
                        ? FontStyle.italic
                        : FontStyle.normal,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}