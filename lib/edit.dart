import 'package:notefy/note_format.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:notefy/storage.dart';
import 'package:notefy/theme.dart';
import 'package:notefy/widgets.dart';

// If [note] is given -> edit that note (Update)
// If [note] is null  -> write a brand new note (Create)
class EditNote extends StatefulWidget {
  final Map<String, String>? note;

  const EditNote({super.key, this.note});

  @override
  State<EditNote> createState() => _EditNoteState();
}

class _EditNoteState extends State<EditNote> {
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  final FocusNode _descriptionFocus = FocusNode();

  late final String _initialTitle;
  late final String _initialDescription;
  bool _dirty = false;
  bool _loadingDraft = true;
  bool _busy = false;
  bool _preview = false;
  bool _draftFailed = false;
  String? _queuedTitle;
  String? _queuedDescription;
  Future<void> _draftWrites = Future<void>.value();
  String? get _draftPath => widget.note?['path'];

  bool get _isEditing => widget.note != null;

  @override
  void initState() {
    super.initState();
    _initialTitle = widget.note?['title'] ?? '';
    _initialDescription = widget.note?['description'] ?? '';

    _titleController = TextEditingController(text: _initialTitle);
    _descriptionController = TextEditingController(text: _initialDescription);

    _titleController.addListener(_onChanged);
    _descriptionController.addListener(_onChanged);
    _recoverDraft();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _descriptionFocus.dispose();
    super.dispose();
  }

  Future<void> _recoverDraft() async {
    try {
      final draft = await loadDraft(_draftPath);
      if (!mounted) return;
      if (draft != null) {
        _titleController.text = draft['title'] as String;
        _descriptionController.text = draft['description'] as String;
      }
    } catch (_) {
      if (mounted) _draftFailed = true;
    } finally {
      if (mounted) {
        setState(() => _loadingDraft = false);
        _onChanged();
      }
    }
  }

  void _onChanged() {
    if (_loadingDraft || _busy) return;
    final title = _titleController.text;
    final description = _descriptionController.text;
    if (_queuedTitle == title && _queuedDescription == description) return;
    _queuedTitle = title;
    _queuedDescription = description;
    final changed =
        title != _initialTitle || description != _initialDescription;
    setState(() => _dirty = changed);
    _draftWrites = _draftWrites.then((_) async {
      try {
        if (changed) {
          await saveDraft(_draftPath, title, description);
        } else {
          await clearDraft(_draftPath);
        }
        if (mounted && _draftFailed) setState(() => _draftFailed = false);
      } catch (_) {
        if (mounted) setState(() => _draftFailed = true);
      }
    });
  }

  void _format(String before, String after) {
    final value = _descriptionController.value;
    final selection = value.selection;
    final start = selection.isValid ? selection.start : value.text.length;
    final end = selection.isValid ? selection.end : start;
    final text = value.text.replaceRange(
      start,
      end,
      '$before${value.text.substring(start, end)}$after',
    );
    _descriptionController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: end + before.length),
    );
    _descriptionFocus.requestFocus();
  }

  void _formatLine(String prefix) {
    final value = _descriptionController.value;
    final offset = value.selection.isValid
        ? value.selection.start
        : value.text.length;
    final start = offset == 0
        ? 0
        : value.text.lastIndexOf('\n', offset - 1) + 1;
    _descriptionController.value = TextEditingValue(
      text: value.text.replaceRange(start, start, prefix),
      selection: TextSelection.collapsed(offset: offset + prefix.length),
    );
    _descriptionFocus.requestFocus();
  }

  // ===== SAVE / UPDATE =====
  Future<void> _save() async {
    if (_busy || _loadingDraft) return;
    String title = _titleController.text.trim();
    String description = _descriptionController.text;

    // completely empty note -> nothing to save
    if (title.isEmpty && description.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 19),
          content: Text('Write something first'),
        ),
      );
      return;
    }

    // no title typed -> use "No Title"
    if (title.isEmpty) {
      title = 'No Title';
    }

    if (_isEditing) {
      // nothing changed -> just go back
      if (!_dirty) {
        Navigator.pop(context, false);
        return;
      }

      // DIALOG: confirm the update
      final ok = await showConfirmDialog(
        context,
        title: 'Update Note?',
        message: 'Your changes will replace the saved version of "$title".',
        confirmText: 'Update',
        cancelText: 'Keep Editing',
        icon: Icons.edit_note,
      );
      if (!ok) return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      await _draftWrites;
      if (_isEditing) {
        await replaceNoteSafely(widget.note!['path']!, title, description);
      } else {
        await saveButton(title, description);
      }
      await clearDraft(_draftPath);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 19),
            content: Text('Could not save note'),
          ),
        );
        setState(() => _busy = false);
      }
    }
  }

  // ===== CANCEL EDITING =====
  Future<void> _cancel() async {
    if (_busy || _loadingDraft) return;
    if (!_dirty) {
      Navigator.pop(context, false);
      return;
    }

    // DIALOG: ask before throwing away what was typed
    final discard = await showConfirmDialog(
      context,
      title: 'Discard changes?',
      message: _isEditing
          ? 'Your edits will not be saved.'
          : 'This note has not been saved yet and will be lost.',
      confirmText: 'Discard',
      cancelText: 'Keep Editing',
      icon: Icons.delete_sweep_outlined,
    );

    if (discard && mounted) {
      setState(() => _busy = true);
      try {
        await _draftWrites;
        await clearDraft(_draftPath);
        if (mounted) Navigator.pop(context, false);
      } catch (_) {
        if (mounted) {
          setState(() => _busy = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 19),
              content: Text('Could not discard draft'),
            ),
          );
        }
      }
    }
  }

  // text field without box / borders, so it feels like writing on paper
  InputDecoration _bare(String hint, {double bottom = 0}) {
    return InputDecoration(
      hintText: hint,
      filled: false,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      contentPadding: EdgeInsets.only(bottom: bottom),
    );
  }

  @override
  Widget build(BuildContext context) {
    // PopScope also catches the phone's back button / back swipe
    return PopScope(
      canPop: !_dirty && !_busy && !_loadingDraft,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _cancel();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Cancel',
            icon: const Icon(Icons.close),
            onPressed: _cancel,
          ),
          title: Text(_isEditing ? 'Edit Note' : 'New Note'),
          actions: [
            const ThemeToggleButton(),

            // Save / Update button lives in the app bar (no floating button)
            Padding(
              padding: const EdgeInsets.only(left: 4, right: 12),
              child: ElevatedButton.icon(
                onPressed: _busy || _loadingDraft ? null : _save,
                icon: const Icon(Icons.check, size: 20),
                label: Text(_isEditing ? 'Update' : 'Save'),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
              ),
            ),
          ],
        ),
        body: _loadingDraft
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 4, 22, 0),
                  child: Column(
                    children: [
                      // TITLE (always one line of text, it only wraps visually)
                      TextField(
                        controller: _titleController,
                        readOnly: _busy,
                        autofocus: !_isEditing,
                        minLines: 1,
                        maxLines: 3,
                        inputFormatters: [
                          FilteringTextInputFormatter.singleLineFormatter,
                        ],
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.sentences,
                        onSubmitted: (_) => _descriptionFocus.requestFocus(),
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                        ),
                        decoration: _bare('Title'),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 10),
                          width: 48,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.secondary,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),

                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            IconButton(
                              tooltip: 'Bold',
                              icon: const Icon(Icons.format_bold),
                              onPressed: _preview || _busy
                                  ? null
                                  : () => _format('**', '**'),
                            ),
                            IconButton(
                              tooltip: 'Italic',
                              icon: const Icon(Icons.format_italic),
                              onPressed: _preview || _busy
                                  ? null
                                  : () => _format('_', '_'),
                            ),
                            IconButton(
                              tooltip: 'Underline',
                              icon: const Icon(Icons.format_underlined),
                              onPressed: _preview || _busy
                                  ? null
                                  : () => _format('<u>', '</u>'),
                            ),
                            IconButton(
                              tooltip: 'Heading',
                              icon: const Icon(Icons.title),
                              onPressed: _preview || _busy
                                  ? null
                                  : () => _formatLine('# '),
                            ),
                            IconButton(
                              tooltip: 'Bullet List',
                              icon: const Icon(Icons.format_list_bulleted),
                              onPressed: _preview || _busy
                                  ? null
                                  : () => _formatLine('- '),
                            ),
                            IconButton(
                              tooltip: _preview ? 'Edit' : 'Preview',
                              icon: Icon(
                                _preview
                                    ? Icons.edit_outlined
                                    : Icons.visibility_outlined,
                              ),
                              onPressed: _busy
                                  ? null
                                  : () => setState(() => _preview = !_preview),
                            ),
                          ],
                        ),
                      ),
                      if (_dirty || _draftFailed)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            _draftFailed
                                ? 'Draft could not be saved'
                                : 'Draft autosave enabled',
                            style: TextStyle(
                              fontSize: 12,
                              color: mutedColorOf(context),
                            ),
                          ),
                        ),
                      Expanded(
                        child: _preview
                            ? SingleChildScrollView(
                                child: FormattedNote(
                                  _descriptionController.text,
                                ),
                              )
                            : TextField(
                                controller: _descriptionController,
                                readOnly: _busy,
                                focusNode: _descriptionFocus,
                                expands: true,
                                minLines: null,
                                maxLines: null,
                                textAlignVertical: TextAlignVertical.top,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                style: const TextStyle(
                                  fontSize: 17,
                                  height: 1.6,
                                ),
                                decoration: _bare(
                                  'Start writing...',
                                  bottom: 16,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
