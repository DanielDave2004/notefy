import 'package:flutter/material.dart';

import 'package:notefy/rich_note.dart';

class FormattedNote extends StatelessWidget {
  final String text;
  const FormattedNote(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(
      fontSize: 17,
      height: 1.6,
      color: Theme.of(context).colorScheme.onSurface,
    );
    return SelectableText.rich(
      TextSpan(style: base, children: RichNoteData.parse(text).spans(base)),
    );
  }
}

Widget highlightedText(
  BuildContext context,
  String text,
  String query,
  TextStyle style,
  int maxLines,
) {
  if (query.isEmpty)
    return Text(
      text,
      style: style,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
    );
  final matches = RegExp(
    RegExp.escape(query),
    caseSensitive: false,
  ).allMatches(text);
  final spans = <TextSpan>[];
  var offset = 0;
  for (final match in matches) {
    spans.add(TextSpan(text: text.substring(offset, match.start)));
    spans.add(
      TextSpan(
        text: match.group(0),
        style: const TextStyle(
          backgroundColor: Color(0xFFFFD180),
          color: Color(0xFF2B1A00),
        ),
      ),
    );
    offset = match.end;
  }
  spans.add(TextSpan(text: text.substring(offset)));
  return Text.rich(
    TextSpan(children: spans),
    style: style,
    maxLines: maxLines,
    overflow: TextOverflow.ellipsis,
  );
}
