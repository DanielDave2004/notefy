import 'dart:io';
import 'dart:convert';
import 'package:path_provider/path_provider.dart';

Future<Directory>? _folderFuture;

// Notes are saved in the app's own folder on the phone's storage:
//   /storage/emulated/0/Android/data/<app id>/files
//   (for this app:  Android/data/com.notefy.data/files)
// No permission is needed for this folder.
// If it is not available (for example on iOS), the app's private folder is used.
Future<Directory> getNotefyFolder() {
  _folderFuture ??= _findFolder();
  return _folderFuture!;
}

Future<Directory> _findFolder() async {
  Directory? folder;

  // 1st choice: Android/data/<app id>/files
  try {
    final external = await getExternalStorageDirectory();
    if (external != null) {
      if (!await external.exists()) {
        await external.create(recursive: true);
      }
      folder = external;
    }
  } catch (e) {
    print('App folder in Android/data not available: $e');
  }

  // 2nd choice: the app's private folder
  if (folder == null) {
    final base = await getApplicationDocumentsDirectory();
    folder = Directory('${base.path}/Notefy');
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }
  }

  await _moveOldNotes(folder);
  return folder;
}

// Notes saved by the earlier version (in the private folder) are moved
// to the new folder once, so nothing is lost.
Future<void> _moveOldNotes(Directory newFolder) async {
  try {
    final base = await getApplicationDocumentsDirectory();
    final oldFolder = Directory('${base.path}/Notefy');
    if (oldFolder.path == newFolder.path || !await oldFolder.exists()) return;

    for (final entity in oldFolder.listSync()) {
      if (entity is! File) continue;

      final target = File('${newFolder.path}/${_fileName(entity.path)}');
      if (!await target.exists()) {
        await entity.copy(target.path);
        // keep the original "last edited" time so the order stays the same
        await target.setLastModified(await entity.lastModified());
        await entity.delete();
      }
    }
  } catch (e) {
    print('Could not move old notes: $e');
  }
}

String _fileName(String path) => path.replaceAll('\\', '/').split('/').last;

// ===== CREATE =====
// Saves one note as a .txt file
// Line 1 = Title, everything after the first line = Description
saveButton(String title, String description) async {
  final folder = await getNotefyFolder();
  final file = await _newNoteFile(folder);
  await file.writeAsString('$title\n$description');
  print('Saved: ${file.path}');
  return file.path;
}

// ===== READ =====
// Reads every note file in the Notefy folder (most recently edited first)
Future<List<Map<String, String>>> loadNotes() async {
  final folder = await getNotefyFolder();
  await loadDeletedNotes(); // Expire trash when the app opens.
  return (await _readNotes(
    folder,
  )).where((note) => note['archived'] != '1').toList();
}

Future<List<Map<String, String>>> _readNotes(Directory folder) async {
  final favorites = await _loadFavoriteNames();
  final pins = await _loadPins();
  final archived = await _loadArchived();
  final notes = <Map<String, String>>[];
  await for (final entity in folder.list()) {
    if (entity is! File || !entity.path.endsWith('.txt')) continue;
    final content = await entity.readAsString();
    final modified = (await entity.lastModified()).millisecondsSinceEpoch;
    final name = _fileName(entity.path);
    final index = content.indexOf('\n');
    final rawTitle = index == -1 ? content : content.substring(0, index);
    final created =
        int.tryParse(
          RegExp(r'^note_(\d+)\.txt$').firstMatch(name)?.group(1) ?? '',
        ) ??
        modified;
    notes.add({
      'path': entity.path,
      'title': rawTitle.trim().isEmpty ? 'No Title' : rawTitle,
      'description': index == -1 ? '' : content.substring(index + 1),
      'modified': '$modified',
      'created': '$created',
      'favorite': favorites.contains(name) ? '1' : '0',
      'pinned': pins.contains(name) ? '1' : '0',
      'archived': archived.contains(name) ? '1' : '0',
    });
  }
  notes.sort(
    (a, b) => int.parse(b['modified']!).compareTo(int.parse(a['modified']!)),
  );
  return notes;
}

Future<File> _newNoteFile(Directory folder, {int? created}) async {
  var id = created ?? DateTime.now().millisecondsSinceEpoch;
  final trash = await _trashFolder();
  while (await File('${folder.path}/note_$id.txt').exists() ||
      await File('${trash.path}/note_$id.txt').exists()) {
    id++;
  }
  return File('${folder.path}/note_$id.txt');
}

// ===== UPDATE =====
// Overwrites an existing note file with the new title and description
updateNote(String path, String title, String description) async {
  final file = File(path);
  await file.writeAsString('$title\n$description');
  print('Updated: $path');
}

// Deleted notes stay recoverable for 30 days.
Future<Directory> _trashFolder() async {
  final root = await getNotefyFolder();
  return Directory('${root.path}/recently_deleted').create(recursive: true);
}

Future<void> deleteNote(String path) async {
  final file = File(path);
  if (!await file.exists()) return;
  final trash = await _trashFolder();
  final name = _fileName(path);
  final destination = '${trash.path}/$name';
  if (await File(destination).exists())
    throw StateError('A deleted note already has this name.');
  await File(
    '$destination.deleted',
  ).writeAsString('${DateTime.now().millisecondsSinceEpoch}', flush: true);
  await file.rename(destination);
}

Future<List<Map<String, String>>> loadDeletedNotes() async {
  final trash = await _trashFolder();
  final notes = await _readNotes(trash);
  final result = <Map<String, String>>[];
  for (final note in notes) {
    final marker = File('${note['path']}.deleted');
    final deleted = await marker.exists()
        ? int.tryParse(await marker.readAsString())
        : null;
    final now = DateTime.now().millisecondsSinceEpoch;
    final timestamp = deleted ?? now;
    if (deleted == null) await marker.writeAsString('$timestamp');
    if (now - timestamp >= const Duration(days: 30).inMilliseconds) {
      await permanentlyDeleteNote(note['path']!);
    } else {
      result.add({...note, 'deleted': '$timestamp'});
    }
  }
  result.sort(
    (a, b) => int.parse(b['deleted']!).compareTo(int.parse(a['deleted']!)),
  );
  return result;
}

Future<void> restoreDeletedNote(String path) async {
  final root = await getNotefyFolder();
  final target = File('${root.path}/${_fileName(path)}');
  if (await target.exists())
    throw StateError('A note with this name already exists.');
  await File(path).rename(target.path);
  final marker = File('$path.deleted');
  if (await marker.exists()) await marker.delete();
}

Future<void> permanentlyDeleteNote(String path) async {
  final file = File(path);
  if (await file.exists()) await file.delete();
  final marker = File('$path.deleted');
  if (await marker.exists()) await marker.delete();
  final name = _fileName(path);
  final favorites = await _loadFavoriteNames();
  final pins = await _loadPins();
  if (favorites.remove(name)) await _saveFavoriteNames(favorites);
  if (pins.remove(name)) await _savePins(pins);
  final archived = await _loadArchived();
  if (archived.remove(name)) await _saveArchived(archived);
  await clearDraft(path);
}

// ===== FAVORITES =====
// Stored in Notefy/favorites.cfg (one note file name per line)
Future<Set<String>> _loadFavoriteNames() async {
  try {
    final folder = await getNotefyFolder();
    final file = File('${folder.path}/favorites.cfg');
    if (await file.exists()) {
      final content = await file.readAsString();
      return content
          .split('\n')
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty)
          .toSet();
    }
  } catch (e) {
    print('Could not read favorites: $e');
  }
  return <String>{};
}

Future<void> _saveFavoriteNames(Set<String> names) async {
  try {
    final folder = await getNotefyFolder();
    final file = File('${folder.path}/favorites.cfg');
    await file.writeAsString(names.join('\n'));
  } catch (e) {
    print('Could not save favorites: $e');
  }
}

// Star / un-star a note
toggleFavorite(String path) async {
  final names = await _loadFavoriteNames();
  final name = _fileName(path);
  if (!names.remove(name)) {
    names.add(name);
  }
  await _saveFavoriteNames(names);
}

// ===== THEME SETTING =====
// Stored in Notefy/theme.cfg (not .txt, so it never shows up as a note)
Future<bool> loadIsDark() async {
  try {
    final folder = await getNotefyFolder();
    final file = File('${folder.path}/theme.cfg');
    if (await file.exists()) {
      return (await file.readAsString()).trim() == 'dark';
    }
  } catch (e) {
    print('Could not read theme: $e');
  }
  return false;
}

saveIsDark(bool isDark) async {
  try {
    final folder = await getNotefyFolder();
    final file = File('${folder.path}/theme.cfg');
    await file.writeAsString(isDark ? 'dark' : 'light');
  } catch (e) {
    print('Could not save theme: $e');
  }
}

// Pins and presentation preferences are separate from the note text.
Future<Set<String>> _loadPins() async {
  final folder = await getNotefyFolder();
  final file = File('${folder.path}/pins.cfg');
  if (!await file.exists()) return {};
  return (await file.readAsLines()).where((line) => line.isNotEmpty).toSet();
}

Future<void> _savePins(Set<String> pins) async {
  final folder = await getNotefyFolder();
  await File(
    '${folder.path}/pins.cfg',
  ).writeAsString(pins.join('\n'), flush: true);
}

Future<void> togglePin(String path) async {
  final pins = await _loadPins();
  final name = _fileName(path);
  if (!pins.remove(name)) pins.add(name);
  await _savePins(pins);
}

Future<Map<String, dynamic>> loadViewPreferences() async {
  final folder = await getNotefyFolder();
  try {
    final data = jsonDecode(
      await File('${folder.path}/view.json').readAsString(),
    );
    if (data is Map<String, dynamic>) return data;
  } catch (_) {
    // Missing or damaged preferences use defaults.
  }
  return {};
}

Future<void> saveViewPreferences(String sort, bool grid) async {
  final folder = await getNotefyFolder();
  await File(
    '${folder.path}/view.json',
  ).writeAsString(jsonEncode({'sort': sort, 'grid': grid}), flush: true);
}

Future<String> createBackup() async {
  final active = await _readNotes(await getNotefyFolder());
  final deleted = await loadDeletedNotes();
  Map<String, String> portable(Map<String, String> note) {
    return Map<String, String>.of(note)..remove('path');
  }

  return const JsonEncoder.withIndent('  ').convert({
    'format': 'notefy-backup',
    'version': 1,
    'notes': active.map(portable).toList(),
    'deleted': deleted.map(portable).toList(),
    'dark': await loadIsDark(),
    'themeMode': await loadThemePreference(),
    'view': await loadViewPreferences(),
  });
}

// Validate the complete backup before writing. Merge rather than overwrite.
Future<int> restoreBackup(String content) async {
  final data = jsonDecode(content);
  if (data is! Map ||
      data['format'] != 'notefy-backup' ||
      data['version'] != 1 ||
      data['notes'] is! List ||
      data['deleted'] is! List) {
    throw const FormatException('Not a supported Notefy backup.');
  }
  final entries = <Map<String, String>>[];
  for (final group in ['notes', 'deleted']) {
    for (final item in data[group] as List) {
      if (item is! Map ||
          item['title'] is! String ||
          item['description'] is! String ||
          (item['title'] as String).contains(RegExp(r'[\r\n]')) ||
          item['created'] is! String ||
          item['modified'] is! String ||
          int.tryParse(item['created'] as String) == null ||
          int.tryParse(item['modified'] as String) == null ||
          (group == 'deleted' &&
              (item['deleted'] is! String ||
                  int.tryParse(item['deleted'] as String) == null))) {
        throw const FormatException('Invalid note in backup.');
      }
      for (final key in [
        'created',
        'modified',
        if (group == 'deleted') 'deleted',
      ]) {
        final value = int.parse(item[key] as String);
        if (value < 0 || value > 8640000000000000)
          throw const FormatException('Invalid note date.');
      }
      entries.add({
        'title': item['title'] as String,
        'description': item['description'] as String,
        'created': item['created'] as String,
        'modified': item['modified'] as String,
        'favorite': item['favorite'] == '1' ? '1' : '0',
        'pinned': item['pinned'] == '1' ? '1' : '0',
        'archived': item['archived'] == '1' ? '1' : '0',
        if (group == 'deleted') 'deleted': item['deleted'] as String,
      });
    }
  }
  final folder = await getNotefyFolder();
  final trash = await _trashFolder();
  final existing = [...await _readNotes(folder), ...await loadDeletedNotes()];
  final archived = await _loadArchived();
  final favorites = await _loadFavoriteNames();
  final pins = await _loadPins();
  var count = 0;
  for (final note in entries) {
    if (existing.any(
      (n) =>
          n['title'] == note['title'] &&
          n['description'] == note['description'] &&
          n['created'] == note['created'] &&
          n['deleted'] == note['deleted'],
    ))
      continue;
    final deleted = note['deleted'];
    if (deleted != null &&
        DateTime.now().millisecondsSinceEpoch - int.parse(deleted) >=
            const Duration(days: 30).inMilliseconds)
      continue;
    final file = await _newNoteFile(
      folder,
      created: int.parse(note['created']!),
    );
    final target = deleted == null
        ? file
        : File('${trash.path}/${_fileName(file.path)}');
    await target.writeAsString(
      '${note['title']}\n${note['description']}',
      flush: true,
    );
    await target.setLastModified(
      DateTime.fromMillisecondsSinceEpoch(int.parse(note['modified']!)),
    );
    if (deleted != null)
      await File('${target.path}.deleted').writeAsString(deleted);
    if (note['favorite'] == '1') favorites.add(_fileName(target.path));
    if (note['pinned'] == '1') pins.add(_fileName(target.path));
    if (note['archived'] == '1') archived.add(_fileName(target.path));
    existing.add(note);
    count++;
  }
  await _saveFavoriteNames(favorites);
  await _savePins(pins);
  await _saveArchived(archived);
  if (['light', 'dark'].contains(data['themeMode'])) {
    await saveThemePreference(data['themeMode'] as String);
  } else if (data['dark'] is bool) {
    await saveIsDark(data['dark'] as bool);
  }
  final view = data['view'];
  if (view is Map && view['sort'] is String && view['grid'] is bool) {
    await saveViewPreferences(view['sort'] as String, view['grid'] as bool);
  }
  return count;
}

Future<Set<String>> _loadArchived() async {
  final root = await getNotefyFolder();
  final file = File('${root.path}/archive.cfg');
  return await file.exists() ? (await file.readAsLines()).toSet() : <String>{};
}

Future<void> _saveArchived(Set<String> names) async {
  final root = await getNotefyFolder();
  await File(
    '${root.path}/archive.cfg',
  ).writeAsString(names.join('\n'), flush: true);
}

Future<void> setArchived(String path, bool value) async {
  final names = await _loadArchived();
  if (value) {
    names.add(_fileName(path));
  } else {
    names.remove(_fileName(path));
  }
  await _saveArchived(names);
}

Future<List<Map<String, String>>> loadArchivedNotes() async {
  return (await _readNotes(
    await getNotefyFolder(),
  )).where((note) => note['archived'] == '1').toList();
}

Future<void> undoDeletedNote(String originalPath) async {
  final trash = await _trashFolder();
  await restoreDeletedNote('${trash.path}/${_fileName(originalPath)}');
}

Future<String> loadThemePreference() async {
  final root = await getNotefyFolder();
  final file = File('${root.path}/theme.cfg');
  if (!await file.exists()) return 'light';
  final value = (await file.readAsString()).trim();
  // Older system-theme preferences fall back to manual Light Mode.
  return value == 'dark' ? 'dark' : 'light';
}

Future<void> saveThemePreference(String value) async {
  final root = await getNotefyFolder();
  await File(
    '${root.path}/theme.cfg',
  ).writeAsString(value == 'dark' ? 'dark' : 'light', flush: true);
}

Future<File> _draftFile(String? path) async {
  final root = await getApplicationDocumentsDirectory();
  final folder = await Directory(
    '${root.path}/notefy_drafts',
  ).create(recursive: true);
  return File('${folder.path}/${path == null ? 'new' : _fileName(path)}.json');
}

Future<Map<String, dynamic>?> loadDraft(String? path) async {
  final file = await _draftFile(path);
  if (!await file.exists()) return null;
  final data = jsonDecode(await file.readAsString());
  return data is Map<String, dynamic> ? data : null;
}

Future<void> saveDraft(String? path, String title, String description) async {
  final file = await _draftFile(path);
  final temp = File('${file.path}.tmp');
  await temp.writeAsString(
    jsonEncode({'title': title, 'description': description}),
    flush: true,
  );
  await temp.rename(file.path);
}

Future<void> clearDraft(String? path) async {
  final file = await _draftFile(path);
  if (await file.exists()) await file.delete();
}

Future<void> replaceNoteSafely(
  String path,
  String title,
  String description,
) async {
  final temp = File('$path.tmp');
  await temp.writeAsString('$title\n$description', flush: true);
  await temp.rename(path);
}
