import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/logic/app_events.dart';
import 'package:side_effect_tracker/logic/user_profile.dart';
import 'package:side_effect_tracker/screens/help_screen.dart';
import 'package:side_effect_tracker/screens/profile_screen.dart';
import 'package:side_effect_tracker/screens/reports_screen.dart';
import 'package:side_effect_tracker/screens/safety_screen.dart';
import 'package:side_effect_tracker/screens/settings_screen.dart';
import 'package:side_effect_tracker/screens/stock_screen.dart';
import 'package:side_effect_tracker/theme/app_theme.dart';
import 'package:side_effect_tracker/widgets/emergency_button.dart';

/// Side menu: everything that is not needed every day, and 112 at the bottom.
class AppMenu extends StatelessWidget {
  const AppMenu({super.key, required this.api});

  final ApiClient api;

  @override
  Widget build(BuildContext context) {
    // Closes the menu first, then opens the screen.
    void open(Widget screen) {
      final navigator = Navigator.of(context);
      navigator.pop();
      navigator.push(MaterialPageRoute<void>(builder: (_) => screen));
    }

    Widget item(String key, IconData icon, String label, VoidCallback onTap) =>
        ListTile(
          key: Key(key),
          leading: Icon(icon),
          title: Text(label),
          onTap: onTap,
        );

    return Drawer(
      child: Column(
        children: [
          _MenuHeader(onTap: () => open(const ProfileScreen())),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                item('menuInsights', Icons.insights_outlined, 'Insights', () {
                  Navigator.of(context).pop();
                  openTabRequest.value = tabInsights;
                }),
                item('menuSafety', Icons.health_and_safety_outlined,
                    'Safety check', () => open(SafetyScreen(api: api))),
                item('menuStock', Icons.inventory_2_outlined, 'Medicine stock',
                    () => open(StockScreen(api: api))),
                item('menuReports', Icons.picture_as_pdf_outlined,
                    'Reports & tools', () => open(ReportsScreen(api: api))),
                const Divider(indent: 16, endIndent: 16),
                item('menuSettings', Icons.settings_outlined, 'Settings',
                    () => open(const SettingsScreen())),
                item('menuHelp', Icons.help_outline, 'Help and AI',
                    () => open(const HelpScreen())),
              ],
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('menuCall112'),
                style: AppTheme.emergencyButton,
                onPressed: () => confirmAndDialEmergency(context),
                icon: const Icon(Icons.local_phone),
                label: const Text('Call $emergencyNumber'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Navy top of the menu with the user's name; opens the profile.
class _MenuHeader extends StatelessWidget {
  const _MenuHeader({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Material(
      color: AppTheme.navy,
      child: InkWell(
        key: const Key('menuProfile'),
        onTap: onTap,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            child: ListenableBuilder(
              listenable: appProfile,
              builder: (context, _) {
                final name = appProfile.name;
                return Row(
                  children: [
                    CircleAvatar(
                      radius: 25,
                      backgroundColor: AppTheme.coral,
                      foregroundColor: AppTheme.onCoral,
                      child: name.isEmpty
                          ? const Icon(Icons.person_outline)
                          : Text(
                              name.characters.first.toUpperCase(),
                              style: text.titleLarge
                                  ?.copyWith(color: AppTheme.onCoral),
                            ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name.isEmpty ? 'Your profile' : name,
                            style:
                                text.titleLarge?.copyWith(color: Colors.white),
                          ),
                          Text(
                            'Allergies, conditions, contact',
                            style: text.bodySmall
                                ?.copyWith(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
