import 'package:flutter/material.dart';
import 'package:notefy/storage.dart';
import 'package:notefy/detail.dart';
import 'package:notefy/note_lock.dart';
import 'package:notefy/theme.dart';

class ArchivedPage extends StatefulWidget {
  const ArchivedPage({super.key});
  @override
  State<ArchivedPage> createState() => _ArchivedPageState();
}

class _ArchivedPageState extends State<ArchivedPage> {
  late Future<List<Map<String, String>>> _notes = loadArchivedNotes();
  bool _busy = false;

  Future<void> _unarchive(Map<String, String> note) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await setArchived(note['path']!, false);
      if (mounted) setState(() => _notes = loadArchivedNotes());
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 19),
            content: Text('Could not unarchive note'),
          ),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Archived Notes')),
    body: FutureBuilder<List<Map<String, String>>>(
      future: _notes,
      builder: (context, snapshot) {
        if (snapshot.hasError)
          return const Center(child: Text('Could not load archive'));
        if (!snapshot.hasData)
          return const Center(child: CircularProgressIndicator());
        final notes = snapshot.data!;
        if (notes.isEmpty)
          return const Center(child: Text('No Archived Notes'));
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final note in notes)
              Card(
                child: ListTile(
                  leading: Icon(
                    isLocked(note)
                        ? Icons.lock_outline
                        : Icons.archive_outlined,
                  ),
                  title: Text(note['title']!),
                  subtitle: Text(formatDate(note['modified']!)),
                  trailing: IconButton(
                    tooltip: 'Unarchive Note',
                    icon: const Icon(Icons.unarchive_outlined),
                    onPressed: _busy ? null : () => _unarchive(note),
                  ),
                  onTap: _busy
                      ? null
                      : () async {
                          final deleted = await Navigator.push<bool>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => NoteDetail(note: note),
                            ),
                          );
                          if (!mounted) return;
                          setState(() => _notes = loadArchivedNotes());
                          if (deleted == true) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 19,
                                ),
                                content: const Text(
                                  'Note Moved to Recently Deleted',
                                ),
                                duration: const Duration(seconds: 5),
                                action: SnackBarAction(
                                  label: 'Undo',
                                  onPressed: () async {
                                    try {
                                      await undoDeletedNote(note['path']!);
                                      if (mounted)
                                        setState(
                                          () => _notes = loadArchivedNotes(),
                                        );
                                    } catch (_) {
                                      if (mounted)
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 16,
                                              vertical: 19,
                                            ),
                                            content: Text(
                                              'Could not restore note',
                                            ),
                                          ),
                                        );
                                    }
                                  },
                                ),
                              ),
                            );
                          }
                        },
                ),
              ),
          ],
        );
      },
    ),
  );
}
