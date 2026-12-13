import 'dart:convert';
import 'package:flutter/material.dart';

// Keep the existing string-based storage, backup and encryption contracts.
const _richPrefix = 'NOTEFY_RICH_V1:';
const boldFlag = 1;
const italicFlag = 2;
const underlineFlag = 4;
const strikeFlag = 8;
const headingFlag = 16;

class RichNoteData {
  final String text;
  final List<int> styles;
  RichNoteData(this.text, this.styles);

  factory RichNoteData.parse(String source) {
    if (source.startsWith(_richPrefix)) {
      try {
        final data = jsonDecode(source.substring(_richPrefix.length)) as Map;
        final text = data['text'] as String;
        final styles = List<int>.filled(text.length, 0);
        for (final run in data['runs'] as List) {
          final start = run[0] as int;
          final end = run[1] as int;
          final flags = run[2] as int;
          if (start < 0 ||
              end < start ||
              end > text.length ||
              flags < 0 ||
              flags > 31) {
            throw const FormatException('Invalid formatting range');
          }
          styles.fillRange(start, end, flags);
        }
        return RichNoteData(text, styles);
      } catch (_) {
        return RichNoteData(source, List.filled(source.length, 0));
      }
    }
    final text = StringBuffer();
    final styles = <int>[];
    void append(String value, int flags) {
      text.write(value);
      styles.addAll(List.filled(value.length, flags));
    }

    final lines = source.split('\n');
    final pattern = RegExp(r'\*\*([^*\n]+)\*\*|_([^_\n]+)_|<u>([^\n]+?)</u>');
    for (var i = 0; i < lines.length; i++) {
      var line = lines[i];
      var flags = 0;
      if (line.startsWith('# ')) {
        flags = headingFlag;
        line = line.substring(2);
      } else if (line.startsWith('- ')) {
        line = '• ${line.substring(2)}';
      }
      var offset = 0;
      for (final match in pattern.allMatches(line)) {
        append(line.substring(offset, match.start), flags);
        append(
          match.group(1) ?? match.group(2) ?? match.group(3)!,
          flags |
              (match.group(1) != null
                  ? boldFlag
                  : match.group(2) != null
                  ? italicFlag
                  : underlineFlag),
        );
        offset = match.end;
      }
      append(line.substring(offset), flags);
      if (i < lines.length - 1) append('\n', 0);
    }
    return RichNoteData(text.toString(), styles);
  }

  String encode() {
    // Encode even unformatted new text so literal Markdown stays literal.
    final runs = <List<int>>[];
    var start = 0;
    while (start < styles.length) {
      var end = start + 1;
      while (end < styles.length && styles[end] == styles[start]) {
        end++;
      }
      if (styles[start] != 0) runs.add([start, end, styles[start]]);
      start = end;
    }
    return '$_richPrefix${jsonEncode({'text': text, 'runs': runs})}';
  }

  List<TextSpan> spans(TextStyle base) {
    final result = <TextSpan>[];
    var start = 0;
    while (start < text.length) {
      final flags = styles[start];
      var end = start + 1;
      while (end < text.length && styles[end] == flags) {
        end++;
      }
      result.add(
        TextSpan(
          text: text.substring(start, end),
          style: richStyle(base, flags),
        ),
      );
      start = end;
    }
    return result;
  }
}

String plainNoteText(String source) => RichNoteData.parse(source).text;

TextStyle richStyle(TextStyle base, int flags) => base.copyWith(
  fontWeight: flags & (boldFlag | headingFlag) != 0
      ? FontWeight.bold
      : base.fontWeight,
  fontStyle: flags & italicFlag != 0 ? FontStyle.italic : base.fontStyle,
  fontSize: flags & headingFlag != 0 ? 22 : base.fontSize,
  decoration: TextDecoration.combine([
    if (flags & underlineFlag != 0) TextDecoration.underline,
    if (flags & strikeFlag != 0) TextDecoration.lineThrough,
  ]),
);

class RichNoteController extends TextEditingController {
  List<int> _styles = [];
  int _typingStyle = 0;
  final _undo = <(TextEditingValue, List<int>)>[];
  final _redo = <(TextEditingValue, List<int>)>[];

  RichNoteController(String source) {
    load(source);
  }

  String get encoded => RichNoteData(text, _styles).encode();
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  void load(String source) {
    final data = RichNoteData.parse(source);
    _styles = List.of(data.styles);
    _typingStyle = 0;
    _undo.clear();
    _redo.clear();
    super.value = TextEditingValue(
      text: data.text,
      selection: TextSelection.collapsed(offset: data.text.length),
    );
  }

  void _remember() {
    _undo.add((value, List.of(_styles)));
    if (_undo.length > 100) _undo.removeAt(0);
    _redo.clear();
  }

  @override
  set value(TextEditingValue next) {
    final previous = super.value;
    if (next.text != previous.text) {
      _remember();
      var start = 0;
      // Prefer the actual selection when replacing a range, including repeated text.
      final selection = previous.selection;
      if (selection.isValid &&
          selection.end <= previous.text.length &&
          next.text.startsWith(previous.text.substring(0, selection.start)) &&
          next.text.endsWith(previous.text.substring(selection.end)) &&
          next.text.length >=
              selection.start + previous.text.length - selection.end) {
        start = selection.start;
        final tail = previous.text.length - selection.end;
        _styles.replaceRange(
          start,
          selection.end,
          List.filled(next.text.length - start - tail, _typingStyle),
        );
      } else {
        while (start < previous.text.length &&
            start < next.text.length &&
            previous.text.codeUnitAt(start) == next.text.codeUnitAt(start)) {
          start++;
        }
        var oldEnd = previous.text.length;
        var newEnd = next.text.length;
        while (oldEnd > start &&
            newEnd > start &&
            previous.text.codeUnitAt(oldEnd - 1) ==
                next.text.codeUnitAt(newEnd - 1)) {
          oldEnd--;
          newEnd--;
        }
        _styles.replaceRange(
          start,
          oldEnd,
          List.filled(newEnd - start, _typingStyle),
        );
      }
    } else if (next.selection != previous.selection &&
        next.selection.isValid &&
        next.selection.isCollapsed) {
      final offset = next.selection.start;
      _typingStyle = offset > 0 && offset <= _styles.length
          ? _styles[offset - 1]
          : 0;
    }
    super.value = next;
  }

  bool active(int flag) {
    final sel = selection;
    if (!sel.isValid || sel.isCollapsed || sel.end > text.length)
      return _typingStyle & flag != 0;
    return _styles
        .sublist(sel.start, sel.end)
        .every((style) => style & flag != 0);
  }

  void toggle(int flag, {bool line = false}) {
    final sel = selection;
    var start = sel.isValid && sel.end <= text.length ? sel.start : text.length;
    var end = sel.isValid && sel.end <= text.length ? sel.end : start;
    if (line) {
      start = start == 0 ? 0 : text.lastIndexOf('\n', start - 1) + 1;
      final next = text.indexOf('\n', end);
      end = next < 0 ? text.length : next;
    }
    final enabled = start == end
        ? _typingStyle & flag != 0
        : _styles.sublist(start, end).every((style) => style & flag != 0);
    if (start != end) {
      _remember();
      for (var i = start; i < end; i++) {
        _styles[i] = enabled ? _styles[i] & ~flag : _styles[i] | flag;
      }
    }
    _typingStyle = enabled ? _typingStyle & ~flag : _typingStyle | flag;
    notifyListeners();
  }

  void insertListPrefix(String prefix) {
    final offset = selection.isValid && selection.end <= text.length
        ? selection.start
        : text.length;
    final start = offset == 0 ? 0 : text.lastIndexOf('\n', offset - 1) + 1;
    _remember();
    _styles.insertAll(start, List.filled(prefix.length, 0));
    super.value = TextEditingValue(
      text: text.replaceRange(start, start, prefix),
      selection: TextSelection.collapsed(offset: offset + prefix.length),
    );
  }

  void undo() => _restore(_undo, _redo);
  void redo() => _restore(_redo, _undo);
  void _restore(
    List<(TextEditingValue, List<int>)> from,
    List<(TextEditingValue, List<int>)> to,
  ) {
    if (from.isEmpty) return;
    to.add((value, List.of(_styles)));
    final snapshot = from.removeLast();
    _styles = snapshot.$2;
    _typingStyle = 0;
    super.value = snapshot.$1;
    notifyListeners();
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final base = style ?? const TextStyle();
    if (!withComposing ||
        !value.isComposingRangeValid ||
        value.composing.isCollapsed) {
      return TextSpan(
        style: base,
        children: RichNoteData(text, _styles).spans(base),
      );
    }
    // Keep the IME composing underline visible without exposing markup.
    final spans = <TextSpan>[];
    var start = 0;
    while (start < text.length) {
      final composing =
          start >= value.composing.start && start < value.composing.end;
      final flags = _styles[start] | (composing ? underlineFlag : 0);
      var end = start + 1;
      while (end < text.length) {
        final nextComposing =
            end >= value.composing.start && end < value.composing.end;
        if ((_styles[end] | (nextComposing ? underlineFlag : 0)) != flags)
          break;
        end++;
      }
      spans.add(
        TextSpan(
          text: text.substring(start, end),
          style: richStyle(base, flags),
        ),
      );
      start = end;
    }
    return TextSpan(style: base, children: spans);
  }
}
