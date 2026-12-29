import 'package:side_effect_tracker/data/ai_consent_storage.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/data/check_history_storage.dart';
import 'package:side_effect_tracker/logic/alert_rules.dart';
import 'package:side_effect_tracker/logic/report_summary.dart';
import 'package:side_effect_tracker/models/api_models.dart';
import 'package:side_effect_tracker/models/check_record.dart';
import 'package:side_effect_tracker/models/diary_entry.dart';
import 'package:side_effect_tracker/models/medicine.dart';

/// Checks one note with the backend and writes the result to the history.
/// The Report and Insights screens both use this; it can also be called
/// to check a note automatically when it is saved.
class NoteChecker {
  NoteChecker(this.api);

  final ApiClient api;
  final AiConsentStorage _consent = AiConsentStorage();
  final CheckHistoryStorage _history = CheckHistoryStorage();

  /// Each medicine is a name (String) or a [Medicine] with its type and dates.
  /// Throws [ApiException] if the server is unreachable; then nothing is saved to the history.
  Future<ReportResponse> check(DiaryEntry entry, List<Object> medicines) async {
    final report = await api.report(
      medicines: medicines,
      note: entry.text,
      useAi: await _consent.isAllowed(),
    );
    await _history.save(recordFor(entry, medicines, report));
    return report;
  }
}

/// Emergency symptoms the app found itself and the backend did not return.
List<String> missedRedFlags(String note, ReportResponse report) => [
      for (final flag in redFlagsInNote(note))
        if (!report.results.any((r) => isSameRedFlag(flag, r.symptom))) flag,
    ];

CheckRecord recordFor(
    DiaryEntry entry, List<Object> medicines, ReportResponse report) {
  // What the app knows about each medicine (type and dates) is used first;
  // for plain names the backend's answer says how they are taken.
  final known = [
    for (final m in medicines)
      if (m is Medicine)
        RecordMedicine(name: m.name, type: m.type, endDate: m.endDate),
  ];
  final knownNames = {for (final m in known) m.name.toLowerCase()};
  return CheckRecord(
    noteCreatedAt: entry.createdAt,
    medicines: [for (final m in medicines) medicineName(m)],
    symptoms: [
      for (final flag in missedRedFlags(entry.text, report))
        CheckedSymptom(name: flag, level: AlertLevel.urgent),
      for (final r in report.results)
        CheckedSymptom(name: r.symptom, level: alertForResult(r).level),
    ],
    medicineInfo: [
      ...known,
      for (final m in report.medicines)
        if (m.name.isNotEmpty && !knownNames.contains(m.name.toLowerCase()))
          RecordMedicine(name: m.name, type: m.type, endDate: m.endDate),
    ],
  );
}
