import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/ai_consent_storage.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/logic/user_profile.dart';
import 'package:side_effect_tracker/models/api_models.dart';
import 'package:side_effect_tracker/models/diary_entry.dart';
import 'package:side_effect_tracker/models/symptom_causes.dart';

/// "Possible causes" under the report: 3 to 5 for each symptom, the ones the note points to
/// first ("slept 3 hours" puts sleep on top). Without AI only the general list is shown.
/// Loaded after the report; if it fails, the report itself is not affected.
class PossibleCausesView extends StatefulWidget {
  const PossibleCausesView({
    super.key,
    required this.api,
    required this.entry,
    required this.symptoms,
    required this.medicines,
    this.allergies,
  });

  final ApiClient api;
  final DiaryEntry entry;
  final List<String> symptoms;
  final List<String> medicines;

  /// Saved allergies; null = read them from the profile.
  final List<String>? allergies;

  @override
  State<PossibleCausesView> createState() => _PossibleCausesViewState();
}

class _PossibleCausesViewState extends State<PossibleCausesView> {
  SymptomCauses? _causes;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final causes = await widget.api.symptomCauses(
        note: widget.entry.text,
        noteDate: widget.entry.createdAt,
        symptoms: widget.symptoms,
        medicines: widget.medicines,
        allergies: widget.allergies ?? appProfile.allergyList,
        useAi: await AiConsentStorage().isAllowed(),
      );
      if (mounted) setState(() => _causes = causes);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final causes = _causes;
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Possible causes', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            if (_loading) const LinearProgressIndicator(),
            if (_error != null)
              Text('Possible causes could not be loaded: $_error',
                  style: theme.textTheme.bodySmall),
            if (causes != null) ...[
              Text(
                causes.usedAi
                    ? 'Written by AI for your note. Causes your note points '
                        'to are first.'
                    : 'General causes (AI was not used). Causes your note '
                        'points to are first.',
                style: theme.textTheme.bodySmall,
              ),
              for (final symptom in widget.symptoms)
                if ((causes.bySymptom[symptom] ?? const []).isNotEmpty)
                  _SymptomCausesTile(
                    symptom: symptom,
                    causes: causes.bySymptom[symptom]!,
                    expanded: widget.symptoms.length == 1,
                  ),
              const SizedBox(height: 4),
              Text(causes.note, style: theme.textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}

class _SymptomCausesTile extends StatelessWidget {
  const _SymptomCausesTile({
    required this.symptom,
    required this.causes,
    required this.expanded,
  });

  final String symptom;
  final List<PossibleCause> causes;
  final bool expanded;

  /// The general list is long: the first 5 are shown, the rest on request.
  static const int _shown = 5;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rest = causes.skip(_shown).toList();
    return ExpansionTile(
      title: Text(symptom),
      initiallyExpanded: expanded,
      shape: const Border(),
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: 8),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final cause in causes.take(_shown)) _CauseRow(cause: cause),
        if (rest.isNotEmpty)
          ExpansionTile(
            title: Text('${rest.length} more general causes',
                style: theme.textTheme.bodyMedium),
            shape: const Border(),
            tilePadding: EdgeInsets.zero,
            children: [for (final cause in rest) _CauseRow(cause: cause)],
          ),
      ],
    );
  }
}

class _CauseRow extends StatelessWidget {
  const _CauseRow({required this.cause});

  final PossibleCause cause;

  static const Map<String, IconData> _icons = {
    'medicines': Icons.medication_outlined,
    'health': Icons.favorite_border,
    'daily_life': Icons.wb_sunny_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final supported = cause.basedOn.isNotEmpty;
    // "allergy: pollen" comes from the profile, the rest from the note.
    final fromProfile = [
      for (final w in cause.basedOn)
        if (w.startsWith('allergy: ')) w.substring(9),
    ];
    final fromNote = [
      for (final w in cause.basedOn)
        if (!w.startsWith('allergy: ')) '“$w”',
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(_icons[cause.category] ?? Icons.circle_outlined, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(cause.title,
                    style: supported
                        ? theme.textTheme.bodyLarge
                            ?.copyWith(fontWeight: FontWeight.bold)
                        : theme.textTheme.bodyLarge),
                if (cause.text.isNotEmpty) Text(cause.text),
                if (fromNote.isNotEmpty)
                  Text('From your note: ${fromNote.join(', ')}',
                      style: theme.textTheme.bodySmall),
                if (fromProfile.isNotEmpty)
                  Text('Allergy in your profile: ${fromProfile.join(', ')}',
                      style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
