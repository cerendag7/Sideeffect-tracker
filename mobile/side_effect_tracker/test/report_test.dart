import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:side_effect_tracker/app.dart';
import 'package:side_effect_tracker/logic/alert_rules.dart';
import 'package:side_effect_tracker/models/side_effect.dart';

void main() {
  group('alertFor', () {
    test('red-flag symptoms are always urgent, whatever the frequency', () {
      for (final symptom in redFlagSymptoms) {
        for (final frequency in [Frequency.common, Frequency.rare, null]) {
          expect(
            alertFor(symptom: symptom, frequency: frequency).level,
            AlertLevel.urgent,
          );
        }
      }
    });

    test('red-flag check ignores case and spaces', () {
      expect(isRedFlag('  chest PAIN '), isTrue);
      expect(isRedFlag('Headache'), isFalse);
    });

    test('backend (MedDRA) red-flag names are urgent too', () {
      for (final symptom in [
        'Dyspnoea',
        'Anaphylactic reaction',
        'Hypersensitivity',
        'Angioedema',
        'dyspnoea',
      ]) {
        expect(isRedFlag(symptom), isTrue);
        expect(alertFor(symptom: symptom).level, AlertLevel.urgent);
      }
    });

    test('rare side effect gives a warning', () {
      expect(
        alertFor(symptom: 'Stomach bleeding', frequency: Frequency.rare).level,
        AlertLevel.warning,
      );
    });

    test('common side effect gives an info note', () {
      expect(
        alertFor(symptom: 'Nausea', frequency: Frequency.common).level,
        AlertLevel.info,
      );
    });

    test('unknown symptom gives an info note', () {
      final alert = alertFor(symptom: 'Hiccups');
      expect(alert.level, AlertLevel.info);
      expect(alert.title, 'Not a listed side effect');
    });

    test('boxed warning gives a serious warning, even if the effect is common',
        () {
      final alert = alertFor(
        symptom: 'Nausea',
        frequency: Frequency.common,
        boxedWarning: true,
      );
      expect(alert.level, AlertLevel.warning);
      expect(alert.title, 'Serious warning on the label');
    });

    test('red flag is checked before the boxed warning', () {
      final alert = alertFor(
        symptom: 'Dyspnoea',
        frequency: Frequency.common,
        boxedWarning: true,
      );
      expect(alert.level, AlertLevel.urgent);
    });

    test('known side effect without a frequency gives an info note', () {
      final alert = alertFor(symptom: 'Nausea', frequency: Frequency.unknown);
      expect(alert.level, AlertLevel.info);
      expect(alert.title, 'Known side effect');
    });

    test('rules table has one urgent row for red flags', () {
      final urgentRows =
          alertRulesTable.where((r) => r.level == AlertLevel.urgent);
      expect(urgentRows.length, 1);
    });
  });

  testWidgets('Report shows sample data label and scenario alerts',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const SideEffectTrackerApp());

    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();

    // Rapor ekranı gerçek raporla açılır; örnek veri ayrı bir düğmeyle açılır.
    await tester.tap(find.byKey(const Key('showSampleButton')));
    await tester.pumpAndSettle();

    // Örnek veri olduğu ekranda yazıyor.
    expect(find.textContaining('Sample data'), findsOneWidget);
    expect(find.text('Common'), findsWidgets);
    expect(find.text('Rare'), findsWidgets);

    // Başta acil uyarı yok.
    expect(find.text('Seek medical help now'), findsNothing);

    // Senaryo seç -> acil uyarı görünür.
    await tester.tap(find.widgetWithText(ChoiceChip, 'Chest pain'));
    await tester.pumpAndSettle();
    expect(find.text('Seek medical help now'), findsOneWidget);
    expect(find.textContaining('Chest pain can be serious'), findsOneWidget);

    // None -> uyarı kaybolur.
    await tester.tap(find.widgetWithText(ChoiceChip, 'None'));
    await tester.pumpAndSettle();
    expect(find.text('Seek medical help now'), findsNothing);
  });
}
