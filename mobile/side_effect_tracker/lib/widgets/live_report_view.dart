import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/data/diary_storage.dart';
import 'package:side_effect_tracker/data/medicine_storage.dart';
import 'package:side_effect_tracker/logic/alert_rules.dart';
import 'package:side_effect_tracker/logic/report_summary.dart';
import 'package:side_effect_tracker/models/api_models.dart';
import 'package:side_effect_tracker/models/diary_entry.dart';
import 'package:side_effect_tracker/utils/date_format.dart';
import 'package:side_effect_tracker/widgets/alert_card.dart';
import 'package:side_effect_tracker/widgets/frequency_badge.dart';

/// Gerçek rapor: kayıtlı ilaçlar + günlüğün son notu backend'e (POST /report) gider,
/// gelen belirtiler ve uyarılar gösterilir.
class LiveReportView extends StatefulWidget {
  const LiveReportView({super.key, required this.api});

  final ApiClient api;

  @override
  State<LiveReportView> createState() => _LiveReportViewState();
}

class _LiveReportViewState extends State<LiveReportView> {
  final MedicineStorage _medicineStorage = MedicineStorage();
  final DiaryStorage _diaryStorage = DiaryStorage();

  bool _loading = false;
  String? _error;
  ReportResponse? _report;
  DiaryEntry? _entry;
  // Uygulamanın kendi acil belirti taraması (backend'den bağımsız güvenlik ağı).
  List<String> _localFlags = const [];

  Future<void> _check() async {
    setState(() {
      _loading = true;
      _error = null;
      _report = null;
      _localFlags = const [];
    });

    // Her basışta cihazdan taze oku: sekme açık kalırken ilaç/not değişmiş olabilir.
    final medicines = await _medicineStorage.loadMedicines();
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

    final entry = entries.first; // loadEntries en yeni notu başa koyar.
    // Acil belirti taraması internet gerektirmez; backend hata verse bile uyarı görünür.
    final localFlags = redFlagsInNote(entry.text);
    setState(() => _localFlags = localFlags);
    try {
      final report = await widget.api.report(
        medicines: medicines,
        note: entry.text,
      );
      if (!mounted) return;
      setState(() {
        _loading = false;
        _report = report;
        _entry = entry;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final report = _report;
    final entry = _entry;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Checks your latest diary note against your medicines, '
          'using the backend.',
          style: textTheme.bodyMedium,
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          key: const Key('checkNoteButton'),
          onPressed: _loading ? null : _check,
          icon: const Icon(Icons.fact_check_outlined),
          label: const Text('Check my latest note'),
        ),
        if (_loading) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(),
          const SizedBox(height: 4),
          const Text('Checking... this can take a few seconds.'),
        ],
        if (_error != null) ...[
          const SizedBox(height: 12),
          Card(
            color: Theme.of(context).colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(_error!),
            ),
          ),
        ],
        if (report == null && _localFlags.isNotEmpty) ...[
          const SizedBox(height: 16),
          _LocalRedFlags(flags: _localFlags),
        ],
        if (report != null && entry != null) ...[
          const SizedBox(height: 16),
          _ReportResult(report: report, entry: entry, localFlags: _localFlags),
        ],
      ],
    );
  }
}

/// Backend cevabını ekranda gösterir: not bilgisi, belirtiler ve eşleşen ilaçlar.
class _ReportResult extends StatelessWidget {
  const _ReportResult({
    required this.report,
    required this.entry,
    required this.localFlags,
  });

  final ReportResponse report;
  final DiaryEntry entry;
  final List<String> localFlags;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final note = report.note;
    final usedGemini = note.method == 'gemini';
    // Backend'in zaten gösterdiği acil durumları tekrar göstermeyiz.
    final missedFlags = [
      for (final flag in localFlags)
        if (!report.results.any((r) => isSameRedFlag(flag, r.symptom))) flag,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Note from ${formatDateTime(entry.createdAt)}',
                  style: textTheme.labelLarge,
                ),
                const SizedBox(height: 4),
                Text(entry.text),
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
        const SizedBox(height: 12),
        if (missedFlags.isNotEmpty) _LocalRedFlags(flags: missedFlags),
        if (report.results.isEmpty && missedFlags.isEmpty)
          const Text('No known symptom was found in this note.')
        else
          for (final result in report.results) _SymptomCard(result: result),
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

/// Tek belirti: uyarı kartı + hangi ilaçta, hangi sıklıkta görüldüğü.
class _SymptomCard extends StatelessWidget {
  const _SymptomCard({required this.result});

  final SymptomResult result;

  @override
  Widget build(BuildContext context) {
    final alert = alertForResult(result);
    // Bilgi kartı zaten "listede yok" der; ek satır sadece acil kartta gerekir,
    // çünkü acil mesaj bu belirtinin ilaçta listelenmediğini söylemez.
    final showNotListedNote =
        !result.isKnownSideEffect && alert.level == AlertLevel.urgent;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            result.symptom,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        AlertCard(
          alert: alert,
          subtitle: showNotListedNote
              ? 'Not a listed side effect of your medicines.'
              : null,
        ),
        for (final match in result.matches)
          ListTile(
            dense: true,
            title: Text(match.drug),
            subtitle: Text(_details(match)),
            trailing: FrequencyBadge(frequency: match.frequency),
          ),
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

/// Notta acil belirti ifadesi bulunduğunda kırmızı uyarı kartları (uygulamanın kendi kontrolü).
class _LocalRedFlags extends StatelessWidget {
  const _LocalRedFlags({required this.flags});

  final List<String> flags;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final flag in flags) ...[
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(flag, style: Theme.of(context).textTheme.titleMedium),
          ),
          AlertCard(
            alert: alertFor(symptom: flag),
            subtitle: "Found by the app's own emergency check in your note.",
          ),
        ],
      ],
    );
  }
}
