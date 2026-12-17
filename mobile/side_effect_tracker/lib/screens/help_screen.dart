import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/ai_consent_storage.dart';
import 'package:side_effect_tracker/logic/risk_level.dart';
import 'package:side_effect_tracker/utils/risk_style.dart';
import 'package:side_effect_tracker/widgets/ai_consent.dart';

/// Help button in the top bar.
class HelpButton extends StatelessWidget {
  const HelpButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Help and AI',
      icon: const Icon(Icons.help_outline),
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const HelpScreen()),
      ),
    );
  }
}

/// Help screen: how it works, risk levels, AI permission, limits.
class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  final AiConsentStorage _storage = AiConsentStorage();
  bool _aiAllowed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final allowed = await _storage.isAllowed();
    if (mounted) setState(() => _aiAllowed = allowed);
  }

  Future<void> _setAi(bool allowed) async {
    setState(() => _aiAllowed = allowed);
    await _storage.save(allowed);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Help')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: colors.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'In an emergency call your local emergency number (112 in '
                'Turkey, Cyprus and the EU). Do not wait for this app.',
                style: TextStyle(color: colors.onErrorContainer),
              ),
            ),
          ),
          _Section(title: 'AI permission', children: [
            SwitchListTile(
              key: const Key('aiSwitch'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Use AI (Google Gemini)'),
              subtitle: Text(_aiAllowed ? 'On' : 'Off'),
              value: _aiAllowed,
              onChanged: _setAi,
            ),
            const AiConsentText(),
          ]),
          const _Section(title: 'How it works', children: [
            Text('1. Add your medicines. You can type the name or take a photo '
                'of the box.\n'
                '2. Write or say how you feel in the diary.\n'
                '3. Check the note. The app looks for symptoms in it and '
                'compares them with the labels of your medicines.\n'
                '4. Open "Why this alert?" to see which of your words were '
                'used.'),
          ]),
          _Section(title: 'Risk levels', children: [
            for (final (level, text) in const [
              (RiskLevel.high, 'An emergency symptom. Get medical help now.'),
              (
                RiskLevel.medium,
                'A rare side effect or a serious label warning. Talk to your '
                    'doctor or pharmacist.'
              ),
              (
                RiskLevel.low,
                'Any other symptom. Tell your doctor if it continues or gets '
                    'worse.'
              ),
              (RiskLevel.none, 'No symptom was found in the note.'),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(riskIcon(level), color: riskColor(level, colors)),
                    const SizedBox(width: 8),
                    Expanded(child: Text('${level.label}: $text')),
                  ],
                ),
              ),
          ]),
          const _Section(title: 'Voice and photos', children: [
            Text('Voice notes use the speech service of your phone, which may '
                'send the sound to its maker (often Google). Speak English and '
                'read the text before you save it.\n\n'
                'A photo can be misread. Compare the result with the box before '
                'you add a medicine. This app does not keep the photo.'),
          ]),
          const _Section(title: 'Limits', children: [
            Text('This is an educational prototype, not medical advice. It can '
                'miss symptoms and it cannot tell what caused them. Do not stop '
                'or change a medicine because of this app: ask your doctor or '
                'pharmacist.'),
          ]),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: Theme.of(context).textTheme.titleLarge),
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}
