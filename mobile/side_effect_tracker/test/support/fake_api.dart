import 'dart:typed_data';

import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/logic/medicine_store.dart';
import 'package:side_effect_tracker/logic/week_stats.dart';
import 'package:side_effect_tracker/models/api_models.dart';
import 'package:side_effect_tracker/models/medicine_photo.dart';

/// Fake ApiClient used in tests instead of the real backend (no internet needed).
class FakeApiClient extends ApiClient {
  FakeApiClient({
    this.offline = false,
    this.unknown = const {},
    this.corrections = const {},
    this.suggestions = const ['insulin aspart'],
    this.reportResponse,
    this.photoItems = const [],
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

  /// AI permissions received by report(), in order.
  final List<bool> useAiSeen = [];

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
    required List<String> medicines,
    required String note,
    bool useAi = false,
  }) async {
    useAiSeen.add(useAi);
    if (offline) throw const ApiException('offline');
    return reportResponse ?? (throw const ApiException('no fake report'));
  }

  @override
  Future<WeekSummary> weeklySummary(WeekStats week,
      {required bool useAi}) async {
    if (offline) throw const ApiException('offline');
    return const WeekSummary(text: 'AI text of the week.', usedAi: true);
  }

  @override
  Future<List<PhotoMedicine>> readMedicinePhoto(Uint8List photo) async {
    if (offline) throw const ApiException('offline');
    return photoItems;
  }
}
