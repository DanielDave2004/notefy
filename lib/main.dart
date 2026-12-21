import 'package:notefy/rich_note.dart';
import 'package:notefy/note_lock.dart';
import 'package:notefy/note_format.dart';
import 'package:flutter/material.dart';
import 'package:notefy/detail.dart';
import 'package:notefy/recently_deleted.dart';
import 'package:notefy/note_transfer.dart';
import 'package:notefy/edit.dart';
import 'package:notefy/settings.dart';
import 'package:notefy/storage.dart';
import 'package:notefy/theme.dart';
import 'package:notefy/widgets.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // load the saved light/dark mode
  await loadThemeMode();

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
  bool _grid = false;
  String _sort = 'modified';
  final Set<String> _selected = {};
  bool _busy = false;
  static const _sortOptions = {
    'modified': 'Last Modified',
    'created': 'Date Created',
    'az': 'Title A–Z',
    'za': 'Title Z–A',
  };
  static const _notesTab = 0;
  static const _favoritesTab = 1;
  static const _lockedTab = 2;
  static const _archiveTab = 3;
  static const _settingsTab = 4;
  int _tab = _notesTab;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
    _refresh();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ===== READ (all notes) =====
  Future<void> _refresh() async {
    try {
      final notes = [...await loadNotes(), ...await loadArchivedNotes()];
      if (!mounted) return;
      setState(() {
        _notes = notes;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      _message('Could not load notes');
    }
  }

  Future<void> _loadPreferences() async {
    final prefs = await loadViewPreferences();
    if (!mounted) return;
    setState(() {
      _grid = prefs['grid'] == true;
      _sort = _sortOptions.containsKey(prefs['sort'])
          ? prefs['sort'] as String
          : 'modified';
    });
  }

  Future<void> _setView({String? sort, bool? grid}) async {
    setState(() {
      _sort = sort ?? _sort;
      _grid = grid ?? _grid;
    });
    try {
      await saveViewPreferences(_sort, _grid);
    } catch (_) {
      _message('Could not save view preferences');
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

  void _select(Map<String, String> note) {
    setState(() {
      final path = note['path']!;
      if (!_selected.remove(path)) _selected.add(path);
    });
  }

  Future<void> _openTrash() async {
    setState(() => _selected.clear());
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const RecentlyDeletedPage()),
    );
    await _refresh();
  }

  Future<void> _openArchive() async {
    if (_busy) return;
    _goTo(_archiveTab);
    await _refresh();
  }

  Future<void> _importText() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final note = await importTextNote();
      if (note == null || !mounted) return;
      final ok = await showConfirmDialog(
        context,
        title: 'Import TXT?',
        message: 'Create a new note from "${note['title']}"?',
        confirmText: 'Import',
      );
      if (!ok || !mounted) return;
      await saveButton(note['title']!, note['description']!);
      await _refresh();
      _message('Note Imported');
    } catch (_) {
      _message('Could not import text file');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _undoMessage(List<String> paths) {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final sourceTab = _tab;
    clearPageSnackBars(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 19),
        content: Text(
          paths.length == 1
              ? 'Note Moved to Recently Deleted'
              : 'Notes Moved to Recently Deleted',
        ),
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            if (!mounted ||
                _tab != sourceTab ||
                ModalRoute.of(context)?.isCurrent != true)
              return;
            try {
              for (final path in paths) {
                await undoDeletedNote(path);
              }
              await _refresh();
              _message(paths.length == 1 ? 'Note Restored' : 'Notes Restored');
            } catch (_) {
              await _refresh();
              _message('Could not restore all notes');
            }
          },
        ),
      ),
    );
  }

  Future<void> _bulkAction(String action) async {
    if (_busy || _selected.isEmpty) return;
    final notes = _notes.where((n) => _selected.contains(n['path'])).toList();
    setState(() => _busy = true);
    try {
      if (action == 'delete') {
        final ok = await showConfirmDialog(
          context,
          title: 'Delete Notes?',
          message: 'Move ${notes.length} selected notes to Recently Deleted?',
          confirmText: 'Delete',
          icon: Icons.delete_outline,
        );
        if (!ok || !mounted) return;
      }
      final allPinned = notes.every((n) => n['pinned'] == '1');
      final allFavorite = notes.every((n) => n['favorite'] == '1');
      for (final note in notes) {
        final path = note['path']!;
        if (action == 'delete') await deleteNote(path);
        if (action == 'pin' && (note['pinned'] == '1') == allPinned)
          await togglePin(path);
        if (action == 'favorite' && (note['favorite'] == '1') == allFavorite)
          await toggleFavorite(path);
      }
      if (mounted) setState(() => _selected.clear());
      await _refresh();
      if (action == 'delete') {
        _undoMessage(notes.map((n) => n['path']!).toList());
      } else {
        _message('Notes Updated');
      }
    } catch (_) {
      await _refresh();
      _message('Could not complete the action');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _noteAction(Map<String, String> note, String action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (action == 'delete') {
        final sourceTab = _tab;
        final confirmed = await showConfirmDialog(
          context,
          title: 'Delete Note?',
          message: 'Move this note to Recently Deleted for 30 days?',
          confirmText: 'Delete',
          icon: Icons.delete_outline,
        );
        if (!confirmed || !mounted) return;
        final path = note['path']!;
        await deleteNote(path);
        await _refresh();
        if (mounted &&
            _tab == sourceTab &&
            ModalRoute.of(context)?.isCurrent == true) {
          _undoMessage([path]);
        }
      } else if (action == 'pin') {
        await togglePin(note['path']!);
        await _refresh();
      } else if (action == 'archive') {
        final archived = note['archived'] == '1';
        await setArchived(note['path']!, !archived);
        await _refresh();
        _message(archived ? 'Note Unarchived' : 'Note Archived');
      } else if (action == 'duplicate' && !isLocked(note)) {
        await saveButton('${note['title']} (Copy)', note['description'] ?? '');
        await _refresh();
        _message('Note Duplicated');
      } else if (action == 'lock' && !isLocked(note)) {
        final password = await requestPassword(context, creating: true);
        if (password == null || !mounted) return;
        await lockNote(note, password);
        await _refresh();
        _message('Note Locked');
      } else if (action == 'pdf' && !isLocked(note)) {
        if (await exportPdf(note)) _message('Note Exported');
      } else if (action == 'share' && !isLocked(note)) {
        await shareNote(note);
      } else if (action == 'export' && !isLocked(note)) {
        if (await exportNote(note)) _message('Note Exported');
      }
    } catch (_) {
      _message('Could not complete the action');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Iterable<Map<String, String>> get _activeNotes =>
      _notes.where((note) => note['archived'] != '1');

  int get _favoriteCount =>
      _activeNotes.where((note) => note['favorite'] == '1').length;
  int get _lockedCount => _activeNotes.where(isLocked).length;
  int get _archiveCount => _notes.length - _activeNotes.length;

  Iterable<Map<String, String>> get _tabNotes {
    switch (_tab) {
      case _favoritesTab:
        return _activeNotes.where((note) => note['favorite'] == '1');
      case _lockedTab:
        return _activeNotes.where(isLocked);
      case _archiveTab:
        return _notes.where((note) => note['archived'] == '1');
      default:
        return _activeNotes;
    }
  }

  String get _tabTitle {
    switch (_tab) {
      case _favoritesTab:
        return 'Favorites';
      case _lockedTab:
        return 'Locked Notes';
      case _archiveTab:
        return 'Archived Notes';
      default:
        return 'All Notes';
    }
  }

  String get _searchHint {
    switch (_tab) {
      case _favoritesTab:
        return 'Search favorites';
      case _lockedTab:
        return 'Search locked notes';
      case _archiveTab:
        return 'Search archived notes';
      default:
        return 'Search notes';
    }
  }

  // notes shown in the list (depends on the tab and the search text)
  List<Map<String, String>> get _visibleNotes {
    Iterable<Map<String, String>> list = _tabNotes;

    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      list = list.where((n) {
        return (n['title'] ?? '').toLowerCase().contains(q) ||
            (!isLocked(n) &&
                plainNoteText(
                  n['description'] ?? '',
                ).toLowerCase().contains(q));
      });
    }
    final sorted = list.toList();
    sorted.sort((a, b) {
      final pin = (b['pinned'] ?? '0').compareTo(a['pinned'] ?? '0');
      if (pin != 0) return pin;
      final title = a['title']!.toLowerCase().compareTo(
        b['title']!.toLowerCase(),
      );
      final int order;
      switch (_sort) {
        case 'az':
          order = title;
          break;
        case 'za':
          order = -title;
          break;
        case 'created':
          order = int.parse(b['created']!).compareTo(int.parse(a['created']!));
          break;
        default:
          order = int.parse(
            b['modified']!,
          ).compareTo(int.parse(a['modified']!));
      }
      return order != 0 ? order : a['path']!.compareTo(b['path']!);
    });
    return sorted;
  }

  void _goTo(int index) {
    if (_busy) return;
    if (index != _tab) clearPageSnackBars(context);
    _searchController.clear();
    setState(() {
      _selected.clear();
      _tab = index;
      _query = '';
    });
  }

  void _openDrawer() {
    if (_busy) return;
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
    if (saved == true &&
        mounted &&
        _tab == sourceTab &&
        ModalRoute.of(context)?.isCurrent == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 19),
          content: Text('Note Saved'),
        ),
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
    if (deleted == true &&
        mounted &&
        _tab == sourceTab &&
        ModalRoute.of(context)?.isCurrent == true) {
      _undoMessage([note['path']!]);
    }
  }

  // ===== FAVORITE =====
  Future<void> _toggleFavorite(Map<String, String> note) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await toggleFavorite(note['path']!);
      await _refresh();
    } catch (_) {
      _message('Could not update favorite');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _selected.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) setState(() => _selected.clear());
      },
      child: Scaffold(
        key: _scaffoldKey,
        drawer: _buildDrawer(context),

        // ===== APP BAR: menu + "Notefy" + info =====
        appBar: _selected.isNotEmpty
            ? AppBar(
                leading: IconButton(
                  tooltip: 'Clear Selection',
                  icon: const Icon(Icons.close),
                  onPressed: _busy
                      ? null
                      : () => setState(() => _selected.clear()),
                ),
                title: Text('${_selected.length} Selected'),
                actions: [
                  IconButton(
                    tooltip: 'Select All Visible',
                    icon: const Icon(Icons.select_all),
                    onPressed: _busy
                        ? null
                        : () => setState(
                            () => _selected.addAll(
                              _visibleNotes.map((n) => n['path']!),
                            ),
                          ),
                  ),
                  PopupMenuButton<String>(
                    enabled: !_busy,
                    onSelected: _bulkAction,
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'pin', child: Text('Pin / Unpin')),
                      PopupMenuItem(
                        value: 'favorite',
                        child: Text('Favorite / Unfavorite'),
                      ),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                ],
              )
            : AppBar(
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

        floatingActionButton:
            (_tab == _settingsTab ||
                    _tab == _lockedTab ||
                    _tab == _archiveTab) ||
                _selected.isNotEmpty
            ? null
            : FloatingActionButton.extended(
                onPressed: _busy ? null : _addNote,
                icon: const Icon(Icons.add),
                label: const Text('New Note'),
              ),
        bottomNavigationBar: _buildBottomNav(context),

        // ===== BODY: search bar + list (or settings) =====
        body: Column(
          children: [
            if (_tab != _settingsTab) _buildSearch(context),
            Expanded(
              child: _tab == _settingsTab
                  ? SettingsPage(
                      noteCount: _activeNotes.length,
                      onBusyChanged: (busy) {
                        if (mounted) setState(() => _busy = busy);
                      },
                      onRestored: () async {
                        await _loadPreferences();
                        await _refresh();
                        await loadThemeMode();
                      },
                      onOpenTrash: _openTrash,
                      onOpenArchive: _openArchive,
                      onImport: _importText,
                    )
                  : _buildNotesTab(context),
            ),
          ],
        ),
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
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: TextField(
        controller: _searchController,
        textInputAction: TextInputAction.search,
        onChanged: (value) => setState(() {
          _query = value.trim();
          _selected.clear();
        }),
        decoration: InputDecoration(
          hintText: _searchHint,
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _searchController.clear();
                    setState(() {
                      _query = '';
                      _selected.clear();
                    });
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
    final muted = mutedColorOf(context);

    Widget content;
    if (_tab == _lockedTab && _lockedCount == 0) {
      content = _emptyState(
        context,
        Icons.lock_outline,
        'No Locked Notes',
        'Lock a note from its options menu to keep it here.',
      );
    } else if (_tab == _archiveTab && _archiveCount == 0) {
      content = _emptyState(
        context,
        Icons.archive_outlined,
        'No Archived Notes',
        'Archive a note from its options menu to keep it here.',
      );
    } else if (_tab == _notesTab && _activeNotes.isEmpty) {
      content = _emptyState(
        context,
        Icons.edit_note,
        'No Notes Yet',
        'Tap "New Note" to write your first one.',
      );
    } else if (_tab == _favoritesTab && _favoriteCount == 0) {
      content = _emptyState(
        context,
        Icons.star_border,
        'No Favorites Yet',
        'Tap the star on a note to keep it here.',
      );
    } else if (visible.isEmpty) {
      content = _emptyState(
        context,
        Icons.search_off,
        'No Matches',
        'Try a different word.',
      );
    } else {
      Widget card(int index) {
        final note = visible[index];
        return _NoteCard(
          note: note,
          query: _query,
          grid: _grid,
          selected: _selected.contains(note['path']),
          selecting: _selected.isNotEmpty,
          onTap: () {
            if (_busy) return;
            if (_selected.isNotEmpty) {
              _select(note);
            } else {
              _openNote(note);
            }
          },
          onLongPress: () {
            if (!_busy) _select(note);
          },
          onFavorite: () => _toggleFavorite(note),
          onAction: (action) => _noteAction(note, action),
        );
      }

      content = _grid
          ? LayoutBuilder(
              builder: (context, constraints) {
                final columns = ((constraints.maxWidth - 22) / 160)
                    .floor()
                    .clamp(1, 4)
                    .toInt();
                return GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisExtent: 190,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  itemCount: visible.length,
                  itemBuilder: (_, index) => card(index),
                );
              },
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
              itemCount: visible.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, index) => card(index),
            );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _tabTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                visible.length == 1 ? '1 note' : '${visible.length} notes',
                style: TextStyle(fontSize: 13, color: muted),
              ),
              PopupMenuButton<String>(
                tooltip: 'Sort Notes',
                icon: const Icon(Icons.sort),
                initialValue: _sort,
                onSelected: (value) => _setView(sort: value),
                itemBuilder: (_) => _sortOptions.entries
                    .map(
                      (entry) => PopupMenuItem(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                    )
                    .toList(),
              ),
              IconButton(
                tooltip: _grid ? 'List View' : 'Grid View',
                icon: Icon(
                  _grid ? Icons.view_list_outlined : Icons.grid_view_outlined,
                ),
                onPressed: () => _setView(grid: !_grid),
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
        onDestinationSelected: _busy ? (_) {} : _goTo,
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
            icon: Icon(Icons.lock_outline),
            selectedIcon: Icon(Icons.lock),
            label: 'Locked',
          ),
          NavigationDestination(
            icon: Icon(Icons.archive_outlined),
            selectedIcon: Icon(Icons.archive),
            label: 'Archive',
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final borderColor = scheme.onSurface.withValues(alpha: 0.12);

    return Drawer(
      width: MediaQuery.sizeOf(context).width.clamp(0.0, 300.0).toDouble(),
      backgroundColor: theme.scaffoldBackgroundColor,
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ClipRect(
                child: Material(
                  color: theme.scaffoldBackgroundColor,
                  child: ListView(
                    clipBehavior: Clip.hardEdge,
                    padding: const EdgeInsets.all(12),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 8, 4, 16),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: Image.asset(
                                    'assets/images/app_icon/icon.png',
                                    width: 48,
                                    height: 48,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Notefy',
                                        style: theme.textTheme.titleLarge
                                            ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                      Text(
                                        'Your Personal Notebook',
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Close Menu',
                                  onPressed: () =>
                                      _scaffoldKey.currentState?.closeDrawer(),
                                  icon: const Icon(Icons.close),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                                horizontal: 4,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.surface,
                                border: Border.all(color: borderColor),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  _drawerStat(
                                    context,
                                    'Notes',
                                    _activeNotes.length,
                                  ),
                                  _drawerStat(
                                    context,
                                    'Favorites',
                                    _favoriteCount,
                                  ),
                                  _drawerStat(context, 'Locked', _lockedCount),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Divider(color: borderColor),
                      _drawerSection(context, 'Library'),
                      _drawerItem(
                        context,
                        const NoteIcon(),
                        'Notes',
                        _notesTab,
                        count: _activeNotes.length,
                      ),
                      _drawerItem(
                        context,
                        const Icon(Icons.star_outline),
                        'Favorites',
                        _favoritesTab,
                        count: _favoriteCount,
                      ),
                      _drawerItem(
                        context,
                        const Icon(Icons.lock_outline),
                        'Locked',
                        _lockedTab,
                        count: _lockedCount,
                      ),
                      _drawerItem(
                        context,
                        const Icon(Icons.archive_outlined),
                        'Archive',
                        _archiveTab,
                        count: _archiveCount,
                      ),
                      Divider(color: borderColor, height: 24),
                      _drawerSection(context, 'Management'),
                      ListTile(
                        leading: const Icon(Icons.delete_outline),
                        title: const Text('Recently Deleted'),
                        onTap: () {
                          Navigator.pop(context);
                          _openTrash();
                        },
                      ),
                      _drawerItem(
                        context,
                        const Icon(Icons.settings_outlined),
                        'Settings',
                        _settingsTab,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Keep the footer outside the scrollable drawer content.
            ColoredBox(
              color: theme.scaffoldBackgroundColor,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Divider(color: borderColor, height: 1),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Notefy · Version 1.0.0',
                          style: theme.textTheme.labelLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Designed for offline note-taking.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _drawerStat(BuildContext context, String label, int count) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(
            '$count',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: selectedColorOf(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: theme.textTheme.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _drawerSection(BuildContext context, String label) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
      child: Text(label, style: Theme.of(context).textTheme.labelMedium),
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
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          selected: _tab == index,
          selectedTileColor: selectedTintOf(context),
          selectedColor: selectedColorOf(context),
          leading: icon,
          title: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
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
      ),
    );
  }
}

// One note in the list: note icon + title + date + star
class _NoteCard extends StatelessWidget {
  final Map<String, String> note;
  final String query;
  final bool grid;
  final bool selected;
  final bool selecting;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onFavorite;
  final ValueChanged<String> onAction;

  const _NoteCard({
    required this.note,
    required this.query,
    required this.grid,
    required this.selected,
    required this.selecting,
    required this.onTap,
    required this.onLongPress,
    required this.onFavorite,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = mutedColorOf(context);
    final pinned = note['pinned'] == '1';
    final favorite = note['favorite'] == '1';
    final locked = isLocked(note);
    final preview = locked
        ? 'Password protected'
        : plainNoteText(note['description'] ?? '').trim();
    final title = highlightedText(
      context,
      note['title'] ?? '',
      query,
      const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      grid ? 2 : 1,
    );
    final date = Text(
      formatDate(note['modified'] ?? ''),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 12, color: muted),
    );
    final previewStyle = TextStyle(fontSize: 13, height: 1.3, color: muted);
    final double leadingSize = grid ? 34 : 48;
    final double leadingIconSize = grid ? 21 : 28;
    final leading = selecting
        ? SizedBox.square(
            dimension: leadingSize,
            child: Center(
              child: Icon(
                selected ? Icons.check_circle : Icons.radio_button_unchecked,
                size: leadingSize,
                color: scheme.secondary,
              ),
            ),
          )
        : ImagePlaceholder(
            width: leadingSize,
            height: leadingSize,
            radius: 12,
            iconSize: leadingIconSize,
            icon: locked ? Icons.lock_outline : null,
            background: scheme.primary,
            iconColor: scheme.onPrimary,
          );
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (pinned && !grid)
          Icon(Icons.push_pin, size: 16, color: scheme.secondary),
        if (!selecting) ...[
          if (!grid)
            IconButton(
              tooltip: favorite ? 'Remove from Favorites' : 'Favorite',
              constraints: const BoxConstraints(minWidth: 32, minHeight: 40),
              padding: EdgeInsets.zero,
              icon: Icon(
                favorite ? Icons.star : Icons.star_border,
                size: 20,
                color: favorite ? scheme.secondary : muted,
              ),
              onPressed: onFavorite,
            ),
          PopupMenuButton<String>(
            padding: EdgeInsets.zero,
            tooltip: 'Note Actions',
            icon: const Icon(Icons.more_vert, size: 20),
            onSelected: (action) {
              if (action == 'favorite') {
                onFavorite();
              } else {
                onAction(action);
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'delete', child: Text('Delete Note')),
              PopupMenuItem(
                value: 'pin',
                child: Text(pinned ? 'Unpin Note' : 'Pin Note'),
              ),
              if (grid)
                PopupMenuItem(
                  value: 'favorite',
                  child: Text(favorite ? 'Remove from Favorites' : 'Favorite'),
                ),
              PopupMenuItem(
                value: 'archive',
                child: Text(
                  note['archived'] == '1' ? 'Unarchive Note' : 'Archive Note',
                ),
              ),
              if (!locked) ...[
                const PopupMenuItem(
                  value: 'duplicate',
                  child: Text('Duplicate Note'),
                ),
                const PopupMenuItem(value: 'lock', child: Text('Lock Note')),
                const PopupMenuItem(value: 'share', child: Text('Share Note')),
                const PopupMenuItem(value: 'export', child: Text('Export TXT')),
                const PopupMenuItem(value: 'pdf', child: Text('Export PDF')),
              ],
            ],
          ),
        ],
      ],
    );
    return Material(
      color: selected ? selectedTintOf(context) : scheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? scheme.secondary : borderColorOf(context),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: grid
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 48,
                      child: Row(
                        children: [
                          leading,
                          const Spacer(),
                          if (favorite && !selecting)
                            Icon(Icons.star, size: 18, color: scheme.secondary),
                          actions,
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (pinned)
                          Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: Icon(
                              Icons.push_pin,
                              size: 14,
                              color: scheme.secondary,
                            ),
                          ),
                        Expanded(child: title),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final style = DefaultTextStyle.of(
                            context,
                          ).style.merge(previewStyle);
                          final painter = TextPainter(
                            text: TextSpan(text: 'Ag', style: style),
                            textDirection: Directionality.of(context),
                            textScaler: MediaQuery.textScalerOf(context),
                          )..layout();
                          final lineHeight = painter.preferredLineHeight;
                          painter.dispose();
                          final maxLines = (constraints.maxHeight / lineHeight)
                              .floor()
                              .clamp(0, 3)
                              .toInt();
                          if (maxLines == 0) return const SizedBox.shrink();
                          return Align(
                            alignment: Alignment.topLeft,
                            child: highlightedText(
                              context,
                              preview.isEmpty ? 'No description' : preview,
                              locked ? '' : query,
                              previewStyle,
                              maxLines,
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 6),
                    date,
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    leading,
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [title, const SizedBox(height: 6), date],
                      ),
                    ),
                    actions,
                  ],
                ),
        ),
      ),
    );
  }
}
