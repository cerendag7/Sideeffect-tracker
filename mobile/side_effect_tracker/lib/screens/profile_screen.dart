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
  late final TextEditingController _conditions =
      TextEditingController(text: appProfile.conditions);
  late final TextEditingController _bloodType =
      TextEditingController(text: appProfile.bloodType);
  late final TextEditingController _contactName =
      TextEditingController(text: appProfile.contactName);
  late final TextEditingController _contactPhone =
      TextEditingController(text: appProfile.contactPhone);
  late String _ageGroup = appProfile.ageGroup;
  late bool _pregnant = appProfile.pregnant;
  late bool _breastfeeding = appProfile.breastfeeding;

  @override
  void dispose() {
    _name.dispose();
    _allergies.dispose();
    _conditions.dispose();
    _bloodType.dispose();
    _contactName.dispose();
    _contactPhone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    await appProfile.save(
      name: _name.text,
      ageGroup: _ageGroup,
      allergies: _allergies.text,
      conditions: _conditions.text,
      bloodType: _bloodType.text,
      contactName: _contactName.text,
      contactPhone: _contactPhone.text,
      pregnant: _pregnant,
      breastfeeding: _breastfeeding,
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
          const SizedBox(height: 16),
          TextField(
            key: const Key('profileConditions'),
            controller: _conditions,
            minLines: 1,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Health conditions (for example asthma, pregnant)',
              helperText: 'Used by the Safety check. Separate with commas.',
              border: OutlineInputBorder(),
            ),
          ),
          SwitchListTile(
            key: const Key('profilePregnant'),
            contentPadding: EdgeInsets.zero,
            title: const Text('I am pregnant'),
            subtitle: const Text('The Safety check looks for medicines to avoid.'),
            value: _pregnant,
            onChanged: (value) => setState(() => _pregnant = value),
          ),
          SwitchListTile(
            key: const Key('profileBreastfeeding'),
            contentPadding: EdgeInsets.zero,
            title: const Text('I am breastfeeding'),
            value: _breastfeeding,
            onChanged: (value) => setState(() => _breastfeeding = value),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('profileBloodType'),
            controller: _bloodType,
            decoration: const InputDecoration(
              labelText: 'Blood type (for the emergency card)',
              helperText: 'For example A Rh+',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 24),
          Text('Emergency contact', style: textTheme.titleMedium),
          const SizedBox(height: 4),
          const Text(
            'Someone to tell if the app finds a serious symptom. The app only '
            'opens your message app; you press send.',
          ),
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
