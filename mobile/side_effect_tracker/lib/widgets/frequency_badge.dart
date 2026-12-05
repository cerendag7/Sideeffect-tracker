import 'package:flutter/material.dart';
import 'package:side_effect_tracker/models/side_effect.dart';

/// "Common" / "Rare" etiketini küçük renkli bir rozet olarak gösterir.
class FrequencyBadge extends StatelessWidget {
  const FrequencyBadge({super.key, required this.frequency});

  final Frequency frequency;

  @override
  Widget build(BuildContext context) {
    final isCommon = frequency == Frequency.common;
    final background = isCommon ? Colors.green.shade100 : Colors.orange.shade100;
    final foreground = isCommon ? Colors.green.shade900 : Colors.orange.shade900;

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
