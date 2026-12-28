import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:side_effect_tracker/app.dart';
import 'package:side_effect_tracker/data/ai_consent_storage.dart';
import 'package:side_effect_tracker/data/check_history_storage.dart';
import 'package:side_effect_tracker/data/diary_storage.dart';
import 'package:side_effect_tracker/data/medicine_storage.dart';
import 'package:side_effect_tracker/data/speech_input.dart';
import 'package:side_effect_tracker/logic/alert_reason.dart';
import 'package:side_effect_tracker/logic/alert_rules.dart';
import 'package:side_effect_tracker/logic/risk_level.dart';
import 'package:side_effect_tracker/logic/week_stats.dart';
import 'package:side_effect_tracker/models/api_models.dart';
import 'package:side_effect_tracker/models/check_record.dart';
import 'package:side_effect_tracker/models/diary_entry.dart';
import 'package:side_effect_tracker/models/medicine_photo.dart';
import 'package:side_effect_tracker/screens/insights_screen.dart';
import 'package:side_effect_tracker/widgets/highlighted_note.dart';
import 'package:side_effect_tracker/widgets/medicine_photo_button.dart';

import 'support/fake_api.dart';

final _noteTime = DateTime(2026, 12, 15, 10, 30);

ReportResponse _report() => ReportResponse.fromJson(jsonDecode('''
{"note": {"text": "x", "method": "gemini", "symptoms": ["Nausea", "Chest pain"],
          "evidence": {"Nausea": ["sick"], "Chest pain": ["chset hurts"]},
          "unmatched": [], "warning": null},
 "medicines": [], "unknown_medicines": [],
 "results": [
   {"symptom": "Nausea", "known_term": true, "is_known_side_effect": true,
    "matches": [{"drug": "aspirin", "frequency": "rare"}]},
   {"symptom": "Chest pain", "known_term": true, "is_known_side_effect": false, "matches": []}]}
''') as Map<String, dynamic>);

CheckRecord _record(DateTime time, Map<String, AlertLevel> symptoms) =>
    CheckRecord(
      noteCreatedAt: time,
      medicines: const ['aspirin'],
      symptoms: [
        for (final e in symptoms.entries)
          CheckedSymptom(name: e.key, level: e.value),
      ],
    );

Map<String, Object> _saved({
  List<DiaryEntry> notes = const [],
  List<CheckRecord> records = const [],
  bool? ai,
}) =>
    {
      MedicineStorage.storageKey: ['aspirin'],
      DiaryStorage.storageKey: [for (final n in notes) jsonEncode(n.toJson())],
      CheckHistoryStorage.storageKey: [
        for (final r in records) jsonEncode(r.toJson()),
      ],
      if (ai != null) AiConsentStorage.storageKey: ai,
    };

void _tallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('logic', () {
    test('the most serious alert decides the risk level', () {
      expect(overallRisk([]), RiskLevel.none);
      expect(overallRisk([AlertLevel.info, AlertLevel.info]), RiskLevel.low);
      expect(
          overallRisk([AlertLevel.info, AlertLevel.warning]), RiskLevel.medium);
      expect(overallRisk([AlertLevel.urgent, AlertLevel.info]), RiskLevel.high);
    });

    test('the reason names the rule and the medicine', () {
      final [nausea, chest] = _report().results;
      expect(alertReason(nausea), contains('aspirin lists Nausea as rare'));
      expect(alertReason(chest), contains('emergency list'));
    });

    test('splitByWords marks whole words and keeps the text', () {
      const text = 'Sick, so sick. Sickness';
      final parts = splitByWords(text, ['sick']);
      expect(parts.map((p) => p.text).join(), text);
      expect([
        for (final p in parts)
          if (p.marked) p.text
      ], [
        'Sick',
        'sick'
      ]);
      expect(splitByWords('', ['sick']), isEmpty);
    });

    test('week numbers: days, unchecked notes, other weeks', () {
      DiaryEntry note(int day, int hour) =>
          DiaryEntry(text: 'n', createdAt: DateTime(2026, 12, day, hour));
      final notes = [
        note(13, 23),
        note(14, 0),
        note(16, 9),
        note(16, 20),
        note(20, 23),
        note(21, 0)
      ];
      final week = WeekStats.of(
        start: DateTime(2026, 12, 17),
        entries: notes,
        records: [
          _record(notes[0].createdAt, {'Rash': AlertLevel.info}),
          _record(notes[1].createdAt, {'Nausea': AlertLevel.info}),
          _record(notes[2].createdAt, {'Nausea': AlertLevel.info}),
          _record(notes[3].createdAt,
              {'Nausea': AlertLevel.info, 'Chest pain': AlertLevel.urgent}),
        ],
      );
      expect(week.start, DateTime(2026, 12, 14));
      expect(week.checkedNotes, 3);
      expect(week.unchecked.length, 1);
      expect(week.timeline.length, 4);
      expect(week.days[2].symptoms, ['Nausea', 'Chest pain']);
      expect(week.days[2].risk, RiskLevel.high);
      expect({for (final e in week.symptomDays) e.key: e.value},
          {'Nausea': 2, 'Chest pain': 1});
      expect(
          week.summary,
          startsWith(
              'You wrote 3 notes on 2 days. Most often: Nausea (2 days)'));
      expect(week.summary, contains('16 December'));
      expect(weekTitle(DateTime(2026, 12, 28)), '28 December - 3 January');
    });

    test('results of deleted notes are removed, a broken row is skipped',
        () async {
      SharedPreferences.setMockInitialValues({
        CheckHistoryStorage.storageKey: [
          'not json',
          jsonEncode(_record(_noteTime, {'Nausea': AlertLevel.info}).toJson()),
        ],
      });
      final storage = CheckHistoryStorage();
      expect(
          (await storage.loadForNotes([_noteTime])).single.risk, RiskLevel.low);
      expect(await storage.loadForNotes([]), isEmpty);
      expect(await storage.load(), isEmpty);
    });
  });

  group('report', () {
    final note =
        DiaryEntry(text: 'My chset hurts, I feel sick', createdAt: _noteTime);

    Future<FakeApiClient> check(WidgetTester tester, {bool? ai}) async {
      _tallScreen(tester);
      SharedPreferences.setMockInitialValues(_saved(notes: [note], ai: ai));
      final api = FakeApiClient(reportResponse: _report());
      await tester.pumpWidget(SideEffectTrackerApp(api: api));
      await tester.tap(find.text('Report'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('checkNoteButton')));
      await tester.pumpAndSettle();
      return api;
    }

    testWidgets('shows risk, emergency first, and why', (tester) async {
      await check(tester);
      expect(find.text('Risk level: High'), findsOneWidget);
      expect(tester.getTopLeft(find.text('Seek medical help now')).dy,
          lessThan(tester.getTopLeft(find.text('Rare side effect')).dy));

      await tester.tap(find.text('Why this alert?').first);
      await tester.pumpAndSettle();
      expect(find.text('“chset hurts”'), findsOneWidget);
      expect(find.textContaining('emergency list'), findsOneWidget);
    });

    testWidgets('AI is off until the user allows it', (tester) async {
      final api = await check(tester);
      expect(api.useAiSeen, [false]);

      await tester.tap(find.byKey(const Key('aiConsentButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Allow'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('aiConsentButton')), findsNothing);

      await tester.tap(find.byKey(const Key('checkNoteButton')));
      await tester.pumpAndSettle();
      expect(api.useAiSeen, [false, true]);
    });

    testWidgets('the permission can be taken back in Help', (tester) async {
      final api = await check(tester, ai: true);
      expect(api.useAiSeen, [true]);
      await tester.tap(find.byTooltip('Help and AI'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('aiSwitch')));
      await tester.pumpAndSettle();
      expect(await AiConsentStorage().load(), isFalse);
    });

    testWidgets('the result is kept for Insights', (tester) async {
      await check(tester);
      final record = (await CheckHistoryStorage().load()).single;
      expect(record.noteCreatedAt, _noteTime);
      expect(record.risk, RiskLevel.high);
    });
  });

  group('insights', () {
    Future<void> open(WidgetTester tester, FakeApiClient api) async {
      _tallScreen(tester);
      await tester.pumpWidget(MaterialApp(
        home: InsightsScreen(
          api: api,
          refresh: ValueNotifier(0),
          now: () => DateTime(2026, 12, 17),
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('checks the notes of the week, then shows charts and timeline',
        (tester) async {
      SharedPreferences.setMockInitialValues(_saved(notes: [
        DiaryEntry(text: 'I feel sick', createdAt: _noteTime),
      ]));
      await open(tester, FakeApiClient(reportResponse: _report()));
      expect(find.text('1 note is not checked yet'), findsOneWidget);
      expect(find.text('Different symptoms per day'), findsNothing);

      await tester.tap(find.byKey(const Key('checkWeekButton')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('checkWeekButton')), findsNothing);
      expect(find.text('Different symptoms per day'), findsOneWidget);
      expect(find.text('Most frequent symptoms'), findsOneWidget);
      expect(find.text('Nausea, Chest pain (high risk)'), findsOneWidget);
    });

    testWidgets('an unchecked emergency is visible without the server',
        (tester) async {
      SharedPreferences.setMockInitialValues(_saved(notes: [
        DiaryEntry(text: 'I cant breeth', createdAt: _noteTime),
      ]));
      await open(tester, FakeApiClient(offline: true));
      expect(find.textContaining('Can be an emergency: Difficulty breathing'),
          findsOneWidget);
      await tester.tap(find.byKey(const Key('checkWeekButton')));
      await tester.pumpAndSettle();
      expect(find.text('offline'), findsOneWidget);
    });

    testWidgets('AI summary asks for permission first', (tester) async {
      SharedPreferences.setMockInitialValues(_saved(
        notes: [DiaryEntry(text: 'sick', createdAt: _noteTime)],
        records: [
          _record(_noteTime, {'Nausea': AlertLevel.info})
        ],
      ));
      await open(tester, FakeApiClient());
      await tester.tap(find.byKey(const Key('aiSummaryButton')));
      await tester.pumpAndSettle();
      expect(find.text('Allow AI?'), findsOneWidget);
      await tester.tap(find.text('Allow'));
      await tester.pumpAndSettle();
      expect(find.text('AI text of the week.'), findsOneWidget);

      await tester.tap(find.byTooltip('Previous week'));
      await tester.pumpAndSettle();
      expect(find.text('7 - 13 December'), findsOneWidget);
      expect(find.text('AI text of the week.'), findsNothing);
    });
  });

  group('medicine from a photo', () {
    Future<List<String>> start(WidgetTester tester, FakeApiClient api) async {
      final added = <String>[];
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: MedicinePhotoButton(
            api: api,
            onAdd: added.addAll,
            pickPhoto: (ImageSource source) async => Uint8List(3),
          ),
        ),
      ));
      await tester.tap(find.byKey(const Key('medicinePhotoButton')));
      await tester.pumpAndSettle();
      return added;
    }

    testWidgets('the user confirms; a similar name is not ticked',
        (tester) async {
      SharedPreferences.setMockInitialValues(_saved(ai: true));
      final added = await start(
        tester,
        FakeApiClient(photoItems: const [
          PhotoMedicine(
              brand: 'Parol',
              ingredient: 'paracetamol',
              strength: '500 mg',
              drug: 'acetaminophen',
              suggestions: []),
          PhotoMedicine(
              brand: 'Nexium',
              ingredient: 'esomeprazole',
              strength: '',
              drug: null,
              suggestions: ['omeprazole']),
        ]),
      );
      await tester.tap(find.text('Take a photo'));
      await tester.pumpAndSettle();
      expect(
          find.text('On the box: Parol, paracetamol, 500 mg'), findsOneWidget);
      expect(added, isEmpty);
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(added, ['acetaminophen']);
    });

    testWidgets('without AI permission no photo is taken', (tester) async {
      await start(tester, FakeApiClient());
      await tester.tap(find.text("Don't allow"));
      await tester.pumpAndSettle();
      expect(find.text('Take a photo'), findsNothing);
      expect(find.textContaining('You can also type the name'), findsOneWidget);
    });
  });

  group('voice note', () {
    Future<void> speak(WidgetTester tester, Object? Function() answer) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SpeechInput.channel, (call) async => answer());
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SpeechInput.channel, null));
      await tester.pumpWidget(SideEffectTrackerApp(api: FakeApiClient()));
      await tester.tap(find.text('Diary'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('diaryInput')), 'Today');
      await tester.tap(find.byKey(const Key('voiceNoteButton')));
      await tester.pumpAndSettle();
    }

    testWidgets('spoken words are added to the box, not saved', (tester) async {
      await speak(tester, () => 'I feel dizzy');
      expect(find.text('Today I feel dizzy'), findsOneWidget);
      expect(await DiaryStorage().loadEntries(), isEmpty);
    });

    testWidgets('a phone without speech recognition gets a message',
        (tester) async {
      await speak(tester, () => throw PlatformException(code: 'unavailable'));
      expect(find.text('Voice input is not available on this device.'),
          findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
    });
  });
}
