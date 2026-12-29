import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/data/medicine_storage.dart';
import 'package:side_effect_tracker/logic/document_builder.dart';
import 'package:side_effect_tracker/logic/pdf_share.dart';
import 'package:side_effect_tracker/logic/user_profile.dart';
import 'package:side_effect_tracker/models/medicine.dart';
import 'package:side_effect_tracker/models/safety_models.dart';
import 'package:side_effect_tracker/screens/profile_screen.dart';
import 'package:side_effect_tracker/screens/reports_screen.dart';
import 'package:side_effect_tracker/screens/safety_screen.dart';

/// Fake backend: remembers what the app sent to /safety and /report/pdf.
class _Api extends ApiClient {
  _Api({this.answer});

  final SafetyReport? answer;
  bool? sentPregnant;
  bool? sentBreastfeeding;
  Map<String, dynamic>? doctorBody;

  @override
  Future<SafetyReport> safety({
    required List<String> medicines,
    List<String> allergies = const [],
    List<String> conditions = const [],
    bool pregnant = false,
    bool breastfeeding = false,
  }) async {
    sentPregnant = pregnant;
    sentBreastfeeding = breastfeeding;
    return answer!;
  }

  @override
  Future<Uint8List> doctorReportPdf(Map<String, dynamic> body) async {
    doctorBody = body;
    return Uint8List.fromList([37, 80, 68, 70]);
  }
}

class _NoShare implements PdfShare {
  @override
  Future<void> show(Uint8List pdf, String fileName) async {}
}

// The same shape as the example in backend/README.md.
final Map<String, dynamic> _pregnancyAnswer = {
  'pregnancy': {'pregnant': true, 'breastfeeding': false},
  'pregnancy_alerts': [
    {
      'status': 'pregnant',
      'drug': 'warfarin',
      'severity': 'contraindicated',
      'message': 'The warfarin label says not to use it during pregnancy.',
      'evidence': ['Warfarin can cause fetal harm.'],
    },
    {
      'status': 'breastfeeding',
      'drug': 'aspirin',
      'severity': 'info',
      'message': 'The label has advice: ask your doctor.',
      'evidence': <String>[],
    },
  ],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    appProfile.resetInMemory();
    pdfShare = _NoShare();
  });
  tearDown(() => pdfShare = PrintingPdfShare());

  group('Profile: pregnancy and breastfeeding', () {
    test('are saved, read again and cleared', () async {
      await appProfile.save(
          name: 'Arif', ageGroup: '', allergies: '', pregnant: true);
      expect(appProfile.pregnant, isTrue);
      expect(appProfile.breastfeeding, isFalse);

      // An older caller that does not know the fields keeps them.
      await appProfile.save(name: 'Arif', ageGroup: '', allergies: '');
      expect(appProfile.pregnant, isTrue);

      appProfile.resetInMemory();
      expect(appProfile.pregnant, isFalse);
      await appProfile.load(); // from the phone
      expect(appProfile.pregnant, isTrue);
    });

    testWidgets('the Profile screen has a switch for each', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('profilePregnant')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('profileBreastfeeding')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('saveProfileButton')));
      await tester.pumpAndSettle();

      expect(appProfile.pregnant, isTrue);
      expect(appProfile.breastfeeding, isTrue);
    });
  });

  group('Safety check: pregnancy', () {
    test('PregnancyAlert is read from the backend answer', () {
      final report = SafetyReport.fromJson(_pregnancyAnswer);
      expect(report.pregnancyAlerts.length, 2);
      expect(report.pregnancyAlerts.first.drug, 'warfarin');
      expect(report.pregnancyAlerts.first.severity, 'contraindicated');
      expect(report.pregnancyAlerts.first.evidence.single, contains('fetal'));
      expect(report.isEmpty, isFalse); // A pregnancy warning alone is a warning.
    });

    testWidgets('the check sends the flags and shows the warnings',
        (tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        MedicineStorage.storageKey: ['warfarin', 'aspirin'],
      });
      await appProfile.save(
          name: 'Arif',
          ageGroup: '',
          allergies: '',
          pregnant: true,
          breastfeeding: true);
      final api = _Api(answer: SafetyReport.fromJson(_pregnancyAnswer));
      await tester.pumpWidget(MaterialApp(home: SafetyScreen(api: api)));
      await tester.pumpAndSettle();
      expect(find.textContaining('Pregnancy: pregnant, breastfeeding'),
          findsOneWidget);

      await tester.tap(find.byKey(const Key('runSafetyButton')));
      await tester.pumpAndSettle();

      expect(api.sentPregnant, isTrue);
      expect(api.sentBreastfeeding, isTrue);
      expect(find.text('Pregnancy and breastfeeding'), findsOneWidget);
      expect(find.text('warfarin: pregnancy'), findsOneWidget);
      expect(find.text('aspirin: breastfeeding'), findsOneWidget);
      expect(find.text('Do not use together'), findsOneWidget);
      expect(find.text('Ask your doctor'), findsOneWidget);
      expect(find.textContaining('not to use it during pregnancy'),
          findsOneWidget);
    });
  });

  group('Doctor PDF', () {
    test('the body has the pregnancy flags, medicines with dates and include',
        () async {
      await appProfile.save(
        name: 'Arif',
        ageGroup: '',
        allergies: '',
        bloodType: 'A Rh+',
        pregnant: true,
      );
      final body = doctorReportBody(
        profile: appProfile,
        medicines: [
          'aspirin',
          Medicine(
            name: 'Augmentin',
            type: Medicine.setDays,
            startDate: DateTime(2026, 12, 10),
            endDate: DateTime(2026, 12, 16),
          ),
        ],
        entries: const [],
        records: const [],
        parts: const ReportParts(safety: false, diaryNotes: false),
      );
      final patient = body['patient'] as Map;
      expect(patient['pregnant'], isTrue);
      expect(patient['breastfeeding'], isFalse);
      expect(patient['blood_type'], 'A Rh+');
      expect(body['medicines'], [
        'aspirin',
        {
          'name': 'Augmentin',
          'type': 'set_days',
          'start_date': '2026-12-10',
          'days': 7,
          'end_date': '2026-12-16',
        },
      ]);
      expect(body['include'], {
        'patient': true,
        'medicines': true,
        'side_effects': true,
        'safety': false,
        'diary': true,
        'diary_notes': false,
      });
    });

    testWidgets('the chips decide what goes into the PDF', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        MedicineStorage.storageKey: ['warfarin'],
      });
      final api = _Api();
      await tester.pumpWidget(MaterialApp(home: ReportsScreen(api: api)));
      await tester.pumpAndSettle();

      expect(find.text('What goes into the report?'), findsOneWidget);
      // Leaving the diary out also switches "Note texts" off.
      await tester.tap(find.byKey(const Key('part_safety')));
      await tester.pump(); // A tap does not draw a frame by itself.
      await tester.tap(find.byKey(const Key('part_diary')));
      await tester.pump();
      final noteTexts =
          tester.widget<FilterChip>(find.byKey(const Key('part_diary_notes')));
      expect(noteTexts.onSelected, isNull);

      await tester.tap(find.byKey(const Key('doctorPdfButton')));
      await tester.pumpAndSettle();

      final include = api.doctorBody?['include'] as Map;
      expect(include['safety'], isFalse);
      expect(include['diary'], isFalse);
      expect(include['patient'], isTrue);
      expect(include['medicines'], isTrue);
    });
  });
}
