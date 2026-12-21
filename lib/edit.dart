import 'package:notefy/rich_note.dart';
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
  late final RichNoteController _descriptionController;
  final FocusNode _descriptionFocus = FocusNode();

  late final String _initialTitle;
  late final String _initialDescription;
  bool _toolbarExpanded = false;
  bool _dirty = false;
  bool _loadingDraft = true;
  bool _busy = false;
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
    _initialDescription = RichNoteData.parse(
      widget.note?['description'] ?? '',
    ).encode();

    _titleController = TextEditingController(text: _initialTitle);
    _descriptionController = RichNoteController(_initialDescription);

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
        _descriptionController.load(draft['description'] as String);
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
    final description = _descriptionController.encoded;
    if (_queuedTitle == title && _queuedDescription == description) {
      setState(() {});
      return;
    }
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

  Widget _toolButton(
    String label,
    IconData icon,
    VoidCallback? action, {
    bool selected = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: label,
      icon: Icon(icon, size: 21),
      onPressed: _busy ? null : action,
      style: IconButton.styleFrom(
        minimumSize: const Size(40, 44),
        padding: const EdgeInsets.all(8),
        backgroundColor: selected
            ? scheme.primaryContainer
            : Colors.transparent,
        foregroundColor: selected
            ? scheme.onPrimaryContainer
            : scheme.onSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
    );
  }

  Widget _formatButton(
    String label,
    IconData icon,
    int flag, {
    bool line = false,
  }) {
    return _toolButton(label, icon, () {
      _descriptionController.toggle(flag, line: line);
      _descriptionFocus.requestFocus();
    }, selected: _descriptionController.active(flag));
  }

  Widget _listButton(String label, IconData icon, String prefix) {
    return _toolButton(label, icon, () {
      _descriptionController.insertListPrefix(prefix);
      _descriptionFocus.requestFocus();
    });
  }

  Widget _formatToolbar() {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_toolbarExpanded) ...[
            Row(
              children: [
                Expanded(
                  child: _formatButton(
                    'Strikethrough',
                    Icons.format_strikethrough,
                    strikeFlag,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _formatButton(
                    'Heading',
                    Icons.title,
                    headingFlag,
                    line: true,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _listButton(
                    'Numbered List',
                    Icons.format_list_numbered,
                    '1. ',
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _listButton(
                    'Checklist',
                    Icons.check_box_outlined,
                    '☐ ',
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _toolButton(
                    'Undo',
                    Icons.undo,
                    _descriptionController.canUndo
                        ? _descriptionController.undo
                        : null,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _toolButton(
                    'Redo',
                    Icons.redo,
                    _descriptionController.canRedo
                        ? _descriptionController.redo
                        : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Divider(height: 1, color: scheme.outlineVariant),
            const SizedBox(height: 4),
          ],
          Row(
            children: [
              Expanded(
                child: IconButton(
                  tooltip: _toolbarExpanded
                      ? 'Collapse Formatting'
                      : 'Expand Formatting',
                  onPressed: _busy
                      ? null
                      : () {
                          setState(() => _toolbarExpanded = !_toolbarExpanded);
                        },
                  icon: Icon(
                    _toolbarExpanded
                        ? Icons.keyboard_arrow_down
                        : Icons.keyboard_arrow_up,
                  ),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    foregroundColor: scheme.onSurface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _formatButton('Bold', Icons.format_bold, boldFlag),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _formatButton('Italic', Icons.format_italic, italicFlag),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _formatButton(
                  'Underline',
                  Icons.format_underlined,
                  underlineFlag,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _listButton(
                  'Bullet List',
                  Icons.format_list_bulleted,
                  '• ',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ===== SAVE / UPDATE =====
  Future<void> _save() async {
    if (_busy || _loadingDraft) return;
    String title = _titleController.text.trim();
    String description = _descriptionController.encoded;

    // completely empty note -> nothing to save
    if (title.isEmpty && _descriptionController.text.trim().isEmpty) {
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
        resizeToAvoidBottomInset: true,
        body: _loadingDraft
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(
                child: Column(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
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
                              onSubmitted: (_) =>
                                  _descriptionFocus.requestFocus(),
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                height: 1.2,
                              ),
                              decoration: _bare('Title'),
                            ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                margin: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                width: 48,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.secondary,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),

                            Expanded(
                              child: TextField(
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
                            Divider(
                              height: 1,
                              color: Theme.of(
                                context,
                              ).colorScheme.outlineVariant,
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 12,
                                runSpacing: 4,
                                children: [
                                  Text(
                                    "${_descriptionController.text.trim().isEmpty ? 0 : _descriptionController.text.trim().split(RegExp(r'\s+')).length} Words · ${_descriptionController.text.runes.length} Characters",
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: mutedColorOf(context),
                                    ),
                                  ),
                                  if (_dirty || _draftFailed)
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          _draftFailed
                                              ? Icons.error_outline
                                              : Icons.save_outlined,
                                          size: 14,
                                          color: mutedColorOf(context),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          _draftFailed
                                              ? 'Draft save failed'
                                              : 'Autosave enabled',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: mutedColorOf(context),
                                          ),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _formatToolbar(),
                  ],
                ),
              ),
      ),
    );
  }
}
