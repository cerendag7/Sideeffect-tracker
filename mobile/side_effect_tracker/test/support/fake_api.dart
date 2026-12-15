import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/logic/medicine_store.dart';
import 'package:side_effect_tracker/models/api_models.dart';

/// Testlerde gerçek backend yerine kullanılan sahte ApiClient (internet gerekmez).
class FakeApiClient extends ApiClient {
  FakeApiClient({
    this.offline = false,
    this.unknown = const {},
    this.corrections = const {},
    this.suggestions = const ['insulin aspart'],
    this.reportResponse,
  });

  /// true: sunucuya ulaşılamıyormuş gibi davranır.
  final bool offline;

  /// Bulunamayan ilaçlar (normalize edilmiş, küçük harf).
  final Set<String> unknown;

  /// Yazım düzeltmeleri: {'aspirn': 'aspirin'}
  final Map<String, String> corrections;
  final List<String> suggestions;
  final ReportResponse? reportResponse;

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
  }) async {
    if (offline) throw const ApiException('offline');
    return reportResponse ?? (throw const ApiException('no fake report'));
  }
}
