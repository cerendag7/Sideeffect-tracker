import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/ai_consent_storage.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/data/check_history_storage.dart';
import 'package:side_effect_tracker/data/diary_storage.dart';
import 'package:side_effect_tracker/data/medicine_storage.dart';
import 'package:side_effect_tracker/logic/alert_rules.dart';
import 'package:side_effect_tracker/logic/note_checker.dart';
import 'package:side_effect_tracker/logic/risk_level.dart';
import 'package:side_effect_tracker/logic/week_stats.dart';
import 'package:side_effect_tracker/models/api_models.dart';
import 'package:side_effect_tracker/models/check_record.dart';
import 'package:side_effect_tracker/models/diary_entry.dart';
import 'package:side_effect_tracker/models/medicine_photo.dart';
import 'package:side_effect_tracker/utils/date_format.dart';
import 'package:side_effect_tracker/utils/risk_style.dart';
import 'package:side_effect_tracker/widgets/ai_consent.dart';
import 'package:side_effect_tracker/widgets/page_header.dart';
import 'package:side_effect_tracker/widgets/week_charts.dart';

/// Weekly summary, charts and timeline. Data: checked notes.
class InsightsScreen extends StatefulWidget {
  const InsightsScreen({
    super.key,
    required this.api,
    required this.refresh,
    this.now = DateTime.now,
  });

  final ApiClient api;

  /// Fires each time the tab is opened: notes or results may have changed.
  final Listenable refresh;

  /// Lets tests use a fixed day.
  final ValueGetter<DateTime> now;

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  final DiaryStorage _diary = DiaryStorage();
  final CheckHistoryStorage _history = CheckHistoryStorage();
  final MedicineStorage _medicines = MedicineStorage();
  late final NoteChecker _checker = NoteChecker(widget.api);

  List<DiaryEntry> _entries = const [];
  List<CheckRecord> _records = const [];
  late DateTime _week = mondayOf(widget.now());
  WeekSummary? _aiSummary;

  /// Text of the running job ("Checking note 1 of 3..."); null = idle.
  String? _busy;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.refresh.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.refresh.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final entries = await _diary.loadEntries();
    final records =
        await _history.loadForNotes(entries.map((e) => e.createdAt));
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _records = records;
      _aiSummary = null; // The numbers may have changed; do not keep the old text.
    });
  }

  void _moveWeek(int weeks) {
    setState(() {
      _week = DateTime(_week.year, _week.month, _week.day + 7 * weeks);
      _aiSummary = null;
      _error = null;
    });
  }

  Future<void> _checkNotes(List<DiaryEntry> notes) async {
    setState(() {
      _busy = 'Checking...';
      _error = null;
    });
    final medicines = await _medicines.loadAll();
    String? error;
    if (medicines.isEmpty) {
      error = 'Add at least one medicine first (Medicines tab).';
    } else {
      try {
        // One after another, to go easy on the free Gemini and openFDA limits.
        for (final (i, note) in notes.indexed) {
          if (!mounted) return;
          setState(
              () => _busy = 'Checking note ${i + 1} of ${notes.length}...');
          await _checker.check(note, medicines);
        }
      } on ApiException catch (e) {
        error = e.message;
      }
    }
    if (!mounted) return;
    await _load();
    if (!mounted) return;
    setState(() {
      _busy = null;
      _error = error;
    });
  }

  Future<void> _writeWithAi(WeekStats week) async {
    var allowed = await AiConsentStorage().isAllowed();
    if (!allowed && mounted) allowed = await askAiConsent(context);
    if (!allowed || !mounted) return;
    setState(() {
      _busy = 'Writing the summary...';
      _error = null;
    });
    WeekSummary? summary;
    String? error;
    try {
      summary = await widget.api.weeklySummary(week, useAi: true);
      if (!summary.usedAi)
        error = 'AI is not available now. These are the counts.';
    } on ApiException catch (e) {
      error = e.message;
    }
    if (!mounted) return;
    setState(() {
      // If the user moved to another week meanwhile, the text does not belong to it.
      if (_week == week.start && (summary?.usedAi ?? false))
        _aiSummary = summary;
      _busy = null;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final week =
        WeekStats.of(start: _week, entries: _entries, records: _records);
    final isCurrentWeek = !_week.isBefore(mondayOf(widget.now()));
    final unchecked = week.unchecked;
    final ai = _aiSummary;

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.only(bottom: 20),
        children: [
          PageHeader(
            title: 'Your week',
            subtitle: 'What your notes say together.',
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Previous week',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: _busy != null ? null : () => _moveWeek(-1),
                ),
                Expanded(
                  child: Text(weekTitle(_week),
                      textAlign: TextAlign.center, style: textTheme.titleMedium),
                ),
                IconButton(
                  tooltip: 'Next week',
                  icon: const Icon(Icons.chevron_right),
                  onPressed:
                      _busy != null || isCurrentWeek ? null : () => _moveWeek(1),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_busy != null) ...[
                  const LinearProgressIndicator(),
                  const SizedBox(height: 4),
                  Text(_busy!),
                ],
                if (_error != null)
                  Card(
                    color: Theme.of(context).colorScheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(_error!),
                    ),
                  ),
                if (unchecked.isNotEmpty)
                  _InfoCard(
                    title: unchecked.length == 1
                        ? '1 note is not checked yet'
                        : '${unchecked.length} notes are not checked yet',
                    children: [
                      const Text('Only checked notes are counted below.'),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        key: const Key('checkWeekButton'),
                        onPressed:
                            _busy != null ? null : () => _checkNotes(unchecked),
                        child: const Text('Check them now'),
                      ),
                    ],
                  ),
                _InfoCard(title: 'Summary', children: [
                  Text(ai?.text ?? week.summary),
                  if (ai != null)
                    Text('Written by AI from your counts.',
                        style: textTheme.bodySmall),
                  if (ai == null && week.checkedNotes > 0)
                    TextButton.icon(
                      key: const Key('aiSummaryButton'),
                      onPressed: _busy != null ? null : () => _writeWithAi(week),
                      icon: const Icon(Icons.auto_awesome_outlined),
                      label: const Text('Write it with AI'),
                    ),
                ]),
                if (week.checkedNotes > 0)
                  _InfoCard(title: 'Different symptoms per day', children: [
                    SymptomsPerDayChart(days: week.days),
                  ]),
                if (week.symptomDays.isNotEmpty)
                  _InfoCard(title: 'Most frequent symptoms', children: [
                    TopSymptomsChart(symptomDays: week.symptomDays),
                  ]),
                if (week.timeline.isNotEmpty)
                  _InfoCard(title: 'Timeline', children: [
                    for (final item in week.timeline) _TimelineRow(item: item),
                  ]),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// One row of the timeline: risk icon on the left; date, note and symptoms on the right.
class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.item});

  final TimelineItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final record = item.record;
    final names = {for (final s in record?.symptoms ?? const []) s.name};
    // An emergency in an unchecked note must not stay hidden (needs no internet).
    final flags =
        record == null ? redFlagsInNote(item.entry.text) : const <String>[];
    final risk = flags.isNotEmpty ? RiskLevel.high : record?.risk;
    final String result;
    if (flags.isNotEmpty) {
      result = 'Not checked yet. Can be an emergency: ${flags.join(', ')}';
    } else if (record == null) {
      result = 'Not checked yet';
    } else if (names.isEmpty) {
      result = 'No symptoms found';
    } else {
      result = '${names.join(', ')} (${record.risk.label.toLowerCase()} risk)';
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            risk == null ? Icons.radio_button_unchecked : riskIcon(risk),
            color: risk == null
                ? theme.colorScheme.outline
                : riskColor(risk, theme.colorScheme),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(formatDateTime(item.entry.createdAt),
                    style: theme.textTheme.labelLarge),
                Text(item.entry.text),
                Text(result, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
