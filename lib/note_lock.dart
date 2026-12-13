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
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _PasswordDialog(creating: creating),
  );
}

class _PasswordDialog extends StatefulWidget {
  final bool creating;

  const _PasswordDialog({required this.creating});

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _visible = false;
  bool _confirmationVisible = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  void _submit() {
    final password = _password.text;
    if (password.isEmpty) {
      setState(() => _error = 'Enter your password.');
      return;
    }
    if (widget.creating && password.length < 8) {
      setState(() => _error = 'Use at least 8 characters.');
      return;
    }
    if (widget.creating && password != _confirmation.text) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }
    Navigator.pop(context, password);
  }

  Widget _field({required bool confirmation}) {
    final visible = confirmation ? _confirmationVisible : _visible;
    return TextField(
      controller: confirmation ? _confirmation : _password,
      obscureText: !visible,
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      textInputAction: !confirmation && widget.creating
          ? TextInputAction.next
          : TextInputAction.done,
      onSubmitted: (_) {
        if (confirmation || !widget.creating) _submit();
      },
      onChanged: (_) {
        if (_error != null) setState(() => _error = null);
      },
      decoration: InputDecoration(
        labelText: confirmation ? 'Confirm Password' : 'Password',
        prefixIcon: const Icon(Icons.key_outlined),
        suffixIcon: IconButton(
          tooltip: visible ? 'Hide Password' : 'Show Password',
          icon: Icon(
            visible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          ),
          onPressed: () => setState(() {
            if (confirmation) {
              _confirmationVisible = !visible;
            } else {
              _visible = !visible;
            }
          }),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      scrollable: true,
      icon: Center(
        child: Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: scheme.primary,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Icon(
            widget.creating ? Icons.lock_outline : Icons.lock_open_outlined,
            color: scheme.onPrimary,
            size: 30,
          ),
        ),
      ),
      title: Text(
        widget.creating ? 'Lock Note' : 'Unlock Note',
        textAlign: TextAlign.center,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.creating
                ? 'Choose a password to protect this note.'
                : 'Enter your password to access this note.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          _field(confirmation: false),
          if (widget.creating) ...[
            const SizedBox(height: 12),
            _field(confirmation: true),
            const SizedBox(height: 12),
            const Text(
              'Use at least 8 characters. Forgotten passwords cannot be recovered. Unsaved drafts will be discarded. Older backups and exports may still contain the original text.',
              style: TextStyle(fontSize: 12, height: 1.4),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: scheme.error, fontSize: 13)),
          ],
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _submit,
            icon: Icon(
              widget.creating ? Icons.lock_outline : Icons.lock_open_outlined,
            ),
            label: Text(widget.creating ? 'Lock Note' : 'Unlock Note'),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }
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
