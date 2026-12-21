import 'package:flutter/material.dart';
import 'package:side_effect_tracker/logic/app_settings.dart';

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

/// Settings: theme, text size, automatic check. Choices are saved on the phone.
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

    return ListenableBuilder(
      listenable: appSettings,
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
              Text('About', style: textTheme.titleMedium),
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
