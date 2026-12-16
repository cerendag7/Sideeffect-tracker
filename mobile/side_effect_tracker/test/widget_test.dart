import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:side_effect_tracker/app.dart';
import 'package:side_effect_tracker/screens/medicine_list_screen.dart';

import 'support/fake_api.dart';

void main() {
  // Diary ekranı açılışta cihaz deposunu okur; testte sahte (boş) depo kullan.
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final input = find.byKey(const Key('medicineInput'));
  final addButton = find.byKey(const Key('addMedicineButton'));
  // Sadece ilaç ekranındaki satırları say (diğer sekmeler gizli ama ağaçta).
  final medicineRows = find.descendant(
    of: find.byType(MedicineListScreen),
    matching: find.byType(ListTile),
  );

  testWidgets('Medicine list: add, block duplicate, delete', (tester) async {
    await tester.pumpWidget(SideEffectTrackerApp(api: FakeApiClient()));
    // Açılışta kayıtlı ilaçlar okunur; bitmesini bekle.
    await tester.pumpAndSettle();

    // Boş ad engellenir.
    await tester.tap(addButton);
    await tester.pump();
    expect(find.text('Please enter a medicine name.'), findsOneWidget);

    // Ekleme (backend'e sorulur, bitmesini bekle).
    await tester.enterText(input, 'Aspirin');
    await tester.tap(addButton);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Aspirin'), findsOneWidget);

    // Farklı yazımla tekrar ekleme engellenir.
    await tester.enterText(input, 'aspirin');
    await tester.tap(addButton);
    await tester.pumpAndSettle();
    expect(find.text('This medicine is already in the list.'), findsOneWidget);
    expect(medicineRows, findsOneWidget);

    // Silme.
    await tester.tap(find.byTooltip('Delete Aspirin'));
    await tester.pump();
    expect(medicineRows, findsNothing);
  });

  testWidgets('Medicine list: a typo is corrected with the backend name',
      (tester) async {
    final api = FakeApiClient(corrections: {'aspirn': 'aspirin'});
    await tester.pumpWidget(SideEffectTrackerApp(api: api));
    await tester.pumpAndSettle();

    await tester.enterText(input, 'Aspirn');
    await tester.tap(addButton);
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ListTile, 'aspirin'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Aspirn'), findsNothing);
  });

  testWidgets('Medicine list: unknown drug is not added, suggestions shown',
      (tester) async {
    final api = FakeApiClient(unknown: {'insulin'});
    await tester.pumpWidget(SideEffectTrackerApp(api: api));
    await tester.pumpAndSettle();

    await tester.enterText(input, 'insulin');
    await tester.tap(addButton);
    await tester.pumpAndSettle();

    expect(find.text('Not found in the drug database.'), findsOneWidget);
    expect(medicineRows, findsNothing);

    // Öneriye dokun -> o ad eklenir.
    await tester.tap(find.widgetWithText(ActionChip, 'insulin aspart'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'insulin aspart'), findsOneWidget);
  });

  testWidgets('Medicine list: works when the server is not reachable',
      (tester) async {
    await tester.pumpWidget(
        SideEffectTrackerApp(api: FakeApiClient(offline: true)));
    await tester.pumpAndSettle();

    await tester.enterText(input, 'Aspirin');
    await tester.tap(addButton);
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ListTile, 'Aspirin'), findsOneWidget);
    expect(find.textContaining('Server not reachable'), findsOneWidget);
  });
}
