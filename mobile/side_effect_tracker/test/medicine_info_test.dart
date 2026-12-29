import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/data/diary_storage.dart';
import 'package:side_effect_tracker/data/medicine_storage.dart';
import 'package:side_effect_tracker/logic/note_checker.dart';
import 'package:side_effect_tracker/models/api_models.dart';
import 'package:side_effect_tracker/models/diary_entry.dart';
import 'package:side_effect_tracker/models/medicine.dart';
import 'package:side_effect_tracker/screens/medicine_list_screen.dart';
import 'package:side_effect_tracker/widgets/live_report_view.dart';

import 'support/fake_api.dart';

ReportResponse _emptyReport({List<ReportMedicine> medicines = const []}) =>
    ReportResponse(
      note: const NoteInfo(
          text: 'x', method: 'dictionary', symptoms: [], unmatched: []),
      unknownMedicines: const [],
      results: const [],
      medicines: medicines,
    );

DateTime _day(int daysFromToday) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + daysFromToday);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Medicine', () {
    test('is sent to the backend as an object with type and dates', () {
      final course = Medicine(
        name: 'Augmentin',
        type: Medicine.setDays,
        startDate: DateTime(2026, 12, 20),
        endDate: DateTime(2026, 12, 27),
      );
      expect(course.toApi(), {
        'name': 'Augmentin',
        'type': 'set_days',
        'start_date': '2026-12-20',
        'days': 8, // 20 to 27 December, both days counted
        'end_date': '2026-12-27',
      });
      expect(const Medicine(name: 'Warfarin').toApi(),
          {'name': 'Warfarin', 'type': 'regular'});
    });

    test('is the same after saving and reading (toJson / fromJson)', () {
      final original = Medicine(
        name: 'Ibuprofen',
        type: Medicine.untilBetter,
        startDate: DateTime(2026, 12, 29),
      );
      final copy = Medicine.fromJson(original.toJson());
      expect(copy.name, 'Ibuprofen');
      expect(copy.type, Medicine.untilBetter);
      expect(copy.startDate, DateTime(2026, 12, 29));
      expect(copy.endDate, isNull);
    });

    test('the list line is empty for a regular medicine', () {
      expect(const Medicine(name: 'Warfarin').description, '');
      expect(
        Medicine(
          name: 'Augmentin',
          type: Medicine.setDays,
          startDate: DateTime(2026, 12, 20),
          endDate: DateTime(2026, 12, 27),
        ).description,
        '20 December - 27 December',
      );
      expect(
        Medicine(
                name: 'Ibuprofen',
                type: Medicine.untilBetter,
                startDate: DateTime(2026, 12, 29))
            .description,
        'Until I feel better (from 29 December)',
      );
    });

    test('a name or a Medicine can be given; the name is always found', () {
      expect(medicineName('Aspirin'), 'Aspirin');
      expect(medicineName(const Medicine(name: 'Warfarin')), 'Warfarin');
      expect(medicineForApi('Aspirin'), 'Aspirin');
    });
  });

  group('MedicineStorage', () {
    test('a list saved by an older version is read as regular medicines',
        () async {
      SharedPreferences.setMockInitialValues({
        MedicineStorage.storageKey: ['warfarin', 'aspirin'],
      });
      final all = await MedicineStorage().loadAll();
      expect([for (final m in all) m.name], ['warfarin', 'aspirin']);
      expect(all.every((m) => m.isRegular), isTrue);
    });

    test('saveAll keeps type and dates; names stay readable as before',
        () async {
      final storage = MedicineStorage();
      await storage.saveAll([
        const Medicine(name: 'Warfarin'),
        Medicine(
          name: 'Augmentin',
          type: Medicine.setDays,
          startDate: DateTime(2026, 12, 20),
          endDate: DateTime(2026, 12, 27),
        ),
      ]);
      expect(await storage.loadMedicines(), ['Warfarin', 'Augmentin']);
      final all = await MedicineStorage().loadAll();
      expect(all[1].type, Medicine.setDays);
      expect(all[1].endDate, DateTime(2026, 12, 27));
      expect(all[0].isRegular, isTrue);
    });

    test('saving names only keeps the dates of medicines that stay', () async {
      final storage = MedicineStorage();
      await storage.saveAll([
        Medicine(
          name: 'Augmentin',
          type: Medicine.setDays,
          startDate: DateTime(2026, 12, 20),
          endDate: DateTime(2026, 12, 27),
        ),
        const Medicine(name: 'Aspirin'),
      ]);
      // "Add to my list" in the report saves names only.
      await storage.saveMedicines(['augmentin', 'Nurofen']);
      final all = await storage.loadAll();
      expect([for (final m in all) m.name], ['augmentin', 'Nurofen']);
      expect(all[0].type, Medicine.setDays); // found by the normalised name
      expect(all[1].isRegular, isTrue);
    });

    test('a broken details value does not break the list', () async {
      SharedPreferences.setMockInitialValues({
        MedicineStorage.storageKey: ['warfarin'],
        MedicineStorage.detailsKey: 'not json',
      });
      final all = await MedicineStorage().loadAll();
      expect(all.single.name, 'warfarin');
      expect(all.single.isRegular, isTrue);
    });
  });

  group('ApiClient.report', () {
    test('sends Medicine objects as objects and names as names', () async {
      late Map<String, dynamic> sent;
      final client = MockClient((request) async {
        sent = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'note': {
              'text': 'x',
              'method': 'dictionary',
              'symptoms': [],
              'unmatched': [],
            },
            'unknown_medicines': [],
            'results': [],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      final api = ApiClient(client: client, baseUrl: 'http://test');
      await api.report(
        medicines: [
          'Aspirin',
          Medicine(
            name: 'Augmentin',
            type: Medicine.setDays,
            startDate: DateTime(2026, 12, 20),
            endDate: DateTime(2026, 12, 27),
          ),
        ],
        note: 'I feel dizzy',
      );
      expect(sent['medicines'], [
        'Aspirin',
        {
          'name': 'Augmentin',
          'type': 'set_days',
          'start_date': '2026-12-20',
          'days': 8,
          'end_date': '2026-12-27',
        },
      ]);
    });
  });

  group('recordFor', () {
    final entry = DiaryEntry(text: 'I feel dizzy', createdAt: DateTime(2026, 12, 29));

    test('keeps type and end date of the medicines the app knows', () {
      final record = recordFor(
        entry,
        [
          Medicine(
            name: 'Augmentin',
            type: Medicine.setDays,
            startDate: DateTime(2026, 12, 20),
            endDate: DateTime(2026, 12, 27),
          ),
          const Medicine(name: 'Warfarin'),
        ],
        _emptyReport(),
      );
      expect(record.medicines, ['Augmentin', 'Warfarin']);
      expect(record.medicineInfo[0].isShortTerm, isTrue);
      expect(record.medicineInfo[0].endDate, DateTime(2026, 12, 27));
      expect(record.medicineInfo[1].isRegular, isTrue);
    });

    test('plain names still use the type the backend sent back', () {
      final record = recordFor(
        entry,
        ['Warfarin'],
        _emptyReport(medicines: const [
          ReportMedicine(name: 'Warfarin', type: 'regular'),
        ]),
      );
      expect(record.medicines, ['Warfarin']);
      expect(record.medicineInfo.single.isRegular, isTrue);
    });
  });

  group('Medicine screen: How long will you take it?', () {
    final input = find.byKey(const Key('medicineInput'));
    final addButton = find.byKey(const Key('addMedicineButton'));

    testWidgets('a medicine is long term unless the user says otherwise',
        (tester) async {
      await tester.pumpWidget(
          MaterialApp(home: MedicineListScreen(api: FakeApiClient())));
      await tester.pumpAndSettle();

      expect(find.text('How long will you take it?'), findsOneWidget);
      await tester.enterText(input, 'Warfarin');
      await tester.tap(addButton);
      await tester.pumpAndSettle();

      final saved = await MedicineStorage().loadAll();
      expect(saved.single.name, 'Warfarin');
      expect(saved.single.isRegular, isTrue);
      expect(saved.single.startDate, isNull);
    });

    testWidgets('"A few days" saves the first and the last day',
        (tester) async {
      await tester.pumpWidget(
          MaterialApp(home: MedicineListScreen(api: FakeApiClient())));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('medicineType_set_days')));
      await tester.pump();
      expect(find.byKey(const Key('medicineStartDate')), findsOneWidget);
      expect(find.byKey(const Key('medicineEndDate')), findsOneWidget);

      // Choose the last day: the date picker opens on the default (7 days from today).
      await tester.tap(find.byKey(const Key('medicineEndDate')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      await tester.enterText(input, 'Augmentin');
      await tester.tap(addButton);
      await tester.pumpAndSettle();

      final saved = (await MedicineStorage().loadAll()).single;
      expect(saved.name, 'Augmentin');
      expect(saved.type, Medicine.setDays);
      expect(saved.startDate, _day(0));
      expect(saved.endDate, _day(7));
      // The list shows the short course; the choice is back to "Long term".
      expect(find.text(saved.description), findsOneWidget);
      final longTerm = tester.widget<ChoiceChip>(
          find.byKey(const Key('medicineType_regular')));
      expect(longTerm.selected, isTrue);
    });

    testWidgets('"Until I feel better" saves only the first day',
        (tester) async {
      await tester.pumpWidget(
          MaterialApp(home: MedicineListScreen(api: FakeApiClient())));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('medicineType_until_better')));
      await tester.pump();
      expect(find.byKey(const Key('medicineEndDate')), findsNothing);

      await tester.enterText(input, 'Ibuprofen');
      await tester.tap(addButton);
      await tester.pumpAndSettle();

      final saved = (await MedicineStorage().loadAll()).single;
      expect(saved.type, Medicine.untilBetter);
      expect(saved.startDate, _day(0));
      expect(saved.endDate, isNull);
    });

    testWidgets('saved dates are shown again when the screen opens',
        (tester) async {
      await MedicineStorage().saveAll([
        Medicine(
          name: 'Augmentin',
          type: Medicine.setDays,
          startDate: DateTime(2026, 12, 20),
          endDate: DateTime(2026, 12, 27),
        ),
      ]);
      await tester.pumpWidget(
          MaterialApp(home: MedicineListScreen(api: FakeApiClient())));
      await tester.pumpAndSettle();
      expect(find.text('20 December - 27 December'), findsOneWidget);
    });

    testWidgets('deleting a medicine removes its dates too', (tester) async {
      await MedicineStorage().saveAll([
        Medicine(
            name: 'Augmentin',
            type: Medicine.untilBetter,
            startDate: DateTime(2026, 12, 20)),
      ]);
      await tester.pumpWidget(
          MaterialApp(home: MedicineListScreen(api: FakeApiClient())));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Delete Augmentin'));
      await tester.pumpAndSettle();
      expect(await MedicineStorage().loadAll(), isEmpty);
    });
  });

  testWidgets('the live report sends the medicines with their type and dates',
      (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await MedicineStorage().saveAll([
      Medicine(
        name: 'Augmentin',
        type: Medicine.setDays,
        startDate: DateTime(2026, 12, 20),
        endDate: DateTime(2026, 12, 27),
      ),
    ]);
    await DiaryStorage().saveEntries(
        [DiaryEntry(text: 'I feel dizzy', createdAt: DateTime(2026, 12, 29))]);

    final api = FakeApiClient(reportResponse: _emptyReport());
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(child: LiveReportView(api: api)),
      ),
    ));
    await tester.tap(find.byKey(const Key('checkNoteButton')));
    await tester.pumpAndSettle();

    final sent = api.medicinesSeen.single.single as Medicine;
    expect(sent.name, 'Augmentin');
    expect(sent.type, Medicine.setDays);
    expect(sent.endDate, DateTime(2026, 12, 27));
  });
}
