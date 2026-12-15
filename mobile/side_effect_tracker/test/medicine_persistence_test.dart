import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:side_effect_tracker/app.dart';
import 'package:side_effect_tracker/data/medicine_storage.dart';
import 'package:side_effect_tracker/screens/medicine_list_screen.dart';

import 'support/fake_api.dart';

void main() {
  test('MedicineStorage saves and loads the list', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = MedicineStorage();

    expect(await storage.loadMedicines(), isEmpty);
    await storage.saveMedicines(['Aspirin', 'Ibuprofen']);
    expect(await storage.loadMedicines(), ['Aspirin', 'Ibuprofen']);
  });

  testWidgets('Saved medicines come back when the app starts again',
      (tester) async {
    // "Önceki oturumda" kaydedilmiş ilaçlar varmış gibi başlat.
    SharedPreferences.setMockInitialValues({
      MedicineStorage.storageKey: ['Aspirin', 'Ibuprofen'],
    });

    await tester.pumpWidget(SideEffectTrackerApp(api: FakeApiClient()));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ListTile, 'Aspirin'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Ibuprofen'), findsOneWidget);

    // Yeni ilaç ekle -> cihaz deposuna da yazılmalı.
    await tester.enterText(
        find.byKey(const Key('medicineInput')), 'Amoxicillin');
    await tester.tap(find.byKey(const Key('addMedicineButton')));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(MedicineStorage.storageKey),
        ['Aspirin', 'Ibuprofen', 'Amoxicillin']);

    // Sil -> cihaz deposundan da silinmeli.
    await tester.tap(find.byTooltip('Delete Aspirin'));
    await tester.pumpAndSettle();
    expect(prefs.getStringList(MedicineStorage.storageKey),
        ['Ibuprofen', 'Amoxicillin']);

    final rows = find.descendant(
      of: find.byType(MedicineListScreen),
      matching: find.byType(ListTile),
    );
    expect(rows, findsNWidgets(2));
  });
}
