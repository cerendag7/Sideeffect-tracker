import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/data/medicine_storage.dart';
import 'package:side_effect_tracker/logic/user_profile.dart';
import 'package:side_effect_tracker/models/api_models.dart';
import 'package:side_effect_tracker/models/safety_models.dart';
import 'package:side_effect_tracker/widgets/emergency_button.dart';

/// Safety check: do my medicines clash with each other, with my allergies or my conditions?
/// The medicines come from the Medicines tab; allergies and conditions from the Profile.
/// The answer comes from the backend (POST /safety, drug labels from openFDA).
class SafetyScreen extends StatefulWidget {
  const SafetyScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<SafetyScreen> createState() => _SafetyScreenState();
}

class _SafetyScreenState extends State<SafetyScreen> {
  List<String> _medicines = const [];
  bool _loaded = false;
  bool _loading = false;
  String? _error;
  SafetyReport? _report;

  @override
  void initState() {
    super.initState();
    _loadMedicines();
  }

  Future<void> _loadMedicines() async {
    final medicines = await MedicineStorage().loadMedicines();
    if (!mounted) return;
    setState(() {
      _medicines = medicines;
      _loaded = true;
    });
  }

  Future<void> _run() async {
    setState(() {
      _loading = true;
      _error = null;
      _report = null;
    });
    try {
      final report = await widget.api.safety(
        medicines: _medicines,
        allergies: appProfile.allergyList,
        conditions: appProfile.conditionList,
        pregnant: appProfile.pregnant,
        breastfeeding: appProfile.breastfeeding,
      );
      if (!mounted) return;
      setState(() {
        _loading = false;
        _report = report;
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
    final allergies = appProfile.allergyList;
    final conditions = appProfile.conditionList;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Safety check'),
        actions: const [EmergencyButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Looks for warnings between your medicines, and between your '
            'medicines and your allergies or health conditions.',
          ),
          const SizedBox(height: 12),
          _InputSummary(
            title: 'Medicines',
            values: _medicines,
            empty: _loaded ? 'None yet: add them in the Medicines tab.' : '...',
          ),
          _InputSummary(
            title: 'Allergies',
            values: allergies,
            empty: 'None saved (Settings > Profile).',
          ),
          _InputSummary(
            title: 'Health conditions',
            values: conditions,
            empty: 'None saved (Settings > Profile).',
          ),
          _InputSummary(
            title: 'Pregnancy',
            values: [
              if (appProfile.pregnant) 'pregnant',
              if (appProfile.breastfeeding) 'breastfeeding',
            ],
            empty: 'Not set (Settings > Profile).',
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const Key('runSafetyButton'),
            onPressed: (_loading || _medicines.isEmpty) ? null : _run,
            icon: const Icon(Icons.health_and_safety_outlined),
            label: const Text('Run safety check'),
          ),
          if (_loading) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
            const SizedBox(height: 4),
            const Text('Reading drug labels... this can take a few seconds.'),
          ],
          if (_error != null)
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              margin: const EdgeInsets.only(top: 12),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(_error!),
              ),
            ),
          if (report != null) ..._resultWidgets(context, report),
          const SizedBox(height: 16),
          Text(
            'Educational prototype, not medical advice. Ask your doctor or '
            'pharmacist before you change anything.',
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  List<Widget> _resultWidgets(BuildContext context, SafetyReport report) {
    final textTheme = Theme.of(context).textTheme;
    return [
      const SizedBox(height: 16),
      if (report.isEmpty)
        const _InfoCard(
          icon: Icons.info_outline,
          text: 'No warning was found on the drug labels. This does NOT prove '
              'that your medicines are safe together: a label may simply not '
              'mention a problem.',
        ),
      if (report.interactions.isNotEmpty)
        _Section(title: 'Interactions', children: [
          for (final item in report.interactions)
            _AlertTile(
              icon: Icons.compare_arrows,
              title: item.drugs.join(' + '),
              severity: item.severity,
              evidence: item.evidence,
            ),
        ]),
      if (report.doubles.isNotEmpty)
        _Section(title: 'Same medicine twice', children: [
          for (final item in report.doubles)
            _AlertTile(
              icon: Icons.content_copy,
              title: item.drugs.join(' + '),
              severity: 'warning',
              note: item.type == 'same_ingredient'
                  ? 'Same active ingredient (${item.name}). '
                      'You may be taking a double dose.'
                  : 'Same group: ${item.name}. Taking two of them together '
                      'can add up their side effects.',
            ),
        ]),
      if (report.allergyAlerts.isNotEmpty)
        _Section(title: 'Allergies', children: [
          for (final item in report.allergyAlerts)
            _AlertTile(
              icon: Icons.warning_amber_outlined,
              title: '${item.drug} (your allergy: ${item.allergy})',
              severity: 'contraindicated',
              note: item.message,
            ),
        ]),
      if (report.conditionAlerts.isNotEmpty)
        _Section(title: 'Health conditions', children: [
          for (final item in report.conditionAlerts)
            _AlertTile(
              icon: Icons.monitor_heart_outlined,
              title: '${item.drug} and ${item.condition}',
              severity: item.severity,
              evidence: item.evidence,
            ),
        ]),
      if (report.pregnancyAlerts.isNotEmpty)
        _Section(title: 'Pregnancy and breastfeeding', children: [
          for (final item in report.pregnancyAlerts)
            _AlertTile(
              icon: Icons.pregnant_woman,
              title: '${item.drug}: '
                  '${item.status == 'breastfeeding' ? 'breastfeeding' : 'pregnancy'}',
              severity: item.severity,
              note: item.message.isEmpty ? null : item.message,
              evidence: item.evidence,
            ),
        ]),
      if (report.unknownMedicines.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'Not recognised: ${report.unknownMedicines.join(', ')}',
            style: textTheme.bodyMedium,
          ),
        ),
      if (report.unrecognizedAllergies.isNotEmpty ||
          report.unrecognizedConditions.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'No rule for: ${[
              ...report.unrecognizedAllergies,
              ...report.unrecognizedConditions,
            ].join(', ')} (not checked).',
            style: textTheme.bodyMedium,
          ),
        ),
      if (report.disclaimer.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(report.disclaimer, style: textTheme.bodySmall),
        ),
    ];
  }
}

/// Plain-words name of a backend severity.
String severityLabel(String severity) {
  switch (severity) {
    case 'contraindicated':
      return 'Do not use together';
    case 'boxed_warning':
      return 'Serious warning';
    case 'interaction':
      return 'Interaction';
    case 'info':
      return 'Ask your doctor';
    default:
      return 'Warning';
  }
}

/// The two most serious severities are red; the others are orange.
bool isSevere(String severity) =>
    severity == 'contraindicated' || severity == 'boxed_warning';

class _InputSummary extends StatelessWidget {
  const _InputSummary({
    required this.title,
    required this.values,
    required this.empty,
  });

  final String title;
  final List<String> values;
  final String empty;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        '$title: ${values.isEmpty ? empty : values.join(', ')}',
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 4),
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        ...children,
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon),
            const SizedBox(width: 12),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
  }
}

/// One warning: title, severity chip and (if there is label text) a "Why?" part.
class _AlertTile extends StatelessWidget {
  const _AlertTile({
    required this.icon,
    required this.title,
    required this.severity,
    this.note,
    this.evidence = const [],
  });

  final IconData icon;
  final String title;
  final String severity;
  final String? note;
  final List<String> evidence;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final severe = isSevere(severity);
    final color = severe ? colors.error : colors.tertiary;
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: color),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(title,
                      style: Theme.of(context).textTheme.titleSmall),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              severityLabel(severity),
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
            if (note != null) ...[
              const SizedBox(height: 4),
              Text(note!),
            ],
            if (evidence.isNotEmpty)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Why? (from the drug label)'),
                children: [
                  for (final text in evidence.take(2))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(text,
                          style: Theme.of(context).textTheme.bodySmall),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
