import 'package:flutter/material.dart';
import 'package:side_effect_tracker/logic/week_stats.dart' show shortDate;
import 'package:side_effect_tracker/models/medicine.dart';

/// "How long will you take it?": long term, until I feel better, or a few days.
/// The medicine list screen keeps the chosen values; this widget only shows them.
class MedicineDuration extends StatelessWidget {
  const MedicineDuration({
    super.key,
    required this.type,
    required this.start,
    required this.end,
    required this.onType,
    required this.onStart,
    required this.onEnd,
  });

  final String type;
  final DateTime start;
  final DateTime end;
  final ValueChanged<String> onType;
  final ValueChanged<DateTime> onStart;
  final ValueChanged<DateTime> onEnd;

  static const List<(String, String)> _options = [
    (Medicine.regular, 'Long term'),
    (Medicine.untilBetter, 'Until I feel better'),
    (Medicine.setDays, 'A few days'),
  ];

  Future<void> _pick(BuildContext context, DateTime initial,
      ValueChanged<DateTime> onPicked) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      // A short course may have started days ago.
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 2, 12, 31),
    );
    if (picked != null) onPicked(DateTime(picked.year, picked.month, picked.day));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('How long will you take it?',
            style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          children: [
            for (final (value, label) in _options)
              ChoiceChip(
                key: Key('medicineType_$value'),
                label: Text(label),
                selected: type == value,
                onSelected: (_) => onType(value),
              ),
          ],
        ),
        if (type != Medicine.regular)
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                key: const Key('medicineStartDate'),
                onPressed: () => _pick(context, start, onStart),
                icon: const Icon(Icons.event_outlined),
                label: Text('From ${shortDate(start)}'),
              ),
              if (type == Medicine.setDays)
                TextButton.icon(
                  key: const Key('medicineEndDate'),
                  onPressed: () => _pick(context, end, onEnd),
                  icon: const Icon(Icons.event_available_outlined),
                  label: Text('Until ${shortDate(end)}'),
                ),
            ],
          ),
      ],
    );
  }
}
