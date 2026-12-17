import 'package:flutter/material.dart';

/// The note text with the phrases in [words] highlighted (bold, with a background colour).
class HighlightedNote extends StatelessWidget {
  const HighlightedNote({super.key, required this.text, required this.words});

  final String text;
  final Iterable<String> words;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Text.rich(TextSpan(
      children: [
        for (final part in splitByWords(text, words))
          TextSpan(
            text: part.text,
            style: part.marked
                ? TextStyle(
                    fontWeight: FontWeight.bold,
                    color: colors.onTertiaryContainer,
                    backgroundColor: colors.tertiaryContainer,
                  )
                : null,
          ),
      ],
    ));
  }
}

/// Splits the text into marked and unmarked parts; joined together they give the same text.
List<({String text, bool marked})> splitByWords(
    String text, Iterable<String> words) {
  final marks = List<bool>.filled(text.length, false);
  for (final word in words) {
    if (word.trim().isEmpty) continue;
    final pattern = RegExp(
      '(?<![\\p{L}\\p{N}])${RegExp.escape(word)}(?![\\p{L}\\p{N}])',
      caseSensitive: false,
      unicode: true,
    );
    for (final match in pattern.allMatches(text)) {
      marks.fillRange(match.start, match.end, true);
    }
  }

  final parts = <({String text, bool marked})>[];
  var start = 0;
  for (var i = 1; i <= text.length; i++) {
    if (i == text.length || marks[i] != marks[start]) {
      parts.add((text: text.substring(start, i), marked: marks[start]));
      start = i;
    }
  }
  return parts;
}
