import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/data/medicine_storage.dart';
import 'package:side_effect_tracker/logic/user_profile.dart';
import 'package:side_effect_tracker/models/api_models.dart';
import 'package:side_effect_tracker/models/safety_models.dart';
import 'package:side_effect_tracker/screens/safety_screen.dart';

/// Fake backend for the Safety screen: remembers what was sent and gives a fixed answer.
class _SafetyApi extends ApiClient {
  _SafetyApi({this.answer, this.offline = false});

  final SafetyReport? answer;
  final bool offline;
  List<String>? sentMedicines;
  List<String>? sentAllergies;
  List<String>? sentConditions;
  bool? sentPregnant;
  bool? sentBreastfeeding;

  @override
  Future<SafetyReport> safety({
    required List<String> medicines,
    List<String> allergies = const [],
    List<String> conditions = const [],
    bool pregnant = false,
    bool breastfeeding = false,
  }) async {
    sentMedicines = medicines;
    sentAllergies = allergies;
    sentConditions = conditions;
    sentPregnant = pregnant;
    sentBreastfeeding = breastfeeding;
    if (offline) throw const ApiException('Cannot reach the server.');
    return answer!;
  }
}

// The same shape as the example in backend/README.md.
final Map<String, dynamic> _fullAnswer = {
  'medicines': [],
  'unknown_medicines': [
    {'query': 'xyz', 'suggestions': []}
  ],
  'interactions': [
    {
      'drugs': ['aspirin', 'warfarin'],
      'severity': 'contraindicated',
      'evidence': [
        {'label_of': 'warfarin', 'section': 'drug_interactions', 'text': 'Antiplatelet agents raise bleeding risk.'}
      ],
    }
  ],
  'doubles': [
    {'type': 'same_class', 'name': 'NSAIDs', 'drugs': ['ibuprofen', 'naproxen']}
  ],
  'allergy_alerts': [
    {'allergy': 'penicillin', 'drug': 'amoxicillin', 'type': 'same_group', 'message': 'amoxicillin belongs to the penicillins.'}
  ],
  'condition_alerts': [
    {'condition': 'pregnant', 'drug': 'warfarin', 'severity': 'boxed_warning', 'evidence': ['Can cause fetal harm.']}
  ],
  'unrecognized': {'allergies': ['moon dust'], 'conditions': []},
  'disclaimer': 'Based on US drug labels.',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> start(WidgetTester tester, _SafetyApi api,
      {List<String> medicines = const ['aspirin', 'warfarin']}) async {
    SharedPreferences.setMockInitialValues({
      if (medicines.isNotEmpty) MedicineStorage.storageKey: medicines,
    });
    appProfile.resetInMemory();
    await appProfile.save(
      name: 'Arif',
      ageGroup: '18-40',
      allergies: 'penicillin',
      conditions: 'asthma, pregnant',
    );
    // A tall screen: the list builds all warnings (a ListView only builds what is visible).
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: SafetyScreen(api: api)));
    await tester.pumpAndSettle();
  }

  test('SafetyReport reads the backend answer', () {
    final report = SafetyReport.fromJson(_fullAnswer);
    expect(report.interactions.single.drugs, ['aspirin', 'warfarin']);
    expect(report.interactions.single.evidence.single, contains('bleeding'));
    expect(report.doubles.single.name, 'NSAIDs');
    expect(report.allergyAlerts.single.drug, 'amoxicillin');
    expect(report.conditionAlerts.single.severity, 'boxed_warning');
    expect(report.unknownMedicines, ['xyz']);
    expect(report.unrecognizedAllergies, ['moon dust']);
    expect(report.isEmpty, isFalse);
  });

  test('SafetyReport copes with an almost empty answer', () {
    final report = SafetyReport.fromJson(const {});
    expect(report.isEmpty, isTrue);
    expect(report.disclaimer, '');
  });

  test('Severity words', () {
    expect(severityLabel('contraindicated'), 'Do not use together');
    expect(isSevere('boxed_warning'), isTrue);
    expect(isSevere('interaction'), isFalse);
  });

  testWidgets('The check sends medicines, allergies and conditions and shows the warnings',
      (tester) async {
    final api = _SafetyApi(answer: SafetyReport.fromJson(_fullAnswer));
    await start(tester, api);

    await tester.tap(find.byKey(const Key('runSafetyButton')));
    await tester.pumpAndSettle();

    expect(api.sentMedicines, ['aspirin', 'warfarin']);
    expect(api.sentAllergies, ['penicillin']);
    expect(api.sentConditions, ['asthma', 'pregnant']);

    expect(find.text('aspirin + warfarin'), findsOneWidget);
    expect(find.text('Do not use together'), findsWidgets);
    expect(find.text('ibuprofen + naproxen'), findsOneWidget);
    expect(find.textContaining('Same group: NSAIDs'), findsOneWidget);
    expect(find.text('amoxicillin (your allergy: penicillin)'), findsOneWidget);
    expect(find.text('warfarin and pregnant'), findsOneWidget);
    expect(find.text('Serious warning'), findsOneWidget);
    expect(find.textContaining('Not recognised: xyz'), findsOneWidget);
    expect(find.textContaining('moon dust'), findsOneWidget);
  });

  testWidgets('Without any warning the screen says it is not proof of safety',
      (tester) async {
    final api = _SafetyApi(answer: SafetyReport.fromJson(const {}));
    await start(tester, api);

    await tester.tap(find.byKey(const Key('runSafetyButton')));
    await tester.pumpAndSettle();

    expect(find.textContaining('does NOT prove'), findsOneWidget);
  });

  testWidgets('A server error is shown as text', (tester) async {
    final api = _SafetyApi(offline: true);
    await start(tester, api);

    await tester.tap(find.byKey(const Key('runSafetyButton')));
    await tester.pumpAndSettle();

    expect(find.text('Cannot reach the server.'), findsOneWidget);
  });

  testWidgets('Without medicines the button is off', (tester) async {
    final api = _SafetyApi(answer: SafetyReport.fromJson(const {}));
    await start(tester, api, medicines: const []);

    final button = tester.widget<FilledButton>(
        find.byKey(const Key('runSafetyButton')));
    expect(button.onPressed, isNull);
    expect(find.textContaining('add them in the Medicines tab'), findsOneWidget);
  });
}
