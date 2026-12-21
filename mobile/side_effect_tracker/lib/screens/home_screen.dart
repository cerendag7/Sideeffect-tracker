import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/data/check_history_storage.dart';
import 'package:side_effect_tracker/data/diary_storage.dart';
import 'package:side_effect_tracker/data/medicine_storage.dart';
import 'package:side_effect_tracker/logic/app_events.dart';
import 'package:side_effect_tracker/logic/user_profile.dart';
import 'package:side_effect_tracker/models/check_record.dart';
import 'package:side_effect_tracker/screens/help_screen.dart';
import 'package:side_effect_tracker/screens/reports_screen.dart';
import 'package:side_effect_tracker/screens/safety_screen.dart';
import 'package:side_effect_tracker/screens/settings_screen.dart';
import 'package:side_effect_tracker/utils/risk_style.dart';
import 'package:side_effect_tracker/widgets/emergency_button.dart';
import 'package:side_effect_tracker/widgets/empty_state.dart';
import 'package:side_effect_tracker/widgets/mood_picker.dart';
import 'package:side_effect_tracker/widgets/water_tracker.dart';

/// Home: greeting, mood of the day, water tracker, a short summary and quick buttons.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.refresh,
    this.now = DateTime.now,
    this.api,
  });

  /// Needed for the Safety check button; without it the button is hidden.
  final ApiClient? api;

  /// Fires each time the Home tab is opened: notes or results may have changed.
  final Listenable refresh;

  /// Lets tests use a fixed time.
  final ValueGetter<DateTime> now;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _medicineCount = 0;
  int _notesToday = 0;
  CheckRecord? _lastCheck;

  @override
  void initState() {
    super.initState();
    widget.refresh.addListener(_load);
    noteSavedSignal.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.refresh.removeListener(_load);
    noteSavedSignal.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final medicines = await MedicineStorage().loadMedicines();
    final entries = await DiaryStorage().loadEntries();
    final records = await CheckHistoryStorage().load();
    if (!mounted) return;

    final today = widget.now();
    CheckRecord? last;
    for (final record in records) {
      if (last == null || record.noteCreatedAt.isAfter(last.noteCreatedAt)) {
        last = record;
      }
    }
    setState(() {
      _medicineCount = medicines.length;
      _notesToday = entries
          .where((e) =>
              e.createdAt.year == today.year &&
              e.createdAt.month == today.month &&
              e.createdAt.day == today.day)
          .length;
      _lastCheck = last;
    });
  }

  String _greeting() {
    final hour = widget.now().hour;
    final part = hour < 12
        ? 'Good morning'
        : hour < 18
            ? 'Good afternoon'
            : 'Good evening';
    final name = appProfile.name;
    return name.isEmpty ? part : '$part, $name';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final last = _lastCheck;

    return Scaffold(
      appBar: AppBar(
        title: const Text('SideTrace'),
        actions: const [EmergencyButton(), SettingsButton(), HelpButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListenableBuilder(
            listenable: appProfile,
            builder: (context, _) =>
                Text(_greeting(), style: textTheme.headlineSmall),
          ),
          const SizedBox(height: 16),
          _HomeCard(
            title: 'How do you feel today?',
            child: const MoodPicker(),
          ),
          _HomeCard(
            title: 'Water',
            order: 1,
            child: const WaterTracker(),
          ),
          _HomeCard(
            title: 'Today',
            order: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Medicines in your list: $_medicineCount'),
                const SizedBox(height: 4),
                Text('Diary notes today: $_notesToday'),
                const SizedBox(height: 8),
                if (last == null)
                  const Text('No note has been checked yet.')
                else
                  Row(
                    children: [
                      Icon(riskIcon(last.risk),
                          color: riskColor(last.risk, colors)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('Last check: ${last.risk.label} risk'),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                key: const Key('homeWriteNote'),
                onPressed: () => openTabRequest.value = tabDiary,
                icon: const Icon(Icons.edit_note),
                label: const Text('Write a diary note'),
              ),
              OutlinedButton.icon(
                key: const Key('homeOpenReport'),
                onPressed: () => openTabRequest.value = tabReport,
                icon: const Icon(Icons.assignment_outlined),
                label: const Text('Open my report'),
              ),
              if (widget.api != null)
                OutlinedButton.icon(
                  key: const Key('homeOpenReports'),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => ReportsScreen(api: widget.api!),
                    ),
                  ),
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('Reports & tools'),
                ),
              if (widget.api != null)
                OutlinedButton.icon(
                  key: const Key('homeOpenSafety'),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => SafetyScreen(api: widget.api!),
                    ),
                  ),
                  icon: const Icon(Icons.health_and_safety_outlined),
                  label: const Text('Safety check'),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Educational prototype, not medical advice. In an emergency call 112.',
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _HomeCard extends StatelessWidget {
  const _HomeCard({required this.title, required this.child, this.order = 0});

  final String title;
  final Widget child;

  /// 0, 1, 2...: the cards appear one after the other.
  final int order;

  @override
  Widget build(BuildContext context) {
    return FadeSlideIn(
      delay: Duration(milliseconds: 120 * order),
      child: _card(context),
    );
  }

  Widget _card(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}
