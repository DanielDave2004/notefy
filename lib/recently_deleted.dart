import 'package:flutter/material.dart';
import 'package:notefy/storage.dart';
import 'package:notefy/theme.dart';
import 'package:notefy/widgets.dart';

class RecentlyDeletedPage extends StatefulWidget {
  const RecentlyDeletedPage({super.key});

  @override
  State<RecentlyDeletedPage> createState() => _RecentlyDeletedPageState();
}

class _RecentlyDeletedPageState extends State<RecentlyDeletedPage> {
  late Future<List<Map<String, String>>> _notes;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _notes = loadDeletedNotes();
  }

  Future<void> _action(Map<String, String> note, bool restore) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (!restore) {
        final confirmed = await showConfirmDialog(
          context,
          title: 'Delete Permanently?',
          message: 'This note cannot be recovered.',
          confirmText: 'Delete',
          icon: Icons.delete_forever_outlined,
        );
        if (!confirmed || !mounted) return;
      }
      if (restore) {
        await restoreDeletedNote(note['path']!);
      } else {
        await permanentlyDeleteNote(note['path']!);
      }
      if (!mounted) return;
      setState(() => _notes = loadDeletedNotes());
      _message(restore ? 'Note Restored' : 'Note Permanently Deleted');
    } catch (_) {
      if (mounted) _message('Could not complete the action');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String message) {
    if (ModalRoute.of(context)?.isCurrent != true) return;
    clearPageSnackBars(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 19),
        content: Text(message),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Recently Deleted')),
      body: SafeArea(
        child: FutureBuilder<List<Map<String, String>>>(
          future: _notes,
          builder: (context, snapshot) {
            if (snapshot.hasError)
              return const Center(child: Text('Could not load deleted notes'));
            if (!snapshot.hasData)
              return const Center(child: CircularProgressIndicator());
            final notes = snapshot.data!;
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Deleted notes are kept for 30 days.',
                  style: TextStyle(color: mutedColorOf(context)),
                ),
                const SizedBox(height: 16),
                if (notes.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: Text('No Deleted Notes')),
                  ),
                for (final note in notes)
                  Card(
                    child: ListTile(
                      title: Text(
                        note['title']!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text('Deleted ${formatDate(note['deleted']!)}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Restore',
                            icon: const Icon(Icons.restore),
                            onPressed: _busy ? null : () => _action(note, true),
                          ),
                          IconButton(
                            tooltip: 'Delete Permanently',
                            icon: const Icon(Icons.delete_forever_outlined),
                            onPressed: _busy
                                ? null
                                : () => _action(note, false),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
