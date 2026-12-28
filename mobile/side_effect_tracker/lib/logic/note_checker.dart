import 'package:side_effect_tracker/data/ai_consent_storage.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/data/check_history_storage.dart';
import 'package:side_effect_tracker/logic/alert_rules.dart';
import 'package:side_effect_tracker/logic/report_summary.dart';
import 'package:side_effect_tracker/models/api_models.dart';
import 'package:side_effect_tracker/models/check_record.dart';
import 'package:side_effect_tracker/models/diary_entry.dart';

/// Checks one note with the backend and writes the result to the history.
/// The Report and Insights screens both use this; it can also be called
/// to check a note automatically when it is saved.
class NoteChecker {
  NoteChecker(this.api);

  final ApiClient api;
  final AiConsentStorage _consent = AiConsentStorage();
  final CheckHistoryStorage _history = CheckHistoryStorage();

  /// Throws [ApiException] if the server is unreachable; then nothing is saved to the history.
  Future<ReportResponse> check(DiaryEntry entry, List<String> medicines) async {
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
    DiaryEntry entry, List<String> medicines, ReportResponse report) {
  return CheckRecord(
    noteCreatedAt: entry.createdAt,
    medicines: medicines,
    symptoms: [
      for (final flag in missedRedFlags(entry.text, report))
        CheckedSymptom(name: flag, level: AlertLevel.urgent),
      for (final r in report.results)
        CheckedSymptom(name: r.symptom, level: alertForResult(r).level),
    ],
    medicineInfo: [
      for (final m in report.medicines)
        if (m.name.isNotEmpty)
          RecordMedicine(name: m.name, type: m.type, endDate: m.endDate),
    ],
  );
}
