import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/models/api_models.dart';
import 'package:side_effect_tracker/models/symptom_drugs.dart';
import 'package:side_effect_tracker/widgets/forgotten_medicine_view.dart';

/// Fake backend: gives a fixed list and remembers what it was asked.
class _Api extends ApiClient {
  final List<Map<String, Object>> asked = [];

  @override
  Future<SymptomDrugs> symptomDrugs(
    String symptom, {
    int limit = 10,
    List<String> exclude = const [],
    List<String> mentioned = const [],
  }) async {
    asked.add({'symptom': symptom, 'exclude': exclude, 'mentioned': mentioned});
    return const SymptomDrugs(symptom: 'Headache', source: 'openfda', drugs: [
      SymptomDrug(name: 'ibuprofen', mentionedInNote: true, onLabel: true),
      SymptomDrug(
          name: 'levothyroxine', reports: 28340, fdaText: 'Often reported'),
    ]);
  }
}

void main() {
  test('SymptomDrugs is read from the backend answer', () {
    final drugs = SymptomDrugs.fromJson({
      'symptom': 'Headache',
      'source': 'labels',
      'drugs': [
        {
          'name': 'ibuprofen',
          'reports': null,
          'frequency': 'common',
          'mentioned_in_note': true,
          'on_label': false,
        },
      ],
    });
    expect(drugs.source, 'labels');
    expect(drugs.drugs.single.name, 'ibuprofen');
    expect(drugs.drugs.single.reports, isNull);
    expect(drugs.drugs.single.mentionedInNote, isTrue);
    expect(drugs.drugs.single.onLabel, isFalse);
  });

  test('ApiClient sends exclude and mentioned once for each name', () async {
    late Uri seen;
    final client = MockClient((request) async {
      seen = request.url;
      return http.Response(
          jsonEncode({'symptom': 'Headache', 'source': 'openfda', 'drugs': []}),
          200);
    });
    final api = ApiClient(client: client, baseUrl: 'http://test');
    await api.symptomDrugs('Headache',
        limit: 10, exclude: ['Parol', 'aspirin'], mentioned: ['Nurofen']);

    expect(seen.path, '/side-effects/Headache/drugs');
    expect(seen.queryParametersAll['exclude'], ['Parol', 'aspirin']);
    expect(seen.queryParametersAll['mentioned'], ['Nurofen']);
    expect(seen.queryParameters['limit'], '10');
  });

  test('A 404 from the backend becomes an ApiException', () async {
    final client = MockClient((request) async => http.Response(
        jsonEncode({'detail': {'message': 'Not a side effect name'}}), 404));
    final api = ApiClient(client: client, baseUrl: 'http://test');
    expect(api.symptomDrugs('xyz'), throwsA(isA<ApiException>()));
  });

  testWidgets('Opening a symptom loads the list; a medicine can be added',
      (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final api = _Api();
    final added = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: ForgottenMedicineView(
            api: api,
            symptoms: const ['Headache'],
            medicines: const ['Parol'],
            mentioned: const ['Nurofen'],
            onAdd: added.add,
          ),
        ),
      ),
    ));

    // Closed: nothing is asked yet.
    expect(find.text('Did you forget a medicine?'), findsOneWidget);
    expect(api.asked, isEmpty);

    await tester.tap(find.byKey(const Key('forgotten_Headache')));
    await tester.pumpAndSettle();

    expect(api.asked.single['exclude'], ['Parol']);
    expect(api.asked.single['mentioned'], ['Nurofen']);
    expect(find.text('ibuprofen'), findsOneWidget);
    expect(find.textContaining('In your note'), findsOneWidget);
    expect(find.textContaining('28340 FDA reports'), findsOneWidget);

    await tester.tap(find.byKey(const Key('addForgotten_levothyroxine')));
    expect(added, ['levothyroxine']);
  });
}
