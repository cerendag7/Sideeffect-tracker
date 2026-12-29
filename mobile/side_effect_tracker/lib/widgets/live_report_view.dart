import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/data/diary_storage.dart';
import 'package:side_effect_tracker/data/medicine_storage.dart';
import 'package:side_effect_tracker/logic/alert_reason.dart';
import 'package:side_effect_tracker/logic/app_events.dart';
import 'package:side_effect_tracker/logic/alert_rules.dart';
import 'package:side_effect_tracker/logic/medicine_store.dart';
import 'package:side_effect_tracker/logic/note_checker.dart';
import 'package:side_effect_tracker/logic/red_flag_matcher.dart';
import 'package:side_effect_tracker/logic/report_summary.dart';
import 'package:side_effect_tracker/logic/risk_level.dart';
import 'package:side_effect_tracker/logic/week_stats.dart';
import 'package:side_effect_tracker/models/api_models.dart';
import 'package:side_effect_tracker/models/diary_entry.dart';
import 'package:side_effect_tracker/screens/help_screen.dart';
import 'package:side_effect_tracker/theme/app_theme.dart';
import 'package:side_effect_tracker/utils/date_format.dart';
import 'package:side_effect_tracker/widgets/ai_consent.dart';
import 'package:side_effect_tracker/widgets/alert_card.dart';
import 'package:side_effect_tracker/widgets/emergency_button.dart';
import 'package:side_effect_tracker/widgets/forgotten_medicine_view.dart';
import 'package:side_effect_tracker/widgets/frequency_badge.dart';
import 'package:side_effect_tracker/widgets/highlighted_note.dart';
import 'package:side_effect_tracker/widgets/possible_causes_view.dart';
import 'package:side_effect_tracker/widgets/risk_indicator.dart';
import 'package:side_effect_tracker/widgets/page_header.dart';
import 'package:side_effect_tracker/widgets/serious_tag.dart';
import 'package:side_effect_tracker/widgets/tell_contact_button.dart';
import 'package:side_effect_tracker/widgets/why_this_alert.dart';

/// The real report: saved medicines + the latest diary note go to the backend (POST /report),
/// then the symptoms and alerts are shown.
class LiveReportView extends StatefulWidget {
  const LiveReportView({super.key, required this.api});

  final ApiClient api;

  @override
  State<LiveReportView> createState() => _LiveReportViewState();
}

class _LiveReportViewState extends State<LiveReportView> {
  final MedicineStorage _medicineStorage = MedicineStorage();
  final DiaryStorage _diaryStorage = DiaryStorage();
  late final NoteChecker _checker = NoteChecker(widget.api);

  bool _loading = false;
  String? _error;
  ReportResponse? _report;
  DiaryEntry? _entry;
  List<String> _medicines = const [];
  // The app's own emergency check (a safety net that does not need the backend).
  List<RedFlagHit> _localFlags = const [];

  @override
  void initState() {
    super.initState();
    noteSavedSignal.addListener(_onNoteSaved);
  }

  @override
  void dispose() {
    noteSavedSignal.removeListener(_onNoteSaved);
    super.dispose();
  }

  /// A diary note was just saved (and automatic check is on): check it.
  void _onNoteSaved() {
    if (!mounted || _loading) return;
    _check();
  }

  Future<void> _check() async {
    setState(() {
      _loading = true;
      _error = null;
      _report = null;
      _localFlags = const [];
    });

    // Read from the device each time: medicines or notes may have changed meanwhile.
    final medicines = await _medicineStorage.loadAll(); // with type and dates
    final entries = await _diaryStorage.loadEntries();
    if (!mounted) return;

    if (medicines.isEmpty) {
      setState(() {
        _loading = false;
        _error = 'Add at least one medicine first (Medicines tab).';
      });
      return;
    }
    if (entries.isEmpty) {
      setState(() {
        _loading = false;
        _error = 'Write a diary note first (Diary tab).';
      });
      return;
    }

    final entry = entries.first; // loadEntries puts the newest note first.
    // The emergency check needs no internet; its alert shows even if the backend fails.
    final localFlags = findRedFlags(entry.text);
    setState(() => _localFlags = localFlags);
    try {
      final report = await _checker.check(entry, medicines);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _report = report;
        _entry = entry;
        _medicines = [for (final m in medicines) m.name];
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    }
  }

  /// "Add to my list" for a medicine written in the note but missing from the list.
  Future<void> _addMentioned(String name) async {
    final store = MedicineStore();
    for (final m in await _medicineStorage.loadMedicines()) {
      store.add(m);
    }
    final added = store.add(name) == AddMedicineResult.added;
    if (added) await _medicineStorage.saveMedicines(store.medicines);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(added
          ? '$name was added to your medicines. Check again to include it.'
          : '$name is already in your list.'),
    ));
  }

  /// Emergency words the app found that the backend did not report.
  List<RedFlagHit> get _missedFlags {
    final report = _report;
    final entry = _entry;
    if (report == null || entry == null) return _localFlags;
    final names = missedRedFlags(entry.text, report);
    return [
      for (final hit in _localFlags)
        if (names.contains(hit.flag)) hit,
    ];
  }

  /// null: nothing was checked yet.
  RiskLevel? get _risk {
    final report = _report;
    if (report == null) return _localFlags.isEmpty ? null : RiskLevel.high;
    return overallRisk([
      if (_missedFlags.isNotEmpty) AlertLevel.urgent,
      for (final r in report.results) alertForResult(r).level,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final entry = _entry;
    final risk = _risk;
    final urgent = risk == RiskLevel.high;
    final missed = _missedFlags;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PageHeader(
          urgent: urgent,
          actions: const [HelpButton()],
          title: risk == null
              ? 'My report'
              : risk == RiskLevel.none
                  ? 'No alerts'
                  : '${risk.label} risk',
          subtitle: risk == null
              ? 'Compares your latest note with your medicines.'
              : riskMessage(risk),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // In an emergency the help buttons come before everything else.
              if (urgent) ...[
                const CallEmergencyButton(),
                const SizedBox(height: 8),
                TellContactButton(
                  symptoms: {
                    for (final flag in missed) flag.flag,
                    if (report != null)
                      for (final r in report.results)
                        if (alertForResult(r).level == AlertLevel.urgent)
                          r.symptom,
                  }.toList(),
                ),
                const SizedBox(height: 8),
              ],
              FilledButton(
                key: const Key('checkNoteButton'),
                // Coral only if it is the main thing to do.
                style: urgent ? null : AppTheme.mainButton,
                onPressed: _loading ? null : _check,
                child: const Text('Check my latest note'),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AiConsentCard(),
              if (_loading) ...[
                const LinearProgressIndicator(),
                const SizedBox(height: 4),
                const Text('Checking... this can take a few seconds.'),
              ],
              if (_error != null)
                Card(
                  color: Theme.of(context).colorScheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(_error!),
                  ),
                ),
              if (report == null && _localFlags.isNotEmpty)
                _LocalRedFlags(hits: _localFlags),
              if (report != null && entry != null)
                _ReportResult(
                  report: report,
                  entry: entry,
                  localFlags: _localFlags,
                  missedFlags: missed,
                  api: widget.api,
                  medicines: _medicines,
                  onAddMedicine: _addMentioned,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Shows the backend answer: note details, symptoms and matching medicines.
class _ReportResult extends StatelessWidget {
  const _ReportResult({
    required this.report,
    required this.entry,
    required this.localFlags,
    required this.api,
    required this.medicines,
    required this.onAddMedicine,
    required this.missedFlags,
  });

  final ReportResponse report;
  final DiaryEntry entry;
  final List<RedFlagHit> localFlags;
  final ApiClient api;
  final List<String> medicines;
  final ValueChanged<String> onAddMedicine;

  /// Emergencies the backend did not report (do not repeat the others).
  final List<RedFlagHit> missedFlags;

  /// Urgent alerts first; alerts of the same level keep the order of the backend.
  List<SymptomResult> _mostSeriousFirst(List<SymptomResult> results) => [
        for (final level in [
          AlertLevel.urgent,
          AlertLevel.warning,
          AlertLevel.info,
        ])
          ...results.where((r) => alertForResult(r).level == level),
      ];

  /// If the backend sent no words, use the emergency words the app found itself.
  List<String> _wordsFor(String symptom) {
    final words = report.note.evidence[symptom] ?? const <String>[];
    if (words.isNotEmpty) return words;
    return [
      for (final hit in localFlags)
        if (isSameRedFlag(hit.flag, symptom)) hit.found,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final note = report.note;
    final usedGemini = note.method == 'gemini';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (report.unknownMedicines.isNotEmpty)
          const Text('Not all of your medicines could be checked.'),
        Text(
          'The risk level is the most serious alert below. It is not a diagnosis.',
          style: textTheme.bodySmall,
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Note from ${formatDateTime(entry.createdAt)}',
                  style: textTheme.labelLarge,
                ),
                const SizedBox(height: 4),
                HighlightedNote(
                  text: entry.text,
                  words: [
                    ...note.evidence.values.expand((words) => words),
                    for (final hit in missedFlags) hit.found,
                  ],
                ),
                if (note.time.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Time in your note: ${note.time.map(_timeText).join(' · ')}',
                    key: const Key('noteTime'),
                    style: textTheme.bodyMedium,
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  usedGemini
                      ? 'Symptoms found with Gemini.'
                      : 'Symptoms found with simple keyword matching.',
                  style: textTheme.bodySmall,
                ),
                if (note.warning != null)
                  Text(note.warning!, style: textTheme.bodySmall),
              ],
            ),
          ),
        ),
        if (report.unknownMedicines.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Not found in the drug database: '
              '${report.unknownMedicines.join(', ')}',
            ),
          ),
        for (final medicine in note.mentionedMedicines)
          _MentionedMedicineCard(medicine: medicine, onAdd: onAddMedicine),
        const SizedBox(height: 12),
        if (missedFlags.isNotEmpty) _LocalRedFlags(hits: missedFlags),
        if (report.results.isEmpty && missedFlags.isEmpty)
          const Text('No known symptom was found in this note.')
        else
          for (final result in _mostSeriousFirst(report.results)) _SymptomCard(
              result: result,
              words: _wordsFor(result.symptom),
            ),
        if (note.symptoms.isNotEmpty)
          PossibleCausesView(
            key: ValueKey(Object.hash(entry.createdAt, report)),
            api: api,
            entry: entry,
            symptoms: [for (final r in report.results) r.symptom],
            medicines: medicines,
          ),
        if (report.results.isNotEmpty)
          ForgottenMedicineView(
            api: api,
            symptoms: [for (final r in report.results) r.symptom],
            medicines: medicines,
            mentioned: [for (final m in note.mentionedMedicines) m.query],
            onAdd: onAddMedicine,
          ),
        if (note.unmatched.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Not checked (not in our side-effect list): '
              '${note.unmatched.join(', ')}',
              style: textTheme.bodySmall,
            ),
          ),
        const SizedBox(height: 8),
        Text(
          'Educational prototype, not medical advice.',
          style: textTheme.bodySmall,
        ),
      ],
    );
  }
}

/// "since Monday (21 December)"
String _timeText(TimePhrase phrase) {
  final date = phrase.date;
  if (date == null || phrase.kind == 'after_dose') return phrase.text;
  return '${phrase.text} (${shortDate(date)})';
}

/// A medicine written in the note that is not in the list, with a button to add it.
class _MentionedMedicineCard extends StatelessWidget {
  const _MentionedMedicineCard({required this.medicine, required this.onAdd});

  final MentionedMedicine medicine;
  final ValueChanged<String> onAdd;

  @override
  Widget build(BuildContext context) {
    final drugs = medicine.drugs.join(', ');
    final same = drugs.toLowerCase() == medicine.query.toLowerCase();
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'You wrote about ${medicine.query}${same ? '' : ' ($drugs)'}, '
              'which is not in your medicine list.',
            ),
            if (medicine.lists.isNotEmpty)
              Text('Its label lists ${medicine.lists.join(', ')}.'),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: Key('addMentioned_${medicine.query}'),
                onPressed: () => onAdd(medicine.query),
                icon: const Icon(Icons.add),
                label: const Text('Add to my list'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One symptom: its alert card and the medicines that list it, with frequency.
class _SymptomCard extends StatelessWidget {
  const _SymptomCard({required this.result, required this.words});

  final SymptomResult result;

  /// The words that show this symptom (as typed in the note).
  final List<String> words;

  @override
  Widget build(BuildContext context) {
    final alert = alertForResult(result);
    // The info card already says "not listed"; only the urgent card needs the extra line,
    // because the urgent message does not say that the symptom is not listed.
    final showNotListedNote =
        !result.isKnownSideEffect && alert.level == AlertLevel.urgent;

    return _SymptomFrame(
      title: result.symptom,
      serious: alert.level == AlertLevel.urgent,
      children: [
        AlertCard(
          alert: alert,
          subtitle: showNotListedNote
              ? 'Not a listed side effect of your medicines.'
              : null,
        ),
        for (final match in result.linkedMatches)
          ListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            title: Text(match.drug),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Careful wording: the label lists it, that does not prove the cause.
                Text('${result.symptom} may be caused by ${match.drug}.'),
                Text(_details(match)),
              ],
            ),
            trailing: FrequencyBadge(frequency: match.frequency),
          ),
        // On the label, but not taken when the symptom began: shown, not linked.
        for (final match in result.unlinkedMatches)
          ListTile(
            dense: true,
            leading: const Icon(Icons.link_off),
            title: Text('${match.drug}: not linked'),
            subtitle: Text(match.timing?.message ??
                'You were not taking it when this began.'),
          ),
        WhyThisAlert(words: words, reason: alertReason(result)),
      ],
    );
  }

  String _details(DrugMatch match) {
    final parts = <String>[];
    if (match.frequencyText != null) parts.add('Label: ${match.frequencyText}');
    if (match.fdaReports != null) parts.add('FDA reports: ${match.fdaReports}');
    if (match.boxedWarning) parts.add('Boxed warning');
    return parts.isEmpty ? 'No frequency on the label' : parts.join(' • ');
  }
}

/// Red alert cards for emergency words found in the note (the app's own check).
class _LocalRedFlags extends StatelessWidget {
  const _LocalRedFlags({required this.hits});

  final List<RedFlagHit> hits;

  @override
  Widget build(BuildContext context) {
    // One card per emergency: "my face and lips are swollen" must not give two cards.
    final wordsOf = <String, List<String>>{};
    for (final hit in hits) {
      wordsOf.putIfAbsent(hit.flag, () => []).add(hit.found);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final MapEntry(key: flag, value: words) in wordsOf.entries)
          _SymptomFrame(
            title: flag,
            serious: true,
            children: [
              AlertCard(
                alert: alertFor(symptom: flag),
                subtitle:
                    "Found by the app's own emergency check in your note.",
              ),
              WhyThisAlert(words: words, reason: redFlagReason(flag)),
            ],
          ),
      ],
    );
  }
}

/// One card per symptom: name, "SERIOUS" tag, and everything about it inside.
class _SymptomFrame extends StatelessWidget {
  const _SymptomFrame({
    required this.title,
    required this.serious,
    required this.children,
  });

  final String title;
  final bool serious;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(title,
                      style: Theme.of(context).textTheme.titleLarge),
                ),
                if (serious) ...[
                  const SizedBox(width: 8),
                  const SeriousTag(),
                ],
              ],
            ),
            const SizedBox(height: 4),
            ...children,
          ],
        ),
      ),
    );
  }
}
