import 'dart:typed_data';

import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/logic/medicine_store.dart';
import 'package:side_effect_tracker/logic/week_stats.dart';
import 'package:side_effect_tracker/models/api_models.dart';
import 'package:side_effect_tracker/models/medicine_photo.dart';
import 'package:side_effect_tracker/models/symptom_causes.dart';

/// Fake ApiClient used in tests instead of the real backend (no internet needed).
class FakeApiClient extends ApiClient {
  FakeApiClient({
    this.offline = false,
    this.unknown = const {},
    this.corrections = const {},
    this.suggestions = const ['insulin aspart'],
    this.reportResponse,
    this.photoItems = const [],
    this.causes,
  });

  /// true: behaves as if the server cannot be reached.
  final bool offline;

  /// Medicines that are not found (normalized, lower case).
  final Set<String> unknown;

  /// Spelling corrections: {'aspirn': 'aspirin'}
  final Map<String, String> corrections;
  final List<String> suggestions;
  final ReportResponse? reportResponse;
  final List<PhotoMedicine> photoItems;

  /// Answer of symptomCauses(); null = an empty general list.
  final SymptomCauses? causes;

  /// Requests sent to symptomCauses(): {'symptoms', 'allergies', 'useAi', ...}.
  final List<Map<String, Object>> causesSeen = [];

  /// The last week sent to weeklySummary().
  WeekStats? weekSeen;

  /// AI permissions received by report(), in order.
  final List<bool> useAiSeen = [];

  /// The medicines (names or Medicine objects) of each report() call.
  final List<List<Object>> medicinesSeen = [];

  @override
  Future<DrugLookup> lookupDrug(String name) async {
    if (offline) throw const ApiException('offline');
    final key = MedicineStore.normalize(name);
    if (unknown.contains(key)) {
      throw DrugNotFoundException("Drug '$name' not found",
          suggestions: suggestions);
    }
    return DrugLookup(drug: corrections[key] ?? key, sideEffectCount: 12);
  }

  @override
  Future<ReportResponse> report({
    required List<Object> medicines,
    required String note,
    bool useAi = false,
  }) async {
    useAiSeen.add(useAi);
    medicinesSeen.add(medicines);
    if (offline) throw const ApiException('offline');
    return reportResponse ?? (throw const ApiException('no fake report'));
  }

  @override
  Future<WeekSummary> weeklySummary(WeekStats week,
      {required bool useAi}) async {
    weekSeen = week;
    if (offline) throw const ApiException('offline');
    return const WeekSummary(text: 'AI text of the week.', usedAi: true);
  }

  @override
  Future<SymptomCauses> symptomCauses({
    required String note,
    required DateTime noteDate,
    required List<String> symptoms,
    required List<String> medicines,
    List<String> allergies = const [],
    required bool useAi,
  }) async {
    causesSeen.add({
      'symptoms': symptoms,
      'medicines': medicines,
      'allergies': allergies,
      'useAi': useAi,
    });
    if (offline) throw const ApiException('offline');
    return causes ?? const SymptomCauses(usedAi: false, bySymptom: {});
  }

  @override
  Future<List<PhotoMedicine>> readMedicinePhoto(Uint8List photo) async {
    if (offline) throw const ApiException('offline');
    return photoItems;
  }
}