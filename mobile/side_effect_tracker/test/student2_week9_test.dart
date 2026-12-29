import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:side_effect_tracker/data/ai_consent_storage.dart';
import 'package:side_effect_tracker/data/diary_storage.dart';
import 'package:side_effect_tracker/data/medicine_storage.dart';
import 'package:side_effect_tracker/logic/alert_reason.dart';
import 'package:side_effect_tracker/logic/alert_rules.dart';
import 'package:side_effect_tracker/logic/note_checker.dart';
import 'package:side_effect_tracker/logic/report_summary.dart';
import 'package:side_effect_tracker/logic/week_stats.dart';
import 'package:side_effect_tracker/models/api_models.dart';
import 'package:side_effect_tracker/models/check_record.dart';
import 'package:side_effect_tracker/models/diary_entry.dart';
import 'package:side_effect_tracker/models/symptom_causes.dart';
import 'package:side_effect_tracker/widgets/live_report_view.dart';
import 'package:side_effect_tracker/widgets/week_charts.dart';

import 'support/fake_api.dart';

final _noteTime = DateTime(2026, 12, 24, 9);

/// The supervisor's case: swelling after a new medicine, in someone with an allergy.
ReportResponse _report({bool finishedLongAgo = false}) =>
    ReportResponse.fromJson(jsonDecode('''
{"note": {"text": "x", "method": "dictionary", "symptoms": ["Headache"],
          "evidence": {"Headache": ["head hurts"]}, "unmatched": [], "warning": null,
          "time": [{"text": "since Monday", "kind": "since", "date": "2026-12-21"},
                   {"text": "after my dose", "kind": "after_dose", "date": null}],
          "mentioned_medicines": [{"query": "Nurofen", "drugs": ["ibuprofen"], "lists": ["Headache"]}]},
 "medicines": [{"query": "Augmentin", "drug": "amoxicillin", "type": "set_days",
                "start_date": "2026-12-01", "end_date": "2026-12-07", "status": "finished"},
               {"query": "warfarin", "drug": "warfarin", "type": "regular",
                "start_date": "2026-01-01", "end_date": null, "status": "active"}],
 "unknown_medicines": [],
 "results": [{"symptom": "Headache", "known_term": true, "is_known_side_effect": true,
   "matches": [{"drug": "amoxicillin", "frequency": "rare",
                "timing": {"status": "${finishedLongAgo ? 'after_end' : 'while_taking'}",
                           "fits": ${finishedLongAgo ? 'false' : 'true'}, "days": 14,
                           "message": "Noted 14 days after you finished Augmentin, so Augmentin is unlikely to be the cause."}}]}]}
''') as Map<String, dynamic>);

const _causes = SymptomCauses(
  usedAi: true,
  note: 'Symptoms can have many causes.',
  bySymptom: {
    'Headache': [
      PossibleCause(
          title: 'Not enough sleep',
          text: 'Too little sleep can cause headaches.',
          category: 'daily_life',
          basedOn: ['slept 3 hours'],
          source: 'note'),
      PossibleCause(
          title: 'Allergy to the medicine or an ingredient in it',
          text: 'An allergy can cause swelling, rash or itching.',
          category: 'medicines',
          basedOn: ['allergy: pollen']),
      PossibleCause(
          title: 'Tension',
          text: 'Tight neck muscles may cause a headache.',
          source: 'gemini'),
    ],
  },
);

void _tallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<FakeApiClient> _check(WidgetTester tester, ReportResponse report,
    {bool ai = false}) async {
  _tallScreen(tester);
  SharedPreferences.setMockInitialValues({
    MedicineStorage.storageKey: ['Augmentin', 'warfarin'],
    DiaryStorage.storageKey: [
      jsonEncode(
          DiaryEntry(text: 'Slept 3 hours, head hurts', createdAt: _noteTime)
              .toJson()),
    ],
    AiConsentStorage.storageKey: ai,
  });
  final api = FakeApiClient(reportResponse: report, causes: _causes);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(child: LiveReportView(api: api)),
    ),
  ));
  await tester.tap(find.byKey(const Key('checkNoteButton')));
  await tester.pumpAndSettle();
  return api;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('a short course that ended is not linked', () {
    test('the alert ignores a medicine whose dates do not fit', () {
      final linked = _report().results.single;
      final notLinked = _report(finishedLongAgo: true).results.single;
      expect(alertForResult(linked).title, 'Rare side effect');
      expect(notLinked.isLinkedSideEffect, isFalse);
      expect(alertForResult(notLinked).level, AlertLevel.info);
      expect(alertForResult(notLinked).title, isNot('Rare side effect'));
      expect(alertReason(notLinked), contains('dates do not fit'));
    });

    testWidgets('the report says why it is not linked', (tester) async {
      await _check(tester, _report(finishedLongAgo: true));
      expect(find.text('amoxicillin: not linked'), findsOneWidget);
      expect(find.textContaining('14 days after you finished Augmentin'),
          findsOneWidget);
      expect(find.text('Rare side effect'), findsNothing);
    });
  });

  group('report additions', () {
    testWidgets('time in the note and a medicine missing from the list',
        (tester) async {
      await _check(tester, _report());
      expect(
          find.text(
              'Time in your note: since Monday (21 December) · after my dose'),
          findsOneWidget);
      expect(
          find.text('You wrote about Nurofen (ibuprofen), which is not in your '
              'medicine list.'),
          findsOneWidget);
      expect(find.text('Its label lists Headache.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('addMentioned_Nurofen')));
      await tester.pumpAndSettle();
      expect(await MedicineStorage().loadMedicines(),
          ['Augmentin', 'warfarin', 'Nurofen']);
      expect(find.textContaining('Check again to include it'), findsOneWidget);
    });

    testWidgets('possible causes, the ones from the note first',
        (tester) async {
      final api = await _check(tester, _report(), ai: true);
      expect(api.causesSeen.single['symptoms'], ['Headache']);
      expect(api.causesSeen.single['useAi'], isTrue);
      expect(find.text('Possible causes'), findsOneWidget);
      expect(
          find.textContaining('Written by AI for your note'), findsOneWidget);
      expect(find.text('From your note: “slept 3 hours”'), findsOneWidget);
      expect(find.text('Allergy in your profile: pollen'), findsOneWidget);
      expect(tester.getTopLeft(find.text('Not enough sleep')).dy,
          lessThan(tester.getTopLeft(find.text('Tension')).dy));
    });

    testWidgets('without AI permission the causes ask for the general list',
        (tester) async {
      final api = await _check(tester, _report());
      expect(api.causesSeen.single['useAi'], isFalse);
      expect(find.textContaining('General causes (AI was not used)'),
          findsNothing); // the fake answers usedAi: true either way
    });
  });

  group('weekly summary and chart', () {
    final notes = [
      DiaryEntry(text: 'a', createdAt: DateTime(2026, 12, 22, 9)),
      DiaryEntry(text: 'b', createdAt: DateTime(2026, 12, 22, 20)),
    ];

    WeekStats week() => WeekStats.of(
          start: DateTime(2026, 12, 24),
          entries: notes,
          records: [
            recordFor(notes[0], const ['Augmentin', 'warfarin'], _report()),
            CheckRecord(
              noteCreatedAt: notes[1].createdAt,
              medicines: const ['warfarin'],
              symptoms: const [
                CheckedSymptom(name: 'Headache', level: AlertLevel.info),
              ],
            ),
          ],
        );

    test('regular and short-term medicines are kept apart', () {
      final summary = week().summary;
      expect(summary, contains('Regular medicines: warfarin.'));
      expect(
          summary,
          contains(
              'Short-term medicines: Augmentin (finished on 7 December).'));
      expect(summary, contains('are not linked to it.'));
    });

    test('the medicine type survives saving', () {
      final record =
          recordFor(notes[0], const ['Augmentin', 'warfarin'], _report());
      final again = CheckRecord.fromJson(
          jsonDecode(jsonEncode(record.toJson())) as Map<String, dynamic>);
      expect(again.medicineInfo.first.isShortTerm, isTrue);
      expect(again.medicineInfo.first.endDate, DateTime(2026, 12, 7));
      expect(again.medicineInfo.last.toApi(),
          {'name': 'warfarin', 'type': 'regular'});
    });

    test('without types all medicines are listed together', () {
      expect(
          medicinesText(const [RecordMedicine(name: 'omeprazole')],
              end: DateTime(2026, 12, 27)),
          ' Medicines: omeprazole.');
    });

    testWidgets('the chart says it counts symptoms, not notes', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: SymptomsPerDayChart(days: week().days)),
      ));
      expect(find.byKey(const Key('symptomChartCaption')), findsOneWidget);
      expect(
          find.textContaining('It is not the number of notes'), findsOneWidget);
      // Tuesday: one symptom in two notes counts once.
      final tuesday = week().days[1];
      expect(tuesday.checkedNotes, 2);
      expect(tuesday.symptoms, ['Headache']);
      expect(find.bySemanticsLabel(RegExp('22 December: 1 symptom in 2 notes')),
          findsOneWidget);
    });
  });
}
