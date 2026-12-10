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
  bool _dirty = false; // true when the user typed something new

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
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _descriptionFocus.dispose();
    super.dispose();
  }

  void _onChanged() {
    final changed =
        _titleController.text != _initialTitle ||
        _descriptionController.text != _initialDescription;
    if (changed != _dirty) {
      setState(() => _dirty = changed);
    }
  }

  // ===== SAVE / UPDATE =====
  Future<void> _save() async {
    String title = _titleController.text.trim();
    String description = _descriptionController.text;

    // completely empty note -> nothing to save
    if (title.isEmpty && description.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Write something first')));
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
        title: 'Update note?',
        message: 'Your changes will replace the saved version of "$title".',
        confirmText: 'Update',
        cancelText: 'Keep editing',
        icon: Icons.edit_note,
      );
      if (!ok) return;

      await updateNote(widget.note!['path']!, title, description);
    } else {
      await saveButton(title, description);
    }

    if (!mounted) return;
    Navigator.pop(context, true); // true = something changed, refresh the list
  }

  // ===== CANCEL EDITING =====
  Future<void> _cancel() async {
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
      cancelText: 'Keep editing',
      icon: Icons.delete_sweep_outlined,
    );

    if (discard && mounted) {
      Navigator.pop(context, false);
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
      canPop: !_dirty,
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
          title: Text(_isEditing ? 'Edit note' : 'New Note'),
          actions: [
            const ThemeToggleButton(),

            // Save / Update button lives in the app bar (no floating button)
            Padding(
              padding: const EdgeInsets.only(left: 4, right: 12),
              child: ElevatedButton.icon(
                onPressed: _save,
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
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 4, 22, 0),
            child: Column(
              children: [
                // TITLE (always one line of text, it only wraps visually)
                TextField(
                  controller: _titleController,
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

                // DESCRIPTION (fills the rest of the screen)
                Expanded(
                  child: TextField(
                    controller: _descriptionController,
                    focusNode: _descriptionFocus,
                    expands: true,
                    minLines: null,
                    maxLines: null,
                    textAlignVertical: TextAlignVertical.top,
                    textCapitalization: TextCapitalization.sentences,
                    style: const TextStyle(fontSize: 17, height: 1.6),
                    decoration: _bare('Start writing...', bottom: 16),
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
