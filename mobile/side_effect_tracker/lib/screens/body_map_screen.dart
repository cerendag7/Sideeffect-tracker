import 'package:flutter/material.dart';
import 'package:side_effect_tracker/logic/body_map.dart';
import 'package:side_effect_tracker/widgets/body_figure.dart';

/// Body map: tap where it hurts, choose what it feels like, and a sentence is added to the diary note.
/// The screen only returns the sentence (Navigator.pop); the diary screen adds it to the note.
class BodyMapScreen extends StatefulWidget {
  const BodyMapScreen({super.key});

  @override
  State<BodyMapScreen> createState() => _BodyMapScreenState();
}

class _BodyMapScreenState extends State<BodyMapScreen> {
  BodyPart? _part;
  Sensation? _sensation;

  String? get _sentence => (_part == null || _sensation == null)
      ? null
      : bodySentence(_part!, _sensation!);

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final sentence = _sentence;
    return Scaffold(
      appBar: AppBar(title: const Text('Body map')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('1. Tap the place', style: textTheme.titleMedium),
          const SizedBox(height: 12),
          Center(
            child: BodyFigure(
              selected: _part,
              onSelect: (part) => setState(() => _part = part),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final part in [BodyPart.back, BodyPart.wholeBody])
                ChoiceChip(
                  key: Key('bodyPart_${part.name}'),
                  label: Text(part == BodyPart.back ? 'Back' : 'Whole body'),
                  selected: _part == part,
                  onSelected: (_) => setState(() => _part = part),
                ),
            ],
          ),
          if (_part != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Selected: ${_part!.label}'),
            ),
          const SizedBox(height: 16),
          Text('2. What does it feel like?', style: textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final sensation in Sensation.values)
                ChoiceChip(
                  key: Key('sensation_${sensation.name}'),
                  label: Text(sensation.label),
                  selected: _sensation == sensation,
                  onSelected: (_) => setState(() => _sensation = sensation),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (sentence != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text('Your note will get: "$sentence"'),
              ),
            ),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const Key('bodyMapAdd'),
            onPressed: sentence == null ? null : () => Navigator.pop(context, sentence),
            icon: const Icon(Icons.add),
            label: const Text('Add to my note'),
          ),
        ],
      ),
    );
  }
}
