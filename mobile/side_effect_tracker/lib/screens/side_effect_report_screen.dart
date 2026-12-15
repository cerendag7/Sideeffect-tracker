import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/data/sample_report_data.dart';
import 'package:side_effect_tracker/logic/alert_rules.dart';
import 'package:side_effect_tracker/models/side_effect.dart';
import 'package:side_effect_tracker/widgets/alert_card.dart';
import 'package:side_effect_tracker/widgets/frequency_badge.dart';
import 'package:side_effect_tracker/widgets/live_report_view.dart';

/// Raporun iki görünümü: Live = backend'den gerçek rapor, Sample = elle yazılmış örnek veri.
enum _ReportMode { live, sample }

/// Yan etki raporu: gerçek rapor (backend) ve örnek veriyle demo (red-flag senaryoları).
/// Uyarı kuralları tablosu her iki görünümün altında.
class SideEffectReportScreen extends StatefulWidget {
  const SideEffectReportScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<SideEffectReportScreen> createState() => _SideEffectReportScreenState();
}

class _SideEffectReportScreenState extends State<SideEffectReportScreen> {
  /// Seçili red-flag senaryosu; null = "None".
  RedFlagScenario? _selectedScenario;
  _ReportMode _mode = _ReportMode.live;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scenario = _selectedScenario;

    return Scaffold(
      appBar: AppBar(title: const Text('Side-Effect Report')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<_ReportMode>(
            segments: const [
              ButtonSegment(
                value: _ReportMode.live,
                label: Text('Live'),
                icon: Icon(Icons.cloud_outlined),
              ),
              ButtonSegment(
                value: _ReportMode.sample,
                label: Text('Sample'),
                icon: Icon(Icons.science_outlined),
              ),
            ],
            selected: {_mode},
            onSelectionChanged: (selection) =>
                setState(() => _mode = selection.first),
          ),
          const SizedBox(height: 16),

          if (_mode == _ReportMode.live)
            LiveReportView(api: widget.api)
          else ...[
            const _SampleDataBanner(),
            const SizedBox(height: 16),

            // 1) Red-flag senaryoları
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

            // 2) İlaçlara göre örnek yan etkiler
            Text('Side effects by medicine', style: textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final item in sampleReport) _MedicineCard(item: item),
          ],
          const SizedBox(height: 16),

          // 3) Uyarı kuralları tablosu
          const _AlertRulesSection(),
        ],
      ),
    );
  }
}

/// Raporun örnek veri olduğunu açıkça belirten bilgi kutusu.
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

/// Bir ilacın örnek yan etkilerini sıklık rozeti ve kısa uyarıyla listeler.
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

/// Uyarı kuralları tablosu: sıklık ve uyarının ne zaman gösterileceği ayrı sütunlarda.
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
            border: TableBorder.all(color: Colors.grey.shade400),
            columnWidths: const {
              0: FlexColumnWidth(3),
              1: FlexColumnWidth(2),
              2: FlexColumnWidth(3),
            },
            children: [
              TableRow(
                decoration: BoxDecoration(color: Colors.grey.shade200),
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
