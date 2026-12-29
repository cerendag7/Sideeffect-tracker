import 'package:flutter/material.dart';
import 'package:side_effect_tracker/theme/app_theme.dart';
import 'package:url_launcher/url_launcher.dart';

/// Local emergency number (Turkey, Cyprus and the EU).
const String emergencyNumber = '112';

/// Asks first, then opens the phone app with 112 ready. The app never calls by itself.
Future<void> confirmAndDialEmergency(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final yes = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Call 112?'),
      content: const Text(
        'This opens your phone app with 112 ready to dial. '
        'Use it only in a real emergency.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Open dialer'),
        ),
      ],
    ),
  );
  if (yes != true) return;

  var opened = false;
  try {
    opened = await launchUrl(Uri(scheme: 'tel', path: emergencyNumber));
  } catch (_) {
    opened = false;
  }
  if (!opened) {
    messenger.showSnackBar(const SnackBar(
      content: Text('Could not open the phone app. Call 112 yourself.'),
    ));
  }
}

/// Small red "112" button for the top bar of every main screen.
class EmergencyButton extends StatelessWidget {
  const EmergencyButton({super.key});

  @override
  Widget build(BuildContext context) {
    // White pill with red text: readable on the navy, the red and the light background.
    return Tooltip(
      message: 'Call $emergencyNumber',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: TextButton.icon(
          style: TextButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: const Color(0xFFC2261D),
            minimumSize: const Size(48, 36),
            padding: const EdgeInsets.symmetric(horizontal: 12),
          ),
          onPressed: () => confirmAndDialEmergency(context),
          icon: const Icon(Icons.local_phone, size: 18),
          label: const Text(emergencyNumber),
        ),
      ),
    );
  }
}

/// Bigger button shown under a high-risk result.
class CallEmergencyButton extends StatelessWidget {
  const CallEmergencyButton({super.key});

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      style: AppTheme.emergencyButton,
      onPressed: () => confirmAndDialEmergency(context),
      icon: const Icon(Icons.local_phone),
      label: const Text('Call 112'),
    );
  }
}
