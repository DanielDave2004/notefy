import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:notefy/storage.dart';

Future<bool> exportBackup() async {
  final data = await createBackup();
  final date = DateTime.now().toIso8601String().substring(0, 10);
  return await FilePicker.saveFile(
        dialogTitle: 'Save Notefy Backup',
        fileName: 'notefy-backup-$date.json',
        bytes: Uint8List.fromList(utf8.encode(data)),
      ) !=
      null;
}

Future<String?> pickBackup() async {
  final result = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['json'],
    withData: true,
  );
  if (result == null) return null;
  final bytes = result.files.single.bytes;
  if (bytes == null) throw const FormatException('Could not read backup.');
  return utf8.decode(bytes);
}

String noteText(Map<String, String> note) =>
    '${note['title']}\n${note['description'] ?? ''}';

Future<void> shareNote(Map<String, String> note) async {
  await SharePlus.instance.share(
    ShareParams(text: noteText(note), subject: note['title']),
  );
}

Future<bool> exportNote(Map<String, String> note) async {
  final safe = (note['title'] ?? 'Note')
      .replaceAll(RegExp(r'[^a-zA-Z0-9 _-]'), '_')
      .trim();
  final name = safe.isEmpty
      ? 'Note'
      : safe.substring(0, safe.length > 80 ? 80 : safe.length);
  return await FilePicker.saveFile(
        dialogTitle: 'Export Note',
        fileName: '$name.txt',
        bytes: Uint8List.fromList(utf8.encode(noteText(note))),
      ) !=
      null;
}
