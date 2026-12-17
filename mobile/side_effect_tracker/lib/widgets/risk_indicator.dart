import 'package:flutter/material.dart';
import 'package:side_effect_tracker/logic/risk_level.dart';
import 'package:side_effect_tracker/utils/risk_style.dart';

/// Risk indicator: a bar with three parts, an icon, the level and one sentence.
class RiskIndicator extends StatelessWidget {
  const RiskIndicator(
      {super.key, required this.level, this.incomplete = false});

  final RiskLevel level;

  /// true if some medicines could not be checked: a low level must not give false comfort.
  final bool incomplete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = riskColor(level, theme.colorScheme);

    return Semantics(
      container: true,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(riskIcon(level), color: color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Risk level: ${level.label}',
                        style: theme.textTheme.titleMedium),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ExcludeSemantics(
                child: Row(
                  children: [
                    for (var i = 1; i <= 3; i++) ...[
                      if (i > 1) const SizedBox(width: 4),
                      Expanded(
                        child: Container(
                          height: 8,
                          decoration: BoxDecoration(
                            color: i <= level.index
                                ? color
                                : theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(riskMessage(level)),
              if (incomplete)
                const Text('Not all of your medicines could be checked.'),
              const SizedBox(height: 4),
              Text(
                'Shows the most serious alert below. It is not a diagnosis.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
