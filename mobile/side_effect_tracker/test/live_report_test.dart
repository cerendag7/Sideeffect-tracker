import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:side_effect_tracker/app.dart';
import 'package:side_effect_tracker/data/diary_storage.dart';
import 'package:side_effect_tracker/data/medicine_storage.dart';
import 'package:side_effect_tracker/logic/alert_rules.dart';
import 'package:side_effect_tracker/logic/report_summary.dart';
import 'package:side_effect_tracker/models/api_models.dart';
import 'package:side_effect_tracker/models/diary_entry.dart';
import 'package:side_effect_tracker/models/side_effect.dart';

import 'support/fake_api.dart';

const _reportJson = '''
{
  "note": {
    "text": "I cannot breathe, headache and nausea",
    "method": "dictionary",
    "symptoms": ["Dyspnoea", "Headache", "Nausea"],
    "unmatched": ["feeling blue"],
    "warning": "Gemini key missing, used keyword matching"
  },
  "medicines": [{"query": "omeprazole", "drug": "omeprazole"}],
  "unknown_medicines": [{"query": "xyz", "suggestions": []}],
  "results": [
    {"symptom": "Dyspnoea", "known_term": true, "is_known_side_effect": false, "matches": []},
    {"symptom": "Headache", "known_term": true, "is_known_side_effect": true,
     "matches": [{"drug": "omeprazole", "frequency": "common", "freq_lower": 0.01,
                  "freq_upper": 1.0, "boxed_warning": false, "fda_reports": 16742}]},
    {"symptom": "Nausea", "known_term": true, "is_known_side_effect": true,
     "matches": [{"drug": "omeprazole", "frequency": "2.8%", "freq_lower": 0.028,
                  "freq_upper": 0.028, "boxed_warning": true, "fda_reports": null}]}
  ]
}
''';

ReportResponse _sampleReport() =>
    ReportResponse.fromJson(jsonDecode(_reportJson) as Map<String, dynamic>);

String _entryJson(String text) =>
    jsonEncode(DiaryEntry(text: text, createdAt: DateTime(2026, 12, 15, 10, 30))
        .toJson());

void main() {
  group('alertForResult', () {
    SymptomResult result(String symptom, bool listed, List<DrugMatch> matches) =>
        SymptomResult(
          symptom: symptom,
          knownTerm: true,
          isKnownSideEffect: listed,
          matches: matches,
        );

    test('red flag is urgent even when it is not a listed side effect', () {
      final alert = alertForResult(result('Dyspnoea', false, []));
      expect(alert.level, AlertLevel.urgent);
    });

    test('not listed and not a red flag gives an info note', () {
      final alert = alertForResult(result('Hiccups', false, []));
      expect(alert.title, 'Not a listed side effect');
    });

    test('rare wins over common when several medicines match', () {
      final matches = [
        const DrugMatch(drug: 'a', frequencyText: 'common'),
        const DrugMatch(drug: 'b', frequencyText: 'rare'),
      ];
      expect(summaryFrequency(matches), Frequency.rare);
      expect(alertForResult(result('Nausea', true, matches)).level,
          AlertLevel.warning);
    });

    test('a boxed warning on any medicine gives the serious warning', () {
      final matches = [
        const DrugMatch(drug: 'a', frequencyText: 'common'),
        const DrugMatch(drug: 'b', boxedWarning: true),
      ];
      expect(alertForResult(result('Nausea', true, matches)).title,
          'Serious warning on the label');
    });

    test('no frequency anywhere gives Unknown', () {
      expect(summaryFrequency([const DrugMatch(drug: 'a')]),
          Frequency.unknown);
    });
  });

  group('redFlagsInNote', () {
    test('finds chest pain and difficulty breathing in plain words', () {
      expect(redFlagsInNote('I have chest pain and difficulty breathing'),
          ['Chest pain', 'Difficulty breathing']);
    });

    test('ignores case and finds other phrasings', () {
      expect(redFlagsInNote("I CAN'T BREATHE"), ['Difficulty breathing']);
      expect(redFlagsInNote('my face is swollen face and tongue'),
          ['Severe allergic reaction']);
    });

    test('a normal note has no red flag', () {
      expect(redFlagsInNote('mild headache after lunch'), isEmpty);
    });

    test('backend MedDRA names count as the same red flag', () {
      expect(isSameRedFlag('Difficulty breathing', 'Dyspnoea'), isTrue);
      expect(isSameRedFlag('Chest pain', 'Dyspnoea'), isFalse);
    });
  });

  group('Report screen, live view', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    Future<void> openReport(WidgetTester tester, FakeApiClient api) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(SideEffectTrackerApp(api: api));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Report'));
      await tester.pumpAndSettle();
    }

    testWidgets('shows the alerts and details from the backend answer',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        MedicineStorage.storageKey: ['omeprazole'],
        DiaryStorage.storageKey: [_entryJson('I cannot breathe, headache')],
      });
      await openReport(tester, FakeApiClient(reportResponse: _sampleReport()));

      await tester.tap(find.byKey(const Key('checkNoteButton')));
      await tester.pumpAndSettle();

      expect(find.text('Seek medical help now'), findsOneWidget);
      expect(find.text('Serious warning on the label'), findsOneWidget);
      expect(find.text('Common side effect'), findsOneWidget);
      expect(find.text('Label: common • FDA reports: 16742'), findsOneWidget);
      expect(find.text('Label: 2.8% • Boxed warning'), findsOneWidget);
      expect(find.text('Symptoms found with simple keyword matching.'),
          findsOneWidget);
      expect(find.textContaining('Gemini key missing'), findsOneWidget);
      expect(find.textContaining('Not found in the drug database: xyz'),
          findsOneWidget);
      expect(find.textContaining('feeling blue'), findsOneWidget);
    });

    testWidgets('asks for a medicine first', (tester) async {
      await openReport(tester, FakeApiClient(reportResponse: _sampleReport()));

      await tester.tap(find.byKey(const Key('checkNoteButton')));
      await tester.pumpAndSettle();

      expect(find.text('Add at least one medicine first (Medicines tab).'),
          findsOneWidget);
    });

    testWidgets('asks for a diary note when there is none', (tester) async {
      SharedPreferences.setMockInitialValues({
        MedicineStorage.storageKey: ['omeprazole'],
      });
      await openReport(tester, FakeApiClient(reportResponse: _sampleReport()));

      await tester.tap(find.byKey(const Key('checkNoteButton')));
      await tester.pumpAndSettle();

      expect(find.text('Write a diary note first (Diary tab).'),
          findsOneWidget);
    });

    testWidgets('shows an error when the server is not reachable',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        MedicineStorage.storageKey: ['omeprazole'],
        DiaryStorage.storageKey: [_entryJson('headache')],
      });
      await openReport(tester, FakeApiClient(offline: true));

      await tester.tap(find.byKey(const Key('checkNoteButton')));
      await tester.pumpAndSettle();

      expect(find.text('offline'), findsOneWidget);
      expect(find.text('Seek medical help now'), findsNothing);
    });

    testWidgets('a not-listed symptom gets one info card without a repeated line',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        MedicineStorage.storageKey: ['aspirin'],
        DiaryStorage.storageKey: [_entryJson('I could not sleep')],
      });
      final insomnia = ReportResponse.fromJson(jsonDecode('''
      {"note": {"text": "x", "method": "gemini", "symptoms": ["Insomnia"],
                "unmatched": [], "warning": null},
       "medicines": [], "unknown_medicines": [],
       "results": [{"symptom": "Insomnia", "known_term": true,
                    "is_known_side_effect": false, "matches": []}]}''')
          as Map<String, dynamic>);
      await openReport(tester, FakeApiClient(reportResponse: insomnia));

      await tester.tap(find.byKey(const Key('checkNoteButton')));
      await tester.pumpAndSettle();

      expect(find.text('Not a listed side effect'), findsOneWidget);
      expect(find.text('Not a listed side effect of your medicines.'),
          findsNothing);
      expect(find.text('Symptoms found with Gemini.'), findsOneWidget);
    });

    testWidgets(
        'red flag in the note is shown even when the backend misses it',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        MedicineStorage.storageKey: ['aspirin'],
        DiaryStorage.storageKey: [
          _entryJson('I have chest pain and difficulty breathing')
        ],
      });
      // Backend hiçbir belirti bulamadı (boş sonuç), uygulama yine de uyarmalı.
      final empty = ReportResponse.fromJson(jsonDecode('''
      {"note": {"text": "x", "method": "dictionary", "symptoms": [],
                "unmatched": [], "warning": null},
       "medicines": [], "unknown_medicines": [], "results": []}''')
          as Map<String, dynamic>);
      await openReport(tester, FakeApiClient(reportResponse: empty));

      await tester.tap(find.byKey(const Key('checkNoteButton')));
      await tester.pumpAndSettle();

      expect(find.text('Seek medical help now'), findsNWidgets(2));
      expect(find.text('No known symptom was found in this note.'),
          findsNothing);
    });

    testWidgets('red flag is shown even when the server is not reachable',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        MedicineStorage.storageKey: ['aspirin'],
        DiaryStorage.storageKey: [_entryJson('I have chest pain')],
      });
      await openReport(tester, FakeApiClient(offline: true));

      await tester.tap(find.byKey(const Key('checkNoteButton')));
      await tester.pumpAndSettle();

      expect(find.text('offline'), findsOneWidget);
      expect(find.text('Seek medical help now'), findsOneWidget);
    });
  });
}
