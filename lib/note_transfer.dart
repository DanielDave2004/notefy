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
        bytes: Uint8List.fromList(utf8.encode(note['description'] ?? '')),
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

  return {'title': title.isEmpty ? 'No Title' : title, 'description': text};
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
        for (final line in (note['description'] ?? '').split('\n'))
          _pdfLine(line),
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

pw.Widget _pdfLine(String line) {
  final heading = line.startsWith('# ');
  final text = heading
      ? line.substring(2)
      : line.startsWith('- ')
      ? '• ${line.substring(2)}'
      : line;
  final base = pw.TextStyle(
    fontSize: heading ? 16 : 12,
    fontWeight: heading ? pw.FontWeight.bold : pw.FontWeight.normal,
  );
  final spans = <pw.TextSpan>[];
  final pattern = RegExp(r'\*\*([^*\n]+)\*\*|_([^_\n]+)_|<u>([^\n]+?)</u>');
  var offset = 0;
  for (final match in pattern.allMatches(text)) {
    spans.add(
      pw.TextSpan(text: text.substring(offset, match.start), style: base),
    );
    spans.add(
      pw.TextSpan(
        text: match.group(1) ?? match.group(2) ?? match.group(3),
        style: base.copyWith(
          fontWeight: match.group(1) != null
              ? pw.FontWeight.bold
              : base.fontWeight,
          fontStyle: match.group(2) != null
              ? pw.FontStyle.italic
              : pw.FontStyle.normal,
          decoration: match.group(3) != null
              ? pw.TextDecoration.underline
              : pw.TextDecoration.none,
        ),
      ),
    );
    offset = match.end;
  }
  spans.add(pw.TextSpan(text: text.substring(offset), style: base));
  return pw.RichText(text: pw.TextSpan(children: spans));
}
