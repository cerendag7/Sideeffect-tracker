import 'package:flutter/material.dart';

/// Small red "SERIOUS" label next to an urgent symptom.
class SeriousTag extends StatelessWidget {
  const SeriousTag({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: colors.error,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        'SERIOUS',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colors.onError,
              fontWeight: FontWeight.bold,
            ),
      ),
    );
  }
}
