import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:side_effect_tracker/config/api_config.dart';
import 'package:side_effect_tracker/models/api_models.dart';

/// Backend ile konuşan tek sınıf. Ekranlar HTTP ayrıntısını bilmez;
/// sadece lookupDrug() ve report() çağırır, hataları ApiException olarak alır.
class ApiClient {
  ApiClient({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        baseUrl = baseUrl ?? ApiConfig.baseUrl;

  final http.Client _client;
  final String baseUrl;

  /// İlaç adını backend'de arar. Küçük yazım hataları ve büyük/küçük harf kabul edilir.
  /// Bulunamazsa [DrugNotFoundException] (önerilerle), sunucuya ulaşılamazsa [ApiException] atar.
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

  /// Günlük notu + ilaçlar gider, belirtiler ve kontrol sonucu gelir (POST /report).
  /// İlk istek openFDA ve Gemini yüzünden birkaç saniye sürebilir.
  Future<ReportResponse> report({
    required List<String> medicines,
    required String note,
  }) async {
    final response = await _send(
      () => _client.post(
        Uri.parse('$baseUrl/report'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'medicines': medicines, 'note': note}),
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

  /// İsteği gönderir; ağ hatası ve zaman aşımını anlaşılır bir ApiException'a çevirir.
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
      // bodyBytes + utf8: Türkçe/özel karakterler bozulmasın.
      return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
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
      // Cevap okunamadı: önerisiz "bulunamadı" döneriz.
    }
    return const DrugNotFoundException('Drug not found');
  }

  String? _detailMessage(http.Response response) {
    try {
      final detail = _decode(response)['detail'];
      if (detail is Map<String, dynamic>) return detail['message'] as String?;
      if (detail is String) return detail;
    } on ApiException {
      // Okunamadı.
    }
    return null;
  }
}
