import 'package:flutter/material.dart';

// A small, local-only Markdown subset. No remote images or links are loaded.
List<TextSpan> formattedSpans(String text, TextStyle style) {
  final spans = <TextSpan>[];
  final pattern = RegExp(r'\*\*([^*\n]+)\*\*|_([^_\n]+)_|<u>([^\n]+?)</u>');
  var offset = 0;
  for (final match in pattern.allMatches(text)) {
    spans.add(
      TextSpan(text: text.substring(offset, match.start), style: style),
    );
    spans.add(
      TextSpan(
        text: match.group(1) ?? match.group(2) ?? match.group(3),
        style: style.copyWith(
          fontWeight: match.group(1) != null
              ? FontWeight.bold
              : style.fontWeight,
          fontStyle: match.group(2) != null
              ? FontStyle.italic
              : style.fontStyle,
          decoration: match.group(3) != null
              ? TextDecoration.underline
              : style.decoration,
        ),
      ),
    );
    offset = match.end;
  }
  spans.add(TextSpan(text: text.substring(offset), style: style));
  return spans;
}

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
      TextSpan(
        children: [
          for (final line in text.split('\n')) ...[
            ...formattedSpans(
              line.startsWith('# ')
                  ? line.substring(2)
                  : line.startsWith('- ')
                  ? '• ${line.substring(2)}'
                  : line,
              line.startsWith('# ')
                  ? base.copyWith(fontSize: 22, fontWeight: FontWeight.bold)
                  : base,
            ),
            const TextSpan(text: '\n'),
          ],
        ],
      ),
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
