import 'package:flutter/material.dart';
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

/// Small red phone button for the top bar of every main screen.
class EmergencyButton extends StatelessWidget {
  const EmergencyButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Call 112',
      icon: Icon(
        Icons.local_phone,
        color: Theme.of(context).colorScheme.error,
      ),
      onPressed: () => confirmAndDialEmergency(context),
    );
  }
}

/// Bigger button shown under a high-risk result.
class CallEmergencyButton extends StatelessWidget {
  const CallEmergencyButton({super.key});

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    return OutlinedButton.icon(
      onPressed: () => confirmAndDialEmergency(context),
      icon: Icon(Icons.local_phone, color: error),
      label: Text('Call 112', style: TextStyle(color: error)),
      style: OutlinedButton.styleFrom(side: BorderSide(color: error)),
    );
  }
}
