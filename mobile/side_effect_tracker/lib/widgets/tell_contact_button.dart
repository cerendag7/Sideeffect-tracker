import 'package:flutter/material.dart';
import 'package:side_effect_tracker/logic/contact_message.dart';
import 'package:side_effect_tracker/logic/user_profile.dart';
import 'package:side_effect_tracker/screens/profile_screen.dart';
import 'package:url_launcher/url_launcher.dart';

/// "Tell my contact": opens the message app with an emergency text for the saved contact.
/// Without a saved contact it leads to the Profile screen. The app never sends by itself.
class TellContactButton extends StatelessWidget {
  const TellContactButton({super.key, this.symptoms = const []});

  /// Serious symptoms that are put in the message.
  final List<String> symptoms;

  Future<void> _tell(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      final text = emergencyText(userName: appProfile.name, symptoms: symptoms);
      opened = await launchUrl(smsUri(appProfile.contactPhone, text));
    } catch (_) {
      opened = false;
    }
    if (!opened) {
      messenger.showSnackBar(const SnackBar(
        content: Text('Could not open the message app. Call your contact yourself.'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appProfile,
      builder: (context, _) {
        final hasContact = isValidPhone(appProfile.contactPhone);
        final name = appProfile.contactName;
        return OutlinedButton.icon(
          key: const Key('tellContactButton'),
          onPressed: hasContact
              ? () => _tell(context)
              : () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
                  ),
          icon: const Icon(Icons.sms_outlined),
          label: Text(hasContact
              ? (name.isEmpty ? 'Tell my contact' : 'Tell $name')
              : 'Add an emergency contact'),
        );
      },
    );
  }
}
