import 'package:flutter/material.dart';
import 'package:notefy/theme.dart';
import 'package:notefy/storage.dart';
import 'package:notefy/note_transfer.dart';
import 'package:notefy/widgets.dart';

class SettingsPage extends StatefulWidget {
  final int noteCount;

  final ValueChanged<bool> onBusyChanged;
  final Future<void> Function() onRestored;
  final Future<void> Function() onOpenTrash;
  final Future<void> Function() onImport;
  final Future<void> Function() onOpenArchive;

  const SettingsPage({
    super.key,
    required this.noteCount,
    required this.onBusyChanged,
    required this.onRestored,
    required this.onOpenTrash,
    required this.onImport,
    required this.onOpenArchive,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _busy = false;

  void _message(String text) {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    clearPageSnackBars(context);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _backup(bool restore) async {
    if (_busy) return;
    setState(() => _busy = true);
    widget.onBusyChanged(true);
    try {
      if (restore) {
        final content = await pickBackup();
        if (content == null || !mounted) return;
        final ok = await showConfirmDialog(
          context,
          title: 'Restore Backup?',
          message:
              'Import notes without replacing existing notes. Theme and view preferences will be restored.',
          confirmText: 'Restore',
          icon: Icons.restore,
        );
        if (!ok || !mounted) return;
        final count = await restoreBackup(content);
        await widget.onRestored();
        _message('$count notes imported');
      } else {
        if (await exportBackup()) _message('Backup Saved');
      }
    } catch (_) {
      _message(restore ? 'Could not restore backup' : 'Could not save backup');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        widget.onBusyChanged(false);
      }
    }
  }

  Widget _label(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 12, 6, 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: mutedColorOf(context),
        ),
      ),
    );
  }

  Widget _card(BuildContext context, List<Widget> children) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColorOf(context)),
      ),
      child: Column(children: children),
    );
  }

  @override
  Widget build(BuildContext context) {
    final muted = mutedColorOf(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        _label(context, 'Appearance'),
        _card(context, [
          // LIGHT / DARK
          ValueListenableBuilder<ThemeMode>(
            valueListenable: themeNotifier,
            builder: (context, mode, _) {
              return SwitchListTile(
                secondary: const Icon(Icons.dark_mode_outlined),
                title: const Text(
                  'Dark Mode',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  mode == ThemeMode.system
                      ? 'Following device'
                      : mode == ThemeMode.dark
                      ? 'On'
                      : 'Off',
                  style: TextStyle(color: muted),
                ),
                value: Theme.of(context).brightness == Brightness.dark,
                onChanged: _busy ? null : (_) => toggleTheme(),
              );
            },
          ),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: themeNotifier,
            builder: (context, mode, _) => SwitchListTile(
              secondary: const Icon(Icons.phone_android),
              title: const Text('System Theme'),
              subtitle: const Text('Follow device appearance'),
              value: mode == ThemeMode.system,
              onChanged: _busy
                  ? null
                  : (value) => setThemeMode(
                      value
                          ? ThemeMode.system
                          : (Theme.of(context).brightness == Brightness.dark
                                ? ThemeMode.dark
                                : ThemeMode.light),
                    ),
            ),
          ),
        ]),
        _label(context, 'Storage'),
        _card(context, [
          ListTile(
            leading: const Icon(Icons.description_outlined),
            title: const Text(
              'Saved Notes',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            trailing: Text(
              '${widget.noteCount}',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
          ),
        ]),
        _label(context, 'Data Management'),
        _card(context, [
          ListTile(
            leading: const Icon(Icons.archive_outlined),
            title: const Text('Archived Notes'),
            onTap: _busy ? null : widget.onOpenArchive,
          ),
          ListTile(
            leading: const Icon(Icons.file_open_outlined),
            title: const Text('Import TXT'),
            onTap: _busy ? null : widget.onImport,
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: const Text('Recently Deleted'),
            subtitle: const Text('Recover notes within 30 days'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _busy ? null : widget.onOpenTrash,
          ),
          Divider(height: 1, color: borderColorOf(context)),
          ListTile(
            leading: const Icon(Icons.download_outlined),
            title: const Text('Backup Notes'),
            subtitle: const Text('Save notes and preferences as JSON'),
            onTap: _busy ? null : () => _backup(false),
          ),
          Divider(height: 1, color: borderColorOf(context)),
          ListTile(
            leading: const Icon(Icons.upload_file),
            title: const Text('Restore Backup'),
            subtitle: const Text('Import notes from a backup file'),
            onTap: _busy ? null : () => _backup(true),
          ),
          if (_busy) const LinearProgressIndicator(),
        ]),
        _label(context, 'About'),
        _card(context, [
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text(
              'Notefy 1.0.0',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              'Offline note-taking',
              style: TextStyle(color: muted),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showInfoDialog(context),
          ),
          Divider(height: 1, color: borderColorOf(context)),
          ListTile(
            leading: const Icon(Icons.code),
            title: const Text(
              'Developed by',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              'Daniel Dave M. Umali',
              style: TextStyle(color: muted),
            ),
          ),
        ]),
      ],
    );
  }
}
