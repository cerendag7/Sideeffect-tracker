import 'package:flutter/material.dart';
import 'package:side_effect_tracker/logic/risk_level.dart';
import 'package:side_effect_tracker/logic/week_stats.dart';
import 'package:side_effect_tracker/utils/risk_style.dart';

/// Different symptoms per day. The number counts symptoms, not notes: a symptom written in two
/// notes of one day counts once. The bar colour is the risk level of the day; the icon says the same.
/// A day without a checked note shows "–", so it is not confused with 0 symptoms.
class SymptomsPerDayChart extends StatelessWidget {
  const SymptomsPerDayChart({super.key, required this.days});

  final List<DayStats> days;

  static const double _plotHeight = 120;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final most =
        days.fold(1, (m, d) => d.symptoms.length > m ? d.symptoms.length : m);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'The number above each bar is how many different symptoms you '
          'wrote about that day. It is not the number of notes.',
          key: const Key('symptomChartCaption'),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final day in days)
              Expanded(
                child: Tooltip(
                  triggerMode: TooltipTriggerMode.tap,
                  message: _details(day),
                  child: Semantics(
                    label: _details(day),
                    excludeSemantics: true,
                    child: Column(
                      children: [
                        Text(
                          day.checkedNotes == 0
                              ? '–'
                              : '${day.symptoms.length}',
                          style: theme.textTheme.labelLarge,
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 24,
                          height: _plotHeight * day.symptoms.length / most,
                          decoration: BoxDecoration(
                            color: riskColor(day.risk, colors),
                            borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4)),
                          ),
                        ),
                        Container(height: 1, color: colors.outlineVariant),
                        const SizedBox(height: 4),
                        Text(weekdayNames[day.date.weekday - 1],
                            style: theme.textTheme.bodySmall),
                        SizedBox(
                          height: 20,
                          child: day.checkedNotes == 0
                              ? null
                              : Icon(riskIcon(day.risk),
                                  size: 16, color: riskColor(day.risk, colors)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            for (final level in RiskLevel.values.reversed)
              if (days.any((d) => d.checkedNotes > 0 && d.risk == level))
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(riskIcon(level),
                        size: 16, color: riskColor(level, colors)),
                    const SizedBox(width: 4),
                    Text('${level.label} risk',
                        style: theme.textTheme.bodySmall),
                  ],
                ),
            if (days.any((d) => d.checkedNotes == 0))
              Text('– no checked note', style: theme.textTheme.bodySmall),
          ],
        ),
      ],
    );
  }

  String _details(DayStats day) {
    final date = shortDate(day.date);
    if (day.checkedNotes == 0) return '$date: no checked note';
    final notes =
        day.checkedNotes == 1 ? '1 note' : '${day.checkedNotes} notes';
    if (day.symptoms.isEmpty) return '$date: no symptoms in $notes';
    final count = day.symptoms.length;
    return '$date: $count ${count == 1 ? 'symptom' : 'different symptoms'} '
        'in $notes: ${day.symptoms.join(', ')}. ${day.risk.label} risk';
  }
}

/// Most frequent symptoms: on how many days they were seen, as horizontal bars.
class TopSymptomsChart extends StatelessWidget {
  const TopSymptomsChart({super.key, required this.symptomDays});

  final List<MapEntry<String, int>> symptomDays;

  static const int _shown = 5;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rest = symptomDays.length - _shown;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final item in symptomDays.take(_shown))
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(item.key)),
                      const SizedBox(width: 8),
                      Text(item.value == 1 ? '1 day' : '${item.value} days',
                          style: theme.textTheme.labelLarge),
                    ],
                  ),
                  const SizedBox(height: 4),
                  // The full bar is 7 days, so weeks can be compared with each other.
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: item.value / 7,
                      minHeight: 8,
                      color: theme.colorScheme.primary,
                      backgroundColor:
                          theme.colorScheme.surfaceContainerHighest,
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (rest > 0)
          Text(rest == 1 ? 'and 1 more' : 'and $rest more',
              style: theme.textTheme.bodySmall),
      ],
    );
  }
}
