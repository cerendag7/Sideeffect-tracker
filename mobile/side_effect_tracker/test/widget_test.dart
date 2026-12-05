import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:side_effect_tracker/app.dart';
import 'package:side_effect_tracker/screens/medicine_list_screen.dart';

void main() {
  // Diary ekranı açılışta cihaz deposunu okur; testte sahte (boş) depo kullan.
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Medicine list: add, block duplicate, delete', (tester) async {
    await tester.pumpWidget(const SideEffectTrackerApp());
    // Açılışta kayıtlı ilaçlar okunur; bitmesini bekle.
    await tester.pumpAndSettle();

    final input = find.byKey(const Key('medicineInput'));
    final addButton = find.byKey(const Key('addMedicineButton'));
    // Sadece ilaç ekranındaki satırları say (diğer sekmeler gizli ama ağaçta).
    final medicineRows = find.descendant(
      of: find.byType(MedicineListScreen),
      matching: find.byType(ListTile),
    );

    // Boş ad engellenir.
    await tester.tap(addButton);
    await tester.pump();
    expect(find.text('Please enter a medicine name.'), findsOneWidget);

    // Ekleme.
    await tester.enterText(input, 'Aspirin');
    await tester.tap(addButton);
    await tester.pump();
    expect(find.widgetWithText(ListTile, 'Aspirin'), findsOneWidget);

    // Farklı yazımla tekrar ekleme engellenir.
    await tester.enterText(input, 'aspirin');
    await tester.tap(addButton);
    await tester.pump();
    expect(find.text('This medicine is already in the list.'), findsOneWidget);
    expect(medicineRows, findsOneWidget);

    // Silme.
    await tester.tap(find.byTooltip('Delete Aspirin'));
    await tester.pump();
    expect(medicineRows, findsNothing);
  });
}
