import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:side_effect_tracker/config/api_config.dart';
import 'package:side_effect_tracker/logic/week_stats.dart';
import 'package:side_effect_tracker/models/api_models.dart';
import 'package:side_effect_tracker/models/medicine.dart';
import 'package:side_effect_tracker/models/medicine_photo.dart';
import 'package:side_effect_tracker/models/safety_models.dart';
import 'package:side_effect_tracker/models/stock_models.dart';
import 'package:side_effect_tracker/models/symptom_causes.dart';
import 'package:side_effect_tracker/models/symptom_drugs.dart';

/// The only class that talks to the backend. Screens know nothing about HTTP;
/// they call its methods and get errors as an ApiException.
class ApiClient {
  ApiClient({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        baseUrl = baseUrl ?? ApiConfig.baseUrl;

  final http.Client _client;
  final String baseUrl;

  /// Looks up a medicine in the backend. Small typing mistakes and upper/lower case are accepted.
  /// Throws [DrugNotFoundException] (with suggestions) or [ApiException] if the server is unreachable.
  Future<DrugLookup> lookupDrug(String name) async {
    final encoded = Uri.encodeComponent(name.trim());
    final response = await _send(
      () => _client.get(Uri.parse('$baseUrl/drugs/$encoded/side-effects')),
      const Duration(seconds: 15),
    );

    if (response.statusCode == 404) {
      throw _notFound(response);
    }
    if (response.statusCode != 200) {
      throw ApiException('Server error (${response.statusCode}).');
    }
    final json = _decode(response);
    return DrugLookup(
      drug: json['drug'] as String,
      sideEffectCount: (json['count'] as num?)?.toInt() ?? 0,
    );
  }

  /// Sends the diary note and the medicines, returns symptoms and check results (POST /report).
  /// With [useAi] false (no permission from the user) the backend does not send the note to Gemini.
  /// The first request can take a few seconds because of openFDA and Gemini.
  /// Each medicine is a name (String) or a [Medicine]; a [Medicine] is sent as
  /// `{"name", "type", "start_date", "end_date"}` so the backend can use the dates.
  Future<ReportResponse> report({
    required List<Object> medicines,
    required String note,
    bool useAi = false,
  }) async {
    final response = await _send(
      () => _client.post(
        Uri.parse('$baseUrl/report'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'medicines': [for (final m in medicines) medicineForApi(m)],
          'note': note,
          'use_ai': useAi,
        }),
      ),
      const Duration(seconds: 90),
    );

    if (response.statusCode == 400) {
      throw ApiException(_detailMessage(response) ?? 'The diary note is empty.');
    }
    if (response.statusCode != 200) {
      throw ApiException('Server error (${response.statusCode}).');
    }
    return ReportResponse.fromJson(_decode(response));
  }

  /// Turns the numbers of the week into sentences. The notes themselves are not sent.
  Future<WeekSummary> weeklySummary(WeekStats week, {required bool useAi}) async {
    final response = await _post(
      '/weekly-summary',
      {
        'use_ai': useAi,
        'days': [
          for (final day in week.days)
            {
              'date': day.date.toIso8601String().substring(0, 10),
              'notes': day.checkedNotes,
              'symptoms': day.symptoms,
              'level': apiLevel(day.risk),
            },
        ],
        // Regular and short-term medicines are kept apart (only names and dates).
        'medicines': [for (final m in week.medicines) m.toApi()],
      },
      const Duration(seconds: 40),
    );
    final json = _decode(response);
    return WeekSummary(
      text: json['text'] as String? ?? '',
      usedAi: json['method'] == 'gemini',
    );
  }

  /// Reads a photo of a medicine box (Gemini). Called only if the user allowed AI.
  Future<List<PhotoMedicine>> readMedicinePhoto(Uint8List photo) async {
    final response = await _post(
      '/medicine-from-photo',
      {'image_base64': base64Encode(photo)},
      const Duration(seconds: 60),
    );
    final items = (_decode(response)['items'] as List<dynamic>?) ?? const [];
    return [
      for (final item in items)
        PhotoMedicine.fromJson(item as Map<String, dynamic>),
    ];
  }

  /// 3 to 5 possible causes of each symptom of a note (POST /symptom-causes).
  /// With [useAi] false the backend gives only the general list and Gemini is not used.
  Future<SymptomCauses> symptomCauses({
    required String note,
    required DateTime noteDate,
    required List<String> symptoms,
    required List<String> medicines,
    List<String> allergies = const [],
    required bool useAi,
  }) async {
    final response = await _post(
      '/symptom-causes',
      {
        'note': note,
        'note_date': noteDate.toIso8601String().substring(0, 10),
        'symptoms': symptoms,
        'medicines': medicines,
        'allergies': allergies,
        'use_ai': useAi,
      },
      const Duration(seconds: 40),
    );
    return SymptomCauses.fromJson(_decode(response));
  }

  /// "Did you forget a medicine?": medicines whose label lists the symptom
  /// (GET /side-effects/{symptom}/drugs). [exclude] are the medicines the user
  /// already takes; [mentioned] are the ones written in the note (they come first).
  Future<SymptomDrugs> symptomDrugs(
    String symptom, {
    int limit = 10,
    List<String> exclude = const [],
    List<String> mentioned = const [],
  }) async {
    final uri = Uri.parse('$baseUrl/side-effects/${Uri.encodeComponent(symptom)}/drugs')
        .replace(queryParameters: {
      'limit': '$limit',
      if (exclude.isNotEmpty) 'exclude': exclude,
      if (mentioned.isNotEmpty) 'mentioned': mentioned,
    });
    final response = await _send(
      () => _client.get(uri),
      const Duration(seconds: 30),
    );
    if (response.statusCode != 200) {
      throw ApiException(_detailMessage(response) ??
          'Server error (${response.statusCode}).');
    }
    return SymptomDrugs.fromJson(_decode(response));
  }

  /// Interaction, double medicine, allergy and disease warnings (POST /safety).
  /// Only medicine, allergy and condition names and the pregnancy yes/no are sent: no notes, no name.
  Future<SafetyReport> safety({
    required List<String> medicines,
    List<String> allergies = const [],
    List<String> conditions = const [],
    bool pregnant = false,
    bool breastfeeding = false,
  }) async {
    final response = await _post(
      '/safety',
      {
        'medicines': medicines,
        'allergies': allergies,
        'conditions': conditions,
        'pregnant': pregnant,
        'breastfeeding': breastfeeding,
      },
      const Duration(seconds: 90), // New drugs: openFDA labels take a few seconds.
    );
    return SafetyReport.fromJson(_decode(response));
  }

  /// Days left, refill reminder and expiry for each box (POST /stock). The server only calculates.
  Future<List<StockResult>> stock(List<StockItemInput> items) async {
    final response = await _post(
      '/stock',
      {'items': [for (final item in items) item.toJson()]},
      const Duration(seconds: 30),
    );
    return [
      for (final json in _decodeList(response))
        StockResult.fromJson(json as Map<String, dynamic>),
    ];
  }

  /// The PDF for the doctor (POST /report/pdf). The server stores nothing.
  Future<Uint8List> doctorReportPdf(Map<String, dynamic> body) async =>
      (await _post('/report/pdf', body, const Duration(seconds: 90))).bodyBytes;

  /// The emergency card as a PDF (POST /emergency-card/pdf).
  Future<Uint8List> emergencyCardPdf(Map<String, dynamic> body) async =>
      (await _post('/emergency-card/pdf', body, const Duration(seconds: 90)))
          .bodyBytes;

  Future<http.Response> _post(
      String path, Map<String, dynamic> body, Duration timeout) async {
    final response = await _send(
      () => _client.post(
        Uri.parse('$baseUrl$path'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      ),
      timeout,
    );
    if (response.statusCode != 200) {
      throw ApiException(_detailMessage(response) ??
          'Server error (${response.statusCode}).');
    }
    return response;
  }

  /// Sends the request; turns network errors and timeouts into a readable ApiException.
  Future<http.Response> _send(
    Future<http.Response> Function() request,
    Duration timeout,
  ) async {
    try {
      return await request().timeout(timeout);
    } on TimeoutException {
      throw const ApiException('The server did not answer in time.');
    } catch (_) {
      throw const ApiException('Cannot reach the server. Is the backend running?');
    }
  }

  Map<String, dynamic> _decode(http.Response response) {
    try {
      // bodyBytes + utf8: keeps special characters intact.
      return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw const ApiException('Unexpected answer from the server.');
    }
  }

  List<dynamic> _decodeList(http.Response response) {
    try {
      return jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
    } catch (_) {
      throw const ApiException('Unexpected answer from the server.');
    }
  }

  DrugNotFoundException _notFound(http.Response response) {
    try {
      final detail = _decode(response)['detail'];
      if (detail is Map<String, dynamic>) {
        return DrugNotFoundException(
          detail['message'] as String? ?? 'Drug not found',
          suggestions: List<String>.from(
            (detail['suggestions'] as List<dynamic>?) ?? const [],
          ),
        );
      }
    } on ApiException {
      // The answer could not be read: return "not found" without suggestions.
    }
    return const DrugNotFoundException('Drug not found');
  }

  String? _detailMessage(http.Response response) {
    try {
      final detail = _decode(response)['detail'];
      if (detail is Map<String, dynamic>) return detail['message'] as String?;
      if (detail is String) return detail;
    } on ApiException {
      // Could not be read.
    }
    return null;
  }
}
