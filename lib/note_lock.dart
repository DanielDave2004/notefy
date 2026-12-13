import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/material.dart';
import 'package:notefy/storage.dart';

const _prefix = 'NOTEFY-LOCK-V1:';
bool isLocked(Map<String, String> note) =>
    note['title'] == 'Locked Note' &&
    (note['description'] ?? '').startsWith(_prefix);

final _cipher = AesGcm.with256bits();
final _kdf = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 600000, bits: 256);

Future<String?> requestPassword(
  BuildContext context, {
  required bool creating,
}) async {
  String password = '';
  String confirmation = '';
  String? error;
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(creating ? 'Lock Note' : 'Unlock Note'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                creating
                    ? 'Choose a strong password of at least 8 characters. Forgotten passwords cannot be recovered. Unsaved drafts will be discarded. Older backups or exports may still contain the original text.'
                    : 'Enter the password for this note.',
              ),
              TextField(
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: 'Password',
                  errorText: error,
                ),
                onChanged: (value) => password = value,
              ),
              if (creating)
                TextField(
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: const InputDecoration(
                    labelText: 'Confirm Password',
                  ),
                  onChanged: (value) => confirmation = value,
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (password.isEmpty ||
                  (creating &&
                      (password.length < 8 || password != confirmation))) {
                setState(() => error = 'Check your password');
                return;
              }
              Navigator.pop(dialogContext, password);
            },
            child: Text(creating ? 'Lock' : 'Unlock'),
          ),
        ],
      ),
    ),
  );
}

Future<void> lockNote(Map<String, String> note, String password) async {
  final random = Random.secure();
  final salt = List<int>.generate(16, (_) => random.nextInt(256));
  final key = await _kdf.deriveKeyFromPassword(password: password, nonce: salt);
  final box = await _cipher.encrypt(
    utf8.encode(
      jsonEncode({'title': note['title'], 'description': note['description']}),
    ),
    secretKey: key,
  );
  final payload = jsonEncode({
    'salt': base64Encode(salt),
    'nonce': base64Encode(box.nonce),
    'cipher': base64Encode(box.cipherText),
    'mac': base64Encode(box.mac.bytes),
  });
  await clearDraft(note['path']);
  await replaceNoteSafely(note['path']!, 'Locked Note', '$_prefix$payload');
}

Future<Map<String, String>> decryptNote(
  Map<String, String> note,
  String password,
) async {
  final data =
      jsonDecode(note['description']!.substring(_prefix.length))
          as Map<String, dynamic>;
  final key = await _kdf.deriveKeyFromPassword(
    password: password,
    nonce: base64Decode(data['salt'] as String),
  );
  final bytes = await _cipher.decrypt(
    SecretBox(
      base64Decode(data['cipher'] as String),
      nonce: base64Decode(data['nonce'] as String),
      mac: Mac(base64Decode(data['mac'] as String)),
    ),
    secretKey: key,
  );
  final plain = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  return {
    ...note,
    'title': plain['title'] as String,
    'description': plain['description'] as String,
  };
}

Future<void> removeNoteLock(Map<String, String> note, String password) async {
  final plain = await decryptNote(note, password);
  await replaceNoteSafely(
    note['path']!,
    plain['title']!,
    plain['description']!,
  );
}
