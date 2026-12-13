import 'package:notefy/rich_note.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:notefy/storage.dart';

Future<bool> exportBackup() async {
  final data = await createBackup();
  final timestamp = DateTime.now()
      .toIso8601String()
      .substring(0, 19)
      .replaceFirst('T', '_')
      .replaceAll(':', '-');
  return await FilePicker.saveFile(
        dialogTitle: 'Save Notefy Backup',
        fileName: 'notefy-backup-$timestamp.json',
        bytes: Uint8List.fromList(utf8.encode(data)),
      ) !=
      null;
}

Future<String?> pickBackup() async {
  final file = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: ['json'],
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  return utf8.decode(bytes);
}

String noteText(Map<String, String> note) =>
    '${note['title']}\n${plainNoteText(note['description'] ?? '')}';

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
        bytes: Uint8List.fromList(
          utf8.encode(plainNoteText(note['description'] ?? '')),
        ),
      ) !=
      null;
}

Future<Map<String, String>?> importTextNote() async {
  final file = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: ['txt'],
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  if (bytes.length > 2 * 1024 * 1024)
    throw const FormatException('Text file is too large.');
  final text = utf8
      .decode(bytes)
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n');
  // Use the file name, without its extension, as the note title.
  final title = file.name
      .replaceFirst(RegExp(r'\.txt$', caseSensitive: false), '')
      .replaceAll(RegExp(r'[\r\n]+'), ' ')
      .trim();

  return {
    'title': title.isEmpty ? 'No Title' : title,
    'description': RichNoteData(text, List.filled(text.length, 0)).encode(),
  };
}

Future<bool> exportPdf(Map<String, String> note) async {
  final document = pw.Document();
  final title = note['title'] ?? 'Note';
  final safeName = title.replaceAll(RegExp(r'[^a-zA-Z0-9 _-]'), '_').trim();
  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(42),
      maxPages: 200,
      build: (_) => [
        pw.Text(
          title,
          style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 12),
        ..._pdfBody(RichNoteData.parse(note['description'] ?? '')),
      ],
    ),
  );
  return await FilePicker.saveFile(
        dialogTitle: 'Export PDF',
        fileName: '${safeName.isEmpty ? 'Note' : safeName}.pdf',
        bytes: await document.save(),
      ) !=
      null;
}

List<pw.Widget> _pdfBody(RichNoteData data) {
  final widgets = <pw.Widget>[];
  var offset = 0;
  for (final line in data.text.split('\n')) {
    final spans = <pw.TextSpan>[];
    var start = 0;
    while (start < line.length) {
      final flags = data.styles[offset + start];
      var end = start + 1;
      while (end < line.length && data.styles[offset + end] == flags) {
        end++;
      }
      spans.add(
        pw.TextSpan(
          text: line.substring(start, end).replaceAll('☐', '[ ]'),
          style: pw.TextStyle(
            fontSize: flags & headingFlag != 0 ? 16 : 12,
            fontWeight: flags & (boldFlag | headingFlag) != 0
                ? pw.FontWeight.bold
                : pw.FontWeight.normal,
            fontStyle: flags & italicFlag != 0
                ? pw.FontStyle.italic
                : pw.FontStyle.normal,
            decoration: flags & underlineFlag != 0
                ? pw.TextDecoration.underline
                : flags & strikeFlag != 0
                ? pw.TextDecoration.lineThrough
                : pw.TextDecoration.none,
          ),
        ),
      );
      start = end;
    }
    widgets.add(
      line.isEmpty
          ? pw.SizedBox(height: 12)
          : pw.RichText(text: pw.TextSpan(children: spans)),
    );
    offset += line.length + 1;
  }
  return widgets;
}
