import 'package:flutter/material.dart';
import 'package:side_effect_tracker/models/side_effect.dart';

/// "Common" / "Rare" / "Unknown" etiketini küçük renkli bir rozet olarak gösterir.
class FrequencyBadge extends StatelessWidget {
  const FrequencyBadge({super.key, required this.frequency});

  final Frequency frequency;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (frequency) {
      Frequency.common => (Colors.green.shade100, Colors.green.shade900),
      Frequency.rare => (Colors.orange.shade100, Colors.orange.shade900),
      Frequency.unknown => (Colors.grey.shade300, Colors.grey.shade800),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        frequency.label,
        style: TextStyle(color: foreground, fontWeight: FontWeight.bold),
      ),
    );
  }
}
