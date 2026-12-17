import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/models/api_models.dart';
import 'package:side_effect_tracker/models/side_effect.dart';

http.Response jsonResponse(Object body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

ApiClient clientWith(Future<http.Response> Function(http.Request) handler) =>
    ApiClient(client: MockClient(handler), baseUrl: 'http://test');

void main() {
  group('lookupDrug', () {
    test('returns the backend name and the number of side effects', () async {
      late http.Request seen;
      final api = clientWith((request) async {
        seen = request;
        return jsonResponse({
          'query': 'Aspirn',
          'drug': 'aspirin',
          'count': 87,
          'side_effects': [],
        });
      });

      final lookup = await api.lookupDrug(' Aspirn ');

      expect(lookup.drug, 'aspirin');
      expect(lookup.sideEffectCount, 87);
      expect(seen.method, 'GET');
      expect(seen.url.path, '/drugs/Aspirn/side-effects');
    });

    test('404 gives DrugNotFoundException with suggestions', () async {
      final api = clientWith((request) async => jsonResponse({
            'detail': {
              'message': "Drug 'insulin' not found",
              'suggestions': ['insulin aspart', 'insulin lispro'],
            },
          }, 404));

      await expectLater(
        () => api.lookupDrug('insulin'),
        throwsA(isA<DrugNotFoundException>().having(
          (e) => e.suggestions,
          'suggestions',
          ['insulin aspart', 'insulin lispro'],
        )),
      );
    });

    test('network error gives ApiException', () async {
      final api = clientWith((request) async {
        throw http.ClientException('connection refused');
      });

      await expectLater(
          () => api.lookupDrug('aspirin'), throwsA(isA<ApiException>()));
    });

    test('server error gives ApiException', () async {
      final api = clientWith((request) async => http.Response('boom', 500));

      await expectLater(
          () => api.lookupDrug('aspirin'), throwsA(isA<ApiException>()));
    });
  });

  group('report', () {
    final reportJson = {
      'note': {
        'text': 'I feel dizzy',
        'method': 'gemini',
        'symptoms': ['Dizziness'],
        'unmatched': [],
        'warning': null,
      },
      'medicines': [
        {'query': 'omeprazole', 'drug': 'omeprazole'}
      ],
      'unknown_medicines': [
        {'query': 'xyz', 'suggestions': []}
      ],
      'results': [
        {
          'symptom': 'Dizziness',
          'known_term': true,
          'is_known_side_effect': true,
          'matches': [
            {
              'drug': 'omeprazole',
              'frequency': '2.8%',
              'freq_lower': 0.028,
              'freq_upper': 0.028,
              'boxed_warning': false,
              'fda_reports': 14188,
            },
            {
              'drug': 'aspirin',
              'frequency': null,
              'freq_lower': null,
              'freq_upper': null,
              'boxed_warning': true,
              'fda_reports': null,
            },
          ],
        }
      ],
    };

    test('sends medicines and note, parses the answer', () async {
      late http.Request seen;
      final api = clientWith((request) async {
        seen = request;
        return jsonResponse(reportJson);
      });

      final report = await api.report(
        medicines: ['omeprazole', 'aspirin'],
        note: 'I feel dizzy',
      );

      expect(seen.method, 'POST');
      expect(seen.url.path, '/report');
      expect(jsonDecode(seen.body), {
        'medicines': ['omeprazole', 'aspirin'],
        'note': 'I feel dizzy',
        'use_ai': false, // never true without permission
      });

      expect(report.note.method, 'gemini');
      expect(report.note.symptoms, ['Dizziness']);
      expect(report.unknownMedicines, ['xyz']);
      final result = report.results.single;
      expect(result.symptom, 'Dizziness');
      expect(result.matches[0].frequency, Frequency.common);
      expect(result.matches[0].fdaReports, 14188);
      expect(result.matches[1].frequency, Frequency.unknown);
      expect(result.matches[1].boxedWarning, isTrue);
      expect(result.matches[1].fdaReports, isNull);
    });

    test('400 (empty note) gives ApiException with the backend message',
        () async {
      final api = clientWith((request) async => jsonResponse({
            'detail': {'message': 'Diary note is empty.'},
          }, 400));

      await expectLater(
        () => api.report(medicines: ['aspirin'], note: ''),
        throwsA(isA<ApiException>()
            .having((e) => e.message, 'message', 'Diary note is empty.')),
      );
    });

    test('network error gives ApiException', () async {
      final api = clientWith((request) async {
        throw http.ClientException('no route');
      });

      await expectLater(
        () => api.report(medicines: ['aspirin'], note: 'x'),
        throwsA(isA<ApiException>()),
      );
    });
  });
}
