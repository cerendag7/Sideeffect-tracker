import 'package:flutter/material.dart';
import 'package:side_effect_tracker/logic/user_profile.dart';

/// Edit the profile (name, age group, allergies). Saved on the phone.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final TextEditingController _name =
      TextEditingController(text: appProfile.name);
  late final TextEditingController _allergies =
      TextEditingController(text: appProfile.allergies);
  late String _ageGroup = appProfile.ageGroup;

  @override
  void dispose() {
    _name.dispose();
    _allergies.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    await appProfile.save(
      name: _name.text,
      ageGroup: _ageGroup,
      allergies: _allergies.text,
    );
    messenger.showSnackBar(const SnackBar(content: Text('Profile saved.')));
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Optional. This stays on your phone.'),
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
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              key: const Key('saveProfileButton'),
              onPressed: _save,
              child: const Text('Save'),
            ),
          ),
        ],
      ),
    );
  }
}
