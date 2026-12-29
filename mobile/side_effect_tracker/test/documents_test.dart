import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/data/check_history_storage.dart';
import 'package:side_effect_tracker/data/diary_storage.dart';
import 'package:side_effect_tracker/data/medicine_storage.dart';
import 'package:side_effect_tracker/data/stock_storage.dart';
import 'package:side_effect_tracker/logic/alert_rules.dart';
import 'package:side_effect_tracker/logic/document_builder.dart';
import 'package:side_effect_tracker/logic/pdf_share.dart';
import 'package:side_effect_tracker/logic/user_profile.dart';
import 'package:side_effect_tracker/models/api_models.dart';
import 'package:side_effect_tracker/models/check_record.dart';
import 'package:side_effect_tracker/models/diary_entry.dart';
import 'package:side_effect_tracker/models/stock_models.dart';
import 'package:side_effect_tracker/screens/reports_screen.dart';
import 'package:side_effect_tracker/screens/stock_screen.dart';

/// Fake backend: remembers the bodies it got and returns fixed answers.
class _DocsApi extends ApiClient {
  Map<String, dynamic>? doctorBody;
  Map<String, dynamic>? cardBody;
  List<StockItemInput>? stockItems;
  bool offline = false;

  @override
  Future<Uint8List> doctorReportPdf(Map<String, dynamic> body) async {
    if (offline) throw const ApiException('Cannot reach the server.');
    doctorBody = body;
    return Uint8List.fromList([37, 80, 68, 70]); // "%PDF"
  }

  @override
  Future<Uint8List> emergencyCardPdf(Map<String, dynamic> body) async {
    cardBody = body;
    return Uint8List.fromList([37, 80, 68, 70]);
  }

  @override
  Future<List<StockResult>> stock(List<StockItemInput> items) async {
    stockItems = items;
    return [
      StockResult.fromJson({
        'medicine': items.first.medicine,
        'days_left': 3,
        'runs_out_on': '2026-12-24',
        'refill_soon': true,
        'warnings': ['Only 3 day(s) left: buy more soon.'],
      }),
    ];
  }
}

class _FakePdfShare implements PdfShare {
  final List<String> shown = [];

  @override
  Future<void> show(Uint8List pdf, String fileName) async => shown.add(fileName);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakePdfShare share;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    share = _FakePdfShare();
    pdfShare = share;
    appProfile.resetInMemory();
    await appProfile.save(
      name: 'Arif',
      ageGroup: '18-40',
      allergies: 'penicillin',
      conditions: 'asthma',
      bloodType: 'A Rh+',
      contactName: 'Ayse',
      contactPhone: '0532 000 00 00',
    );
  });

  tearDown(() => pdfShare = PrintingPdfShare());

  group('Request bodies', () {
    final day1 = DateTime(2026, 12, 10, 9);
    final day2 = DateTime(2026, 12, 12, 21);
    final entries = [
      DiaryEntry(text: 'old note', createdAt: day1),
      DiaryEntry(text: 'gums bleed', createdAt: day2),
    ];
    final records = [
      CheckRecord(
        noteCreatedAt: day2,
        medicines: const ['warfarin'],
        symptoms: const [
          CheckedSymptom(name: 'Gingival bleeding', level: AlertLevel.warning),
        ],
      ),
    ];

    test('Doctor report: newest note first, with the symptoms found', () {
      final body = doctorReportBody(
        profile: appProfile,
        medicines: const ['warfarin'],
        entries: entries,
        records: records,
      );
      expect((body['patient'] as Map)['name'], 'Arif');
      expect((body['patient'] as Map)['allergies'], ['penicillin']);
      expect(body['medicines'], ['warfarin']);
      final list = body['entries'] as List;
      expect(list.first['date'], '2026-12-12');
      expect(list.first['symptoms'], ['Gingival bleeding']);
      expect(list.last['symptoms'], isEmpty); // Never checked.
    });

    test('Doctor report: at most 30 notes', () {
      final many = [
        for (var i = 0; i < 40; i++)
          DiaryEntry(text: 'n$i', createdAt: DateTime(2026, 1, 1).add(Duration(days: i))),
      ];
      expect(doctorEntries(many, const []).length, 30);
    });

    test('Emergency card: profile data and a filled-in name when empty', () async {
      final body = emergencyCardBody(profile: appProfile, medicines: const ['warfarin']);
      expect(body['name'], 'Arif');
      expect(body['blood_type'], 'A Rh+');
      expect((body['emergency_contacts'] as List).single['phone'], '0532 000 00 00');
      expect(body['pregnant'], isFalse);
      expect(body['breastfeeding'], isFalse);

      // Pregnancy and breastfeeding from the profile go on the card.
      await appProfile.save(
          name: 'Arif',
          ageGroup: '',
          allergies: '',
          pregnant: true,
          breastfeeding: true);
      final mother = emergencyCardBody(profile: appProfile, medicines: const []);
      expect(mother['pregnant'], isTrue);
      expect(mother['breastfeeding'], isTrue);

      appProfile.resetInMemory();
      final empty = emergencyCardBody(profile: appProfile, medicines: const []);
      expect(empty['name'], 'Name not given');
      expect(empty.containsKey('blood_type'), isFalse);
      expect(empty['emergency_contacts'], isEmpty);
    });
  });

  test('Stock models', () {
    final item = StockItemInput(
      medicine: 'Parol',
      pillsLeft: 10,
      dailyDose: 3,
      expiry: DateTime(2027, 1, 31),
    );
    expect(item.toJson(), {
      'medicine': 'Parol',
      'pills_left': 10.0,
      'daily_dose': 3.0,
      'expiry': '2027-01-31',
    });
    final result = StockResult.fromJson({
      'medicine': 'Parol',
      'days_left': 3,
      'refill_soon': true,
      'warnings': ['x'],
    });
    expect(result.needsAttention, isTrue);
    expect(result.daysLeft, 3);
  });

  test('Stock numbers are saved per medicine', () async {
    final storage = StockStorage();
    await storage.save('Parol', const StockEntry(pillsLeft: 10, dailyDose: 3));
    final entry = await storage.entryFor('parol'); // Case does not matter.
    expect(entry?.pillsLeft, 10);
    expect(entry?.dailyDose, 3);
  });

  testWidgets('Reports: the doctor PDF is made and opened', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      MedicineStorage.storageKey: ['warfarin'],
    });
    final api = _DocsApi();
    await tester.pumpWidget(MaterialApp(home: ReportsScreen(api: api)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('doctorPdfButton')));
    await tester.pumpAndSettle();

    // Saved medicines go as objects with their type (a plain name is a regular one).
    expect(api.doctorBody?['medicines'], [
      {'name': 'warfarin', 'type': 'regular'},
    ]);
    expect(share.shown, ['sidetrace-doctor-report.pdf']);
  });

  testWidgets('Reports: no medicines, no doctor PDF', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final api = _DocsApi();
    await tester.pumpWidget(MaterialApp(home: ReportsScreen(api: api)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('doctorPdfButton')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Add at least one medicine'), findsOneWidget);
    expect(api.doctorBody, isNull);
    expect(share.shown, isEmpty);
  });

  testWidgets('Reports: a server error is shown', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      MedicineStorage.storageKey: ['warfarin'],
    });
    final api = _DocsApi()..offline = true;
    await tester.pumpWidget(MaterialApp(home: ReportsScreen(api: api)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('doctorPdfButton')));
    await tester.pumpAndSettle();

    expect(find.text('Cannot reach the server.'), findsOneWidget);
    expect(share.shown, isEmpty);
  });

  testWidgets('Reports: the emergency card is made and opened', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final api = _DocsApi();
    await tester.pumpWidget(MaterialApp(home: ReportsScreen(api: api)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('cardPdfButton')));
    await tester.pumpAndSettle();

    expect(api.cardBody?['name'], 'Arif');
    expect(share.shown, ['sidetrace-emergency-card.pdf']);
  });

  testWidgets('Stock: numbers are sent, saved, and the answer is shown',
      (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      MedicineStorage.storageKey: ['Parol'],
    });
    final api = _DocsApi();
    await tester.pumpWidget(MaterialApp(home: StockScreen(api: api)));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('stockPills0')), '10');
    await tester.enterText(find.byKey(const Key('stockDaily0')), '3');
    await tester.tap(find.byKey(const Key('checkStockButton')));
    await tester.pumpAndSettle();

    expect(api.stockItems?.single.pillsLeft, 10);
    expect(api.stockItems?.single.dailyDose, 3);
    expect(find.textContaining('3 days left'), findsOneWidget);
    expect(find.text('Only 3 day(s) left: buy more soon.'), findsOneWidget);
    expect((await StockStorage().entryFor('Parol'))?.pillsLeft, 10);
  });

  testWidgets('Stock: nothing typed gives a hint, no request', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      MedicineStorage.storageKey: ['Parol'],
    });
    final api = _DocsApi();
    await tester.pumpWidget(MaterialApp(home: StockScreen(api: api)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('checkStockButton')));
    await tester.pumpAndSettle();

    expect(find.textContaining('at least one medicine'), findsOneWidget);
    expect(api.stockItems, isNull);
  });

  testWidgets('Stock: an empty medicine list shows the empty screen',
      (tester) async {
    await tester.pumpWidget(MaterialApp(home: StockScreen(api: _DocsApi())));
    await tester.pumpAndSettle();
    expect(find.text('No medicines yet'), findsOneWidget);
  });

  // Silences "unused import" for storages used by other tests in this file.
  test('Storages exist', () {
    expect(DiaryStorage.storageKey, isNotEmpty);
    expect(CheckHistoryStorage.storageKey, isNotEmpty);
  });
}
