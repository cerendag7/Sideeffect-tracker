import 'package:flutter/material.dart';
import 'package:side_effect_tracker/logic/alert_rules.dart';
import 'package:side_effect_tracker/models/side_effect.dart';
import 'package:side_effect_tracker/theme/app_theme.dart';

/// "Common" / "Rare" / "Unknown" etiketini küçük renkli bir rozet olarak gösterir.
class FrequencyBadge extends StatelessWidget {
  const FrequencyBadge({super.key, required this.frequency});

  final Frequency frequency;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // Only "Rare" stands out: it is the one to ask a doctor about.
    final rare = alertColors(AlertLevel.warning, colors.brightness);
    final (background, foreground) = switch (frequency) {
      Frequency.common => (
          colors.secondaryContainer,
          colors.onSecondaryContainer,
        ),
      Frequency.rare => (rare.background, rare.foreground),
      Frequency.unknown => (
          colors.surfaceContainerHighest,
          colors.onSurfaceVariant,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        frequency.label,
        style: TextStyle(color: foreground, fontSize: 13, fontWeight: FontWeight.w600),
      ),
    );
  }
}
