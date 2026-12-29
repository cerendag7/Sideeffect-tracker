import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/data/check_history_storage.dart';
import 'package:side_effect_tracker/data/diary_storage.dart';
import 'package:side_effect_tracker/data/medicine_storage.dart';
import 'package:side_effect_tracker/logic/app_events.dart';
import 'package:side_effect_tracker/logic/user_profile.dart';
import 'package:side_effect_tracker/models/check_record.dart';
import 'package:side_effect_tracker/screens/safety_screen.dart';
import 'package:side_effect_tracker/screens/stock_screen.dart';
import 'package:side_effect_tracker/theme/app_theme.dart';
import 'package:side_effect_tracker/widgets/empty_state.dart';
import 'package:side_effect_tracker/widgets/illustrations.dart';
import 'package:side_effect_tracker/widgets/mood_picker.dart';
import 'package:side_effect_tracker/widgets/page_header.dart';
import 'package:side_effect_tracker/widgets/picture_tile.dart';

/// Home: greeting, one main card (mood + write a note) and four picture tiles.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.refresh,
    this.now = DateTime.now,
    this.api,
  });

  /// Needed for the Safety check tile; without it the tile is hidden.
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
    return part;
  }

  void _open(Widget screen) => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => screen),
      );

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final last = _lastCheck;
    final api = widget.api;

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.only(bottom: 20),
        children: [
          ListenableBuilder(
            listenable: appProfile,
            builder: (context, _) {
              final name = appProfile.name;
              return PageHeader(
                overline: name.isEmpty ? null : _greeting(),
                title: name.isEmpty ? _greeting() : name,
                subtitle: _notesToday == 0
                    ? 'You have not written a note today.'
                    : _notesToday == 1
                        ? 'You wrote 1 note today.'
                        : 'You wrote $_notesToday notes today.',
                child: const _TodayCard(),
              );
            },
          ),
          FadeSlideIn(
            child: TileRow(
              left: PictureTile(
                key: const Key('homeOpenReport'),
                picture: RiskGauge(level: last?.risk),
                title: last == null ? 'No result yet' : '${last.risk.label} risk',
                subtitle: 'My last result',
                onTap: () => openTabRequest.value = tabReport,
              ),
              right: PictureTile(
                key: const Key('homeOpenMedicines'),
                picture: const CapsuleArt(),
                title: _medicineCount == 1
                    ? '1 medicine'
                    : '$_medicineCount medicines',
                subtitle: 'In my list',
                onTap: () => openTabRequest.value = tabMedicines,
              ),
            ),
          ),
          FadeSlideIn(
            delay: const Duration(milliseconds: 100),
            child: TileRow(
              left: api == null
                  ? const SizedBox.shrink()
                  : PictureTile(
                      key: const Key('homeOpenSafety'),
                      picture: const ShieldArt(),
                      title: 'Safety check',
                      subtitle: 'Safe together?',
                      onTap: () => _open(SafetyScreen(api: api)),
                    ),
              right: api == null
                  ? const SizedBox.shrink()
                  : PictureTile(
                      key: const Key('homeOpenStock'),
                      picture: const StockArt(),
                      title: 'Medicine stock',
                      subtitle: 'Days left, refill',
                      onTap: () => _open(StockScreen(api: api)),
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
            child: Text(
              'Educational prototype, not medical advice. In an emergency call 112.',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

/// The card on the header: choose a mood, then write a note.
class _TodayCard extends StatelessWidget {
  const _TodayCard();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'How do you feel today?',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 14),
        const MoodPicker(),
        const SizedBox(height: 16),
        FilledButton(
          key: const Key('homeWriteNote'),
          style: AppTheme.mainButton,
          onPressed: () => openTabRequest.value = tabDiary,
          child: const Text('Write a diary note'),
        ),
      ],
    );
  }
}
