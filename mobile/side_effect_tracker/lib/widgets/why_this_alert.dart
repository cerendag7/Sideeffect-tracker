import 'package:flutter/material.dart';

/// "Why this alert?" below an alert: which words of the note and which rule.
class WhyThisAlert extends StatelessWidget {
  const WhyThisAlert({super.key, required this.words, required this.reason});

  /// The user's own words; empty if no exact phrase is in the note.
  final List<String> words;
  final String reason;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ExpansionTile(
      title: const Text('Why this alert?'),
      leading: const Icon(Icons.help_outline),
      dense: true,
      shape: const Border(),
      tilePadding: const EdgeInsets.symmetric(horizontal: 8),
      childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Words in your note', style: theme.textTheme.labelLarge),
        const SizedBox(height: 4),
        if (words.isEmpty)
          const Text('The app understood this from the whole note, '
              'not from one exact phrase.')
        else
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [for (final w in words) Chip(label: Text('“$w”'))],
          ),
        const SizedBox(height: 8),
        Text('Rule', style: theme.textTheme.labelLarge),
        const SizedBox(height: 4),
        Text(reason),
      ],
    );
  }
}
