import 'dart:io';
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
      }
      await entity.delete();
    }
  } catch (e) {
    print('Could not move old notes: $e');
  }
}

String _fileName(String path) => path.split('/').last;

// ===== CREATE =====
// Saves one note as a .txt file
// Line 1 = Title, everything after the first line = Description
saveButton(String title, String description) async {
  final folder = await getNotefyFolder();
  final fileName = 'note_${DateTime.now().millisecondsSinceEpoch}.txt';
  final file = File('${folder.path}/$fileName');
  await file.writeAsString('$title\n$description');
  print('Saved: ${file.path}');
  return file.path;
}

// ===== READ =====
// Reads every note file in the Notefy folder (most recently edited first)
Future<List<Map<String, String>>> loadNotes() async {
  final folder = await getNotefyFolder();
  final favorites = await _loadFavoriteNames();

  final files = folder
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.txt'))
      .toList();

  List<Map<String, String>> notes = [];
  for (final file in files) {
    final content = await file.readAsString();
    final modified = (await file.lastModified()).millisecondsSinceEpoch;
    final index = content.indexOf('\n');
    final rawTitle = index == -1 ? content : content.substring(0, index);
    final title = rawTitle.trim().isEmpty ? 'No Title' : rawTitle;
    final description = index == -1 ? '' : content.substring(index + 1);
    notes.add({
      'path': file.path,
      'title': title,
      'description': description,
      'modified': modified.toString(),
      'favorite': favorites.contains(_fileName(file.path)) ? '1' : '0',
    });
  }

  // most recently created / edited first
  notes.sort((a, b) =>
      int.parse(b['modified']!).compareTo(int.parse(a['modified']!)));
  return notes;
}

// ===== UPDATE =====
// Overwrites an existing note file with the new title and description
updateNote(String path, String title, String description) async {
  final file = File(path);
  await file.writeAsString('$title\n$description');
  print('Updated: $path');
}

// ===== DELETE =====
// Deletes one note file (and removes it from favorites)
deleteNote(String path) async {
  final file = File(path);
  if (await file.exists()) {
    await file.delete();
    print('Deleted: $path');
  }

  final names = await _loadFavoriteNames();
  if (names.remove(_fileName(path))) {
    await _saveFavoriteNames(names);
  }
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

// ===== THEME COLOR SETTING =====
// Stored in Notefy/palette.cfg (just the color name, for example "Blue")
Future<String?> loadPaletteName() async {
  try {
    final folder = await getNotefyFolder();
    final file = File('${folder.path}/palette.cfg');
    if (await file.exists()) {
      return (await file.readAsString()).trim();
    }
  } catch (e) {
    print('Could not read theme color: $e');
  }
  return null;
}

savePaletteName(String name) async {
  try {
    final folder = await getNotefyFolder();
    final file = File('${folder.path}/palette.cfg');
    await file.writeAsString(name);
  } catch (e) {
    print('Could not save theme color: $e');
  }
}
