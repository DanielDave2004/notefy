import 'package:flutter/material.dart';
import 'package:notefy/theme.dart';
import 'package:notefy/widgets.dart';

class SettingsPage extends StatelessWidget {
  final int noteCount;

  const SettingsPage({super.key, required this.noteCount});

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
                  mode == ThemeMode.dark ? 'On' : 'Off',
                  style: TextStyle(color: muted),
                ),
                value: mode == ThemeMode.dark,
                onChanged: (_) => toggleTheme(),
              );
            },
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
              '${noteCount}',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
          ),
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
              'Simple notes saved as text files on your phone.',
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
