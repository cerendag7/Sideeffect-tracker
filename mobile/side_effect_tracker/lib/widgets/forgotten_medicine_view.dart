import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/models/api_models.dart';
import 'package:side_effect_tracker/models/symptom_drugs.dart';

/// "Did you forget a medicine?": for each symptom of the report, medicines whose label
/// lists it. Closed at first and loaded when opened, so the report itself stays fast.
/// Medicines written in the note come first; the user can add one to the list.
class ForgottenMedicineView extends StatelessWidget {
  const ForgottenMedicineView({
    super.key,
    required this.api,
    required this.symptoms,
    required this.medicines,
    required this.mentioned,
    required this.onAdd,
  });

  final ApiClient api;
  final List<String> symptoms;

  /// Medicines the user already takes (left out of the list).
  final List<String> medicines;

  /// Medicines written in the note, as written ("Nurofen").
  final List<String> mentioned;
  final ValueChanged<String> onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Did you forget a medicine?', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Medicines whose label lists the symptom. Open one to see them.',
              style: theme.textTheme.bodySmall,
            ),
            for (final symptom in symptoms)
              _SymptomDrugsTile(
                api: api,
                symptom: symptom,
                medicines: medicines,
                mentioned: mentioned,
                onAdd: onAdd,
              ),
          ],
        ),
      ),
    );
  }
}

class _SymptomDrugsTile extends StatefulWidget {
  const _SymptomDrugsTile({
    required this.api,
    required this.symptom,
    required this.medicines,
    required this.mentioned,
    required this.onAdd,
  });

  final ApiClient api;
  final String symptom;
  final List<String> medicines;
  final List<String> mentioned;
  final ValueChanged<String> onAdd;

  @override
  State<_SymptomDrugsTile> createState() => _SymptomDrugsTileState();
}

class _SymptomDrugsTileState extends State<_SymptomDrugsTile> {
  SymptomDrugs? _drugs;
  String? _error;
  bool _loading = false;

  /// Asks the backend the first time the tile is opened.
  Future<void> _load() async {
    if (_drugs != null || _loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final drugs = await widget.api.symptomDrugs(
        widget.symptom,
        exclude: widget.medicines,
        mentioned: widget.mentioned,
      );
      if (mounted) setState(() => _drugs = drugs);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final drugs = _drugs;
    return ExpansionTile(
      key: Key('forgotten_${widget.symptom}'),
      title: Text(widget.symptom),
      shape: const Border(),
      collapsedShape: const Border(),
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: 8),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      onExpansionChanged: (open) {
        if (open) _load();
      },
      children: [
        if (_loading) const LinearProgressIndicator(),
        if (_error != null)
          Text('The list could not be loaded: $_error',
              style: theme.textTheme.bodySmall),
        if (drugs != null && drugs.drugs.isEmpty)
          const Text('No other medicine found for this symptom.'),
        if (drugs != null) ...[
          for (final drug in drugs.drugs)
            _DrugRow(drug: drug, onAdd: widget.onAdd),
          const SizedBox(height: 4),
          Text(
            // The honest limit of the data, from the backend notes.
            'A high number does not prove the medicine caused the symptom: '
            'a report lists every medicine the patient took.'
            '${drugs.source == 'labels' ? ' (FDA numbers could not be loaded.)' : ''}',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}

class _DrugRow extends StatelessWidget {
  const _DrugRow({required this.drug, required this.onAdd});

  final SymptomDrug drug;
  final ValueChanged<String> onAdd;

  @override
  Widget build(BuildContext context) {
    final details = [
      if (drug.mentionedInNote) 'In your note',
      if (drug.mentionedInNote && !drug.onLabel) 'Not on the label for this symptom',
      if (drug.fdaText != null) drug.fdaText!,
      if (drug.reports != null) '${drug.reports} FDA reports',
      if (drug.frequency != null) 'Label: ${drug.frequency}',
    ];
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        drug.mentionedInNote ? Icons.edit_note : Icons.medication_outlined,
      ),
      title: Text(drug.name),
      subtitle: details.isEmpty ? null : Text(details.join(' · ')),
      trailing: TextButton(
        key: Key('addForgotten_${drug.name}'),
        onPressed: () => onAdd(drug.name),
        child: const Text('Add to my list'),
      ),
    );
  }
}
