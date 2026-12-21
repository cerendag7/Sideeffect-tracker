import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/ai_consent_storage.dart';
import 'package:side_effect_tracker/logic/user_profile.dart';

/// Shown once when the app opens for the first time (and again after "Delete all my data").
/// Step 1: welcome and disclaimer (must be accepted). Step 2: optional profile. Step 3: ready.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _step = 0;
  bool _accepted = false;
  String _ageGroup = '';
  bool _saving = false;
  final TextEditingController _name = TextEditingController();
  final TextEditingController _allergies = TextEditingController();
  final TextEditingController _contactName = TextEditingController();
  final TextEditingController _contactPhone = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _allergies.dispose();
    _contactName.dispose();
    _contactPhone.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    setState(() => _saving = true);
    await appProfile.save(
      name: _name.text,
      ageGroup: _ageGroup,
      allergies: _allergies.text,
      contactName: _contactName.text,
      contactPhone: _contactPhone.text,
    );
    // Under 18: AI stays off ("allow it only if you are 18 or older").
    if (_ageGroup == ageGroups.first) await AiConsentStorage().save(false);
    // The app switches to the main screens by itself when this is saved.
    await appProfile.completeOnboarding();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text('Step ${_step + 1} of 3',
                style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 16),
            if (_step == 0) _welcomeStep(context),
            if (_step == 1) _profileStep(context),
            if (_step == 2) _readyStep(context),
          ],
        ),
      ),
    );
  }

  Widget _welcomeStep(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 36,
          backgroundColor: colors.primary,
          child: Icon(Icons.medication, size: 40, color: colors.onPrimary),
        ),
        const SizedBox(height: 16),
        Text('Welcome to SideTrace', style: textTheme.headlineSmall),
        const SizedBox(height: 8),
        const Text(
          'Write down how you feel while you take medicines. SideTrace '
          'compares your notes with the known side effects on the drug labels.',
        ),
        const SizedBox(height: 16),
        Card(
          color: colors.secondaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Please read: SideTrace is an educational prototype made for a '
              'university project. It is not medical advice and it cannot '
              'diagnose anything. It can miss symptoms. Do not start, stop or '
              'change a medicine because of this app: ask your doctor or '
              'pharmacist. In an emergency call 112 (Turkey, Cyprus and the '
              'EU) and do not wait for this app.',
              style: TextStyle(color: colors.onSecondaryContainer),
            ),
          ),
        ),
        CheckboxListTile(
          key: const Key('disclaimerCheck'),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: const Text('I understand and I want to continue.'),
          value: _accepted,
          onChanged: (value) => setState(() => _accepted = value ?? false),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            key: const Key('onboardingNext'),
            onPressed: _accepted ? () => setState(() => _step = 1) : null,
            child: const Text('Continue'),
          ),
        ),
      ],
    );
  }

  Widget _profileStep(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('About you', style: textTheme.headlineSmall),
        const SizedBox(height: 8),
        const Text(
          'All of this is optional. It stays on your phone. You can change '
          'or delete it later in Settings.',
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('profileName'),
          controller: _name,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Your first name',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        Text('Age group', style: textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final group in ageGroups)
              ChoiceChip(
                label: Text(group),
                selected: _ageGroup == group,
                onSelected: (selected) =>
                    setState(() => _ageGroup = selected ? group : ''),
              ),
          ],
        ),
        if (_ageGroup == ageGroups.first)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'The AI feature is only for people who are 18 or older, so it '
              'will stay off.',
            ),
          ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('profileAllergies'),
          controller: _allergies,
          minLines: 1,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Allergies (for example penicillin)',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 24),
        Text('Emergency contact', style: textTheme.titleMedium),
        const SizedBox(height: 4),
        const Text('Someone to tell if the app finds a serious symptom.'),
        const SizedBox(height: 12),
        TextField(
          key: const Key('contactName'),
          controller: _contactName,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Contact name',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('contactPhone'),
          controller: _contactPhone,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'Contact phone number',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: () => setState(() => _step = 0),
              child: const Text('Back'),
            ),
            FilledButton(
              key: const Key('onboardingNext'),
              onPressed: () => setState(() => _step = 2),
              child: const Text('Continue'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _readyStep(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.check_circle_outline, size: 56, color: colors.primary),
        const SizedBox(height: 16),
        Text('You are all set', style: textTheme.headlineSmall),
        const SizedBox(height: 8),
        const Text(
          '1. Add the medicines you take (Medicines tab).\n'
          '2. Write a short note about how you feel (Diary tab).\n'
          '3. The app checks your note and shows what it found (Report tab).',
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: _saving ? null : () => setState(() => _step = 1),
              child: const Text('Back'),
            ),
            FilledButton(
              key: const Key('onboardingStart'),
              onPressed: _saving ? null : _finish,
              child: const Text('Start'),
            ),
          ],
        ),
      ],
    );
  }
}
