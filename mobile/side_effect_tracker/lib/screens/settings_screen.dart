import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:side_effect_tracker/data/user_data.dart';
import 'package:side_effect_tracker/logic/app_lock.dart';
import 'package:side_effect_tracker/logic/app_settings.dart';
import 'package:side_effect_tracker/logic/reminders.dart';
import 'package:side_effect_tracker/logic/user_profile.dart';
import 'package:side_effect_tracker/screens/help_screen.dart';
import 'package:side_effect_tracker/screens/profile_screen.dart';

/// Settings button for the top bar.
class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Settings',
      icon: const Icon(Icons.settings_outlined),
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
      ),
    );
  }
}

/// Settings: theme, text size, automatic check, profile and the user's data.
/// Choices are saved on the phone.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  /// The three text sizes. The saved value is matched to the nearest one.
  static const List<double> _scales = [0.9, 1.0, 1.2];

  double _nearestScale(double value) {
    var best = _scales.first;
    for (final scale in _scales) {
      if ((scale - value).abs() < (best - value).abs()) best = scale;
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;

    return ListenableBuilder(
      listenable: Listenable.merge([appSettings, appProfile, appLock, appReminders]),
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(title: const Text('Settings')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Theme', style: textTheme.titleMedium),
              const SizedBox(height: 8),
              SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(value: ThemeMode.system, label: Text('System')),
                  ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                  ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                ],
                selected: {appSettings.themeMode},
                onSelectionChanged: (selection) =>
                    appSettings.setThemeMode(selection.first),
              ),
              const SizedBox(height: 24),
              Text('Text size', style: textTheme.titleMedium),
              const SizedBox(height: 8),
              SegmentedButton<double>(
                segments: const [
                  ButtonSegment(value: 0.9, label: Text('Small')),
                  ButtonSegment(value: 1.0, label: Text('Normal')),
                  ButtonSegment(value: 1.2, label: Text('Large')),
                ],
                selected: {_nearestScale(appSettings.textScale)},
                onSelectionChanged: (selection) =>
                    appSettings.setTextScale(selection.first),
              ),
              const SizedBox(height: 24),
              SwitchListTile(
                key: const Key('autoCheckSwitch'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Check notes automatically'),
                subtitle: const Text(
                  'When you save a diary note, the app checks it against '
                  'your medicines right away.',
                ),
                value: appSettings.autoCheck,
                onChanged: appSettings.setAutoCheck,
              ),
              const Divider(height: 32),
              Text('Profile', style: textTheme.titleMedium),
              ListTile(
                key: const Key('profileTile'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.person_outline),
                title: Text(
                  appProfile.name.isEmpty ? 'Your profile' : appProfile.name,
                ),
                subtitle: Text(
                  appProfile.ageGroup.isEmpty
                      ? 'Name, age group and allergies (optional)'
                      : 'Age group ${appProfile.ageGroup}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
                ),
              ),
              const Divider(height: 32),
              Text('Your data', style: textTheme.titleMedium),
              const Text('Everything is saved on this phone only.'),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.download_outlined),
                title: const Text('Download my data'),
                subtitle: const Text('Copies all your data as text (JSON).'),
                onTap: () => _downloadData(context),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.delete_forever_outlined, color: colors.error),
                title: Text('Delete all my data',
                    style: TextStyle(color: colors.error)),
                subtitle: const Text('Medicines, notes, results, profile, settings.'),
                onTap: () => _confirmDelete(context),
              ),
              const Divider(height: 32),
              Text('Security', style: textTheme.titleMedium),
              SwitchListTile(
                key: const Key('appLockSwitch'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Lock the app'),
                subtitle: const Text(
                  'Ask for your fingerprint or screen lock when the app opens.',
                ),
                value: appLock.enabled,
                onChanged: (on) => _changeLock(context, on),
              ),
              const Divider(height: 32),
              Text('Reminders', style: textTheme.titleMedium),
              for (final reminder in appReminders.all)
                _ReminderTile(reminder: reminder),
              const Divider(height: 32),
              Text('About', style: textTheme.titleMedium),
              ListTile(
                key: const Key('helpTile'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.help_outline),
                title: const Text('Help and AI'),
                subtitle: const Text('How the app works, and the AI permission'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const HelpScreen()),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'SideTrace helps you write down how you feel while taking '
                'medicines and compares your notes with the known side '
                'effects on the drug labels.\n\n'
                'Educational prototype, not medical advice. In an emergency '
                'call 112.',
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Copies all saved data to the clipboard as JSON text.
Future<void> _downloadData(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final text = await UserData.exportJson();
    await Clipboard.setData(ClipboardData(text: text));
    messenger.showSnackBar(SnackBar(
      content: Text(
        'Copied ${text.length} characters. Paste them into a notes app to '
        'keep a copy.',
      ),
    ));
  } catch (_) {
    messenger.showSnackBar(
      const SnackBar(content: Text('Could not copy your data.')),
    );
  }
}

/// Asks first. After "yes", everything is deleted and the welcome screens come back.
Future<void> _confirmDelete(BuildContext context) async {
  final yes = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final colors = Theme.of(dialogContext).colorScheme;
      return AlertDialog(
        title: const Text('Delete all my data?'),
        content: const Text(
          'This removes your medicines, diary notes, check results, profile '
          'and settings from this phone. It cannot be undone.\n\n'
          'Tip: use "Download my data" first if you want a copy.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: colors.error,
              foregroundColor: colors.onError,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete everything'),
          ),
        ],
      );
    },
  );
  if (yes != true || !context.mounted) return;
  // Close Settings first; then the app returns to the welcome screens by itself.
  Navigator.of(context).popUntil((route) => route.isFirst);
  await UserData.deleteAll();
}

/// Turns the app lock on (after one successful check) or off.
Future<void> _changeLock(BuildContext context, bool on) async {
  final messenger = ScaffoldMessenger.of(context);
  if (!on) {
    await appLock.disable();
    return;
  }
  final problem = await appLock.enable();
  if (problem != null) messenger.showSnackBar(SnackBar(content: Text(problem)));
}

/// One reminder row: a switch with the time under it (tap the time to change it).
class _ReminderTile extends StatelessWidget {
  const _ReminderTile({required this.reminder});

  final Reminder reminder;

  Future<void> _toggle(BuildContext context, bool on) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await appReminders.setEnabled(reminder, on);
    if (!ok) {
      messenger.showSnackBar(const SnackBar(
        content: Text('Notifications are not allowed for SideTrace on this phone.'),
      ));
    }
  }

  Future<void> _pickTime(BuildContext context) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: reminder.hourValue,
        minute: reminder.minuteValue,
      ),
    );
    if (picked != null) {
      await appReminders.setTime(reminder, picked.hour, picked.minute);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      key: Key('${reminder.key}ReminderSwitch'),
      contentPadding: EdgeInsets.zero,
      title: Text(reminder.title),
      subtitle: InkWell(
        key: Key('${reminder.key}ReminderTime'),
        onTap: () => _pickTime(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(
            'Every day at ${reminder.timeText} (tap to change)',
            style: TextStyle(color: Theme.of(context).colorScheme.primary),
          ),
        ),
      ),
      value: reminder.enabled,
      onChanged: (on) => _toggle(context, on),
    );
  }
}
