import 'package:flutter/material.dart';
import 'package:side_effect_tracker/logic/alert_rules.dart';

/// Uyarıyı önem düzeyine göre renkli bir kartta gösterir.
class AlertCard extends StatelessWidget {
  const AlertCard({super.key, required this.alert, this.subtitle});

  final Alert alert;

  /// İsteğe bağlı ek satır (ör. hangi ilaçla ilgili olduğu).
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    // Önem düzeyine göre renk ve ikon: acil = kırmızı, uyarı = turuncu, bilgi = mavi.
    final Color background = switch (alert.level) {
      AlertLevel.urgent => Colors.red.shade100,
      AlertLevel.warning => Colors.orange.shade100,
      AlertLevel.info => Colors.blue.shade50,
    };
    final Color foreground = switch (alert.level) {
      AlertLevel.urgent => Colors.red.shade900,
      AlertLevel.warning => Colors.orange.shade900,
      AlertLevel.info => Colors.blue.shade900,
    };
    final IconData icon = switch (alert.level) {
      AlertLevel.urgent => Icons.error,
      AlertLevel.warning => Icons.warning_amber,
      AlertLevel.info => Icons.info_outline,
    };

    return Card(
      color: background,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: foreground, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    alert.title,
                    style: TextStyle(
                      color: foreground,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(alert.message, style: TextStyle(color: foreground)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle!,
                      style: TextStyle(
                        color: foreground,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
