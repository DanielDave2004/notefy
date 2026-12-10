import 'package:flutter/material.dart';
import 'package:notefy/detail.dart';
import 'package:notefy/edit.dart';
import 'package:notefy/settings.dart';
import 'package:notefy/storage.dart';
import 'package:notefy/theme.dart';
import 'package:notefy/widgets.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // load the saved light/dark mode
  final isDark = await loadIsDark();
  themeNotifier.value = isDark ? ThemeMode.dark : ThemeMode.light;

  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, mode, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Notefy',
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: mode,
          scaffoldMessengerKey: pageSnackBarKey,
          navigatorObservers: [pageSnackBarObserver],
          home: const myHomePage(),
        );
      },
    );
  }
}

// ignore: camel_case_types
class myHomePage extends StatefulWidget {
  const myHomePage({super.key});

  @override
  // ignore: library_private_types_in_public_api
  _MainState createState() => _MainState();
}

class _MainState extends State<myHomePage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, String>> _notes = [];
  String _query = '';
  bool _loading = true;
  int _tab = 0; // 0 = Notes, 1 = Favorites, 2 = Settings

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ===== READ (all notes) =====
  Future<void> _refresh() async {
    final notes = await loadNotes();
    if (!mounted) return;
    setState(() {
      _notes = notes;
      _loading = false;
    });
  }

  int get _favoriteCount => _notes.where((n) => n['favorite'] == '1').length;

  // notes shown in the list (depends on the tab and the search text)
  List<Map<String, String>> get _visibleNotes {
    Iterable<Map<String, String>> list = _notes;

    if (_tab == 1) {
      list = list.where((n) => n['favorite'] == '1');
    }

    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      list = list.where((n) {
        return (n['title'] ?? '').toLowerCase().contains(q) ||
            (n['description'] ?? '').toLowerCase().contains(q);
      });
    }
    return list.toList();
  }

  void _goTo(int index) {
    if (index != _tab) clearPageSnackBars(context);
    _searchController.clear();
    setState(() {
      _tab = index;
      _query = '';
    });
  }

  void _openDrawer() {
    _scaffoldKey.currentState?.openDrawer();
  }

  // ===== CREATE =====
  Future<void> _addNote() async {
    final sourceTab = _tab;
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => const EditNote()),
    );
    await _refresh();
    if (saved == true && mounted && _tab == sourceTab &&
        ModalRoute.of(context)?.isCurrent == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Note saved')),
      );
    }
  }

  // ===== READ (description) / UPDATE / DELETE happen in the detail screen =====
  Future<void> _openNote(Map<String, String> note) async {
    final sourceTab = _tab;
    final deleted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => NoteDetail(note: note)),
    );
    await _refresh();
    if (deleted == true && mounted && _tab == sourceTab &&
        ModalRoute.of(context)?.isCurrent == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Note deleted')),
      );
    }
  }

  // ===== FAVORITE =====
  Future<void> _toggleFavorite(Map<String, String> note) async {
    await toggleFavorite(note['path']!);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      drawer: _buildDrawer(context),

      // ===== APP BAR: menu + "Notefy" + info =====
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Menu',
          icon: const Icon(Icons.menu),
          onPressed: _openDrawer,
        ),
        title: const Text(
          'Notefy',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22),
        ),
        actions: [
          IconButton(
            tooltip: 'About Notefy',
            icon: const Icon(Icons.info_outline),
            onPressed: () => showInfoDialog(context),
          ),
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: borderColorOf(context)),
        ),
      ),

      floatingActionButton: _tab == 2
          ? null
          : FloatingActionButton.extended(
              onPressed: _addNote,
              icon: const Icon(Icons.add),
              label: const Text('New Note'),
            ),
      bottomNavigationBar: _buildBottomNav(context),

      // ===== BODY: search bar + list (or settings) =====
      body: Column(
        children: [
          if (_tab != 2) _buildSearch(context),
          Expanded(
            child: _tab == 2
                ? SettingsPage(noteCount: _notes.length)
                : _buildNotesTab(context),
          ),
        ],
      ),
    );
  }

  // ===== SEARCH BAR (inside the body) =====
  Widget _buildSearch(BuildContext context) {
    OutlineInputBorder pill(Color color, double width) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: BorderSide(color: color, width: width),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: TextField(
        controller: _searchController,
        textInputAction: TextInputAction.search,
        onChanged: (value) => setState(() => _query = value.trim()),
        decoration: InputDecoration(
          hintText: _tab == 0 ? 'Search notes' : 'Search favorites',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _query = '');
                  },
                ),
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          border: pill(borderColorOf(context), 1),
          enabledBorder: pill(borderColorOf(context), 1),
          focusedBorder: pill(Theme.of(context).colorScheme.secondary, 2),
        ),
      ),
    );
  }

  // ===== NOTES / FAVORITES TAB =====
  Widget _buildNotesTab(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final visible = _visibleNotes;
    final favoritesTab = _tab == 1;
    final muted = mutedColorOf(context);

    Widget content;
    if (_notes.isEmpty) {
      content = _emptyState(
        context,
        Icons.edit_note,
        'No notes yet',
        'Tap "New Note" to write your first one.',
      );
    } else if (favoritesTab && _favoriteCount == 0) {
      content = _emptyState(
        context,
        Icons.star_border,
        'No favorites yet',
        'Tap the star on a note to keep it here.',
      );
    } else if (visible.isEmpty) {
      content = _emptyState(
        context,
        Icons.search_off,
        'No matches',
        'Try a different word.',
      );
    } else {
      content = ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        itemCount: visible.length,
        itemBuilder: (context, index) {
          final note = visible[index];
          return _NoteCard(
            note: note,
            onTap: () => _openNote(note),
            onFavorite: () => _toggleFavorite(note),
          );
        },
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 4, 22, 8),
          child: Row(
            children: [
              Text(
                favoritesTab ? 'Favorites' : 'All notes',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              Text(
                visible.length == 1 ? '1 note' : '${visible.length} notes',
                style: TextStyle(fontSize: 13, color: muted),
              ),
            ],
          ),
        ),
        Expanded(child: content),
      ],
    );
  }

  Widget _emptyState(
    BuildContext context,
    IconData icon,
    String title,
    String message,
  ) {
    final scheme = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: borderColorOf(context)),
              ),
              child: Icon(icon, size: 42, color: scheme.secondary),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: mutedColorOf(context)),
            ),
          ],
        ),
      ),
    );
  }

  // ===== BOTTOM NAVIGATION =====
  Widget _buildBottomNav(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: borderColorOf(context))),
      ),
      child: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _goTo,
        destinations: const [
          NavigationDestination(
            icon: NoteIcon(),
            selectedIcon: NoteIcon(),
            label: 'Notes',
          ),
          NavigationDestination(
            icon: Icon(Icons.star_outline),
            selectedIcon: Icon(Icons.star),
            label: 'Favorites',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }

  // ===== DRAWER =====
  Widget _buildDrawer(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final scheme = Theme.of(context).colorScheme;

    // a deeper shade of the theme color, so the white icon is easy to see
    final primaryHsl = HSLColor.fromColor(scheme.primary);
    final iconTileColor = primaryHsl
        .withLightness(primaryHsl.lightness.clamp(0.0, 0.34).toDouble())
        .toColor();

    return Drawer(
      child: Column(
        children: [
          // header with a note icon
          Container(
            width: double.infinity,
            color: scheme.primary,
            padding: EdgeInsets.fromLTRB(20, top + 24, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // white note icon on a colored background, with a white outline
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.white, width: 3),
                    borderRadius: BorderRadius.circular(23),
                  ),
                  child: ImagePlaceholder(
                    width: 72,
                    height: 72,
                    radius: 20, // smooth, rounded corners
                    iconSize: 44,
                    background: iconTileColor,
                    iconColor: Colors.white,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Notefy',
                  style: TextStyle(
                    color: scheme.onPrimary,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_notes.length} notes  ·  $_favoriteCount favorites',
                  style: TextStyle(color: scheme.onPrimary, fontSize: 13),
                ),
              ],
            ),
          ),

          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                _drawerItem(
                  context,
                  const NoteIcon(),
                  'Notes',
                  0,
                  count: _notes.length,
                ),
                _drawerItem(
                  context,
                  const Icon(Icons.star_outline),
                  'Favorites',
                  1,
                  count: _favoriteCount,
                ),
                _drawerItem(context, const Icon(Icons.settings_outlined), 'Settings', 2),
                const Divider(height: 24),
                ValueListenableBuilder<ThemeMode>(
                  valueListenable: themeNotifier,
                  builder: (context, mode, _) {
                    return SwitchListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      secondary: const Icon(Icons.dark_mode_outlined),
                      title: const Text(
                        'Dark Mode',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      value: mode == ThemeMode.dark,
                      onChanged: (_) => toggleTheme(),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _drawerItem(
    BuildContext context,
    Widget icon,
    String label,
    int index, {
    int? count,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        selected: _tab == index,
        selectedTileColor: selectedTintOf(context),
        selectedColor: selectedColorOf(context),
        leading: icon,
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        trailing: count == null
            ? null
            : Text(
                '$count',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
        onTap: () {
          Navigator.pop(context); // close the drawer
          _goTo(index);
        },
      ),
    );
  }
}

// One note in the list: note icon + title + date + star
class _NoteCard extends StatelessWidget {
  final Map<String, String> note;
  final VoidCallback onTap;
  final VoidCallback onFavorite;

  const _NoteCard({
    required this.note,
    required this.onTap,
    required this.onFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = mutedColorOf(context);
    final isFavorite = note['favorite'] == '1';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: scheme.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderColorOf(context)),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
            child: Row(
              children: [
                // note icon
                ImagePlaceholder(
                  width: 56,
                  height: 56,
                  radius: 14,
                  iconSize: 32,
                  background: scheme.primary,
                  iconColor: scheme.onPrimary,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        note['title'] ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(Icons.schedule, size: 14, color: muted),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              formatDate(note['modified'] ?? ''),
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.5, color: muted),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: isFavorite ? 'Remove from favorites' : 'Favorite',
                  icon: Icon(
                    isFavorite ? Icons.star : Icons.star_border,
                    color: isFavorite ? scheme.secondary : muted,
                  ),
                  onPressed: onFavorite,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
