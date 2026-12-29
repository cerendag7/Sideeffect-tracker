import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/data/sample_report_data.dart';
import 'package:side_effect_tracker/logic/alert_rules.dart';
import 'package:side_effect_tracker/models/side_effect.dart';
import 'package:side_effect_tracker/widgets/alert_card.dart';
import 'package:side_effect_tracker/widgets/frequency_badge.dart';
import 'package:side_effect_tracker/widgets/live_report_view.dart';
import 'package:side_effect_tracker/widgets/page_header.dart';

/// Two views of the report: Live = real report from the backend, Sample = example data.
enum _ReportMode { live, sample }

/// Side-effect report: the real report (backend) and a demo with sample data (red flags).
/// The alert rules table is below both views.
class SideEffectReportScreen extends StatefulWidget {
  const SideEffectReportScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<SideEffectReportScreen> createState() => _SideEffectReportScreenState();
}

class _SideEffectReportScreenState extends State<SideEffectReportScreen> {
  /// Chosen red-flag scenario; null = "None".
  RedFlagScenario? _selectedScenario;
  _ReportMode _mode = _ReportMode.live;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scenario = _selectedScenario;

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.only(bottom: 20),
        children: [
          if (_mode == _ReportMode.live)
            LiveReportView(api: widget.api)
          else
            PageHeader(
              title: 'Example report',
              subtitle: 'To try the app without a server.',
              child: OutlinedButton.icon(
                key: const Key('showLiveButton'),
                onPressed: () => setState(() => _mode = _ReportMode.live),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Back to my report'),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_mode == _ReportMode.live)
                  TextButton(
                    key: const Key('showSampleButton'),
                    onPressed: () => setState(() => _mode = _ReportMode.sample),
                    child: const Text('See an example report'),
                  )
                else ...[
                  const _SampleDataBanner(),
                  const SizedBox(height: 16),

                  // 1) Red-flag scenarios
                  Text('Red-flag scenarios (demo)', style: textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('None'),
                        selected: scenario == null,
                        onSelected: (_) => setState(() => _selectedScenario = null),
                      ),
                      for (final s in sampleRedFlagScenarios)
                        ChoiceChip(
                          label: Text(s.symptom),
                          selected: scenario == s,
                          onSelected: (_) => setState(() => _selectedScenario = s),
                        ),
                    ],
                  ),
                  if (scenario != null) ...[
                    const SizedBox(height: 8),
                    AlertCard(
                      alert: alertFor(
                        symptom: scenario.symptom,
                        frequency: scenario.frequency,
                      ),
                      subtitle: 'Sample: reported while taking ${scenario.medicine}.',
                    ),
                  ],
                  const SizedBox(height: 24),

                  // 2) Sample side effects by medicine
                  Text('Side effects by medicine', style: textTheme.titleMedium),
                  const SizedBox(height: 8),
                  for (final item in sampleReport) _MedicineCard(item: item),
                ],
                const SizedBox(height: 8),

                // 3) Alert rules table
                const _AlertRulesSection(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Box that clearly says the report uses sample data.
class _SampleDataBanner extends StatelessWidget {
  const _SampleDataBanner();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      color: colors.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(Icons.science_outlined, color: colors.onSecondaryContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Sample data: this report uses example side effects, '
                'not real backend data.',
                style: TextStyle(color: colors.onSecondaryContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lists the sample side effects of a medicine with a frequency badge and a short alert.
class _MedicineCard extends StatelessWidget {
  const _MedicineCard({required this.item});

  final MedicineSideEffects item;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                item.medicine,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final effect in item.sideEffects)
              ListTile(
                dense: true,
                title: Text(effect.name),
                subtitle: Text(
                  alertFor(symptom: effect.name, frequency: effect.frequency)
                      .title,
                ),
                trailing: FrequencyBadge(frequency: effect.frequency),
              ),
          ],
        ),
      ),
    );
  }
}

/// Alert rules table: frequency and when the alert is shown are separate columns.
class _AlertRulesSection extends StatelessWidget {
  const _AlertRulesSection();

  @override
  Widget build(BuildContext context) {
    final headerStyle = Theme.of(context)
        .textTheme
        .labelLarge
        ?.copyWith(fontWeight: FontWeight.bold);

    Widget cell(String text, {TextStyle? style}) => Padding(
          padding: const EdgeInsets.all(8),
          child: Text(text, style: style),
        );

    return Card(
      child: ExpansionTile(
        title: const Text('Alert rules'),
        childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        children: [
          Table(
            border: TableBorder.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
            columnWidths: const {
              0: FlexColumnWidth(3),
              1: FlexColumnWidth(2),
              2: FlexColumnWidth(3),
            },
            children: [
              TableRow(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                ),
                children: [
                  cell('Symptom type', style: headerStyle),
                  cell('Frequency', style: headerStyle),
                  cell('When the alert is shown', style: headerStyle),
                ],
              ),
              for (final rule in alertRulesTable)
                TableRow(
                  children: [
                    cell(rule.symptomType),
                    cell(rule.frequency),
                    cell(rule.whenShown),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}
