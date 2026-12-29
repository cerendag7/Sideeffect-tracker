import 'package:flutter/material.dart';
import 'package:side_effect_tracker/theme/app_theme.dart';

/// White tile with a small drawing, a title and one short line.
class PictureTile extends StatelessWidget {
  const PictureTile({
    super.key,
    required this.picture,
    required this.title,
    required this.subtitle,
    this.titleKey,
    this.actions = const [],
    this.onTap,
  });

  final Widget picture;
  final String title;
  final String subtitle;
  final Key? titleKey;

  /// Small buttons on the right of the drawing (for example + and -).
  final List<Widget> actions;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      elevation: AppTheme.cardElevation,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 54,
                child: Row(
                  children: [
                    Expanded(
                      child: ExcludeSemantics(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FittedBox(
                              fit: BoxFit.scaleDown, child: picture),
                        ),
                      ),
                    ),
                    ...actions,
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(title, key: titleKey, style: text.titleMedium),
              Text(subtitle, style: text.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

/// Two tiles next to each other, always the same height.
class TileRow extends StatelessWidget {
  const TileRow({super.key, required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: left),
            const SizedBox(width: 12),
            Expanded(child: right),
          ],
        ),
      ),
    );
  }
}
