import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/ai_consent_storage.dart';

/// The permission text in one place: the card, the dialog and the Help screen show the same.
const List<String> aiConsentPoints = [
  'What is sent to Google Gemini: the text of the note you check, and a photo '
      'of a medicine box if you take one. For the weekly summary only symptom '
      'names and counts.',
  'This project uses the free Gemini service. Google may use what is sent to '
      'improve its products, and people at Google may read it. Do not write '
      'names or other private details.',
  'Allow it only if you are 18 or older.',
  'Without AI the app still works. It looks for known words in your note and '
      'finds fewer symptoms. The note goes to the server of this project, '
      'but not to Google.',
];

/// Shows the permission text as bullet points.
class AiConsentText extends StatelessWidget {
  const AiConsentText({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final point in aiConsentPoints)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('•  '),
                Expanded(child: Text(point)),
              ],
            ),
          ),
      ],
    );
  }
}

/// Asks for permission and saves the answer. Tapping outside counts as no answer (false).
Future<bool> askAiConsent(BuildContext context) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Allow AI?'),
      content: const SingleChildScrollView(child: AiConsentText()),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text("Don't allow"),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Allow'),
        ),
      ],
    ),
  );
  if (answer != null) await AiConsentStorage().save(answer);
  return answer ?? false;
}

/// Card shown until the user answers. It never blocks a check: an emergency alert does not wait.
class AiConsentCard extends StatefulWidget {
  const AiConsentCard({super.key});

  @override
  State<AiConsentCard> createState() => _AiConsentCardState();
}

class _AiConsentCardState extends State<AiConsentCard> {
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    AiConsentStorage.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    AiConsentStorage.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final answer = await AiConsentStorage().load();
    if (mounted) setState(() => _visible = answer == null);
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Find more symptoms with AI?',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            const Text(
                'AI understands everyday wording better. It is off until '
                'you allow it.'),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('aiConsentButton'),
              onPressed: () => askAiConsent(context),
              child: const Text('Read and decide'),
            ),
          ],
        ),
      ),
    );
  }
}
