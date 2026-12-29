import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:side_effect_tracker/app.dart';
import 'package:side_effect_tracker/data/diary_storage.dart';
import 'package:side_effect_tracker/models/diary_entry.dart';
import 'package:side_effect_tracker/utils/date_format.dart';

void main() {
  test('DiaryEntry survives a JSON round trip', () {
    final entry = DiaryEntry(
      text: 'Headache after lunch',
      createdAt: DateTime(2026, 12, 5, 14, 32),
    );
    final copy = DiaryEntry.fromJson(entry.toJson());
    expect(copy.text, entry.text);
    expect(copy.createdAt, entry.createdAt);
  });

  test('formatDateTime pads day, month, hour and minute', () {
    expect(formatDateTime(DateTime(2026, 3, 7, 9, 5)), '07.03.2026 09:05');
  });

  test('DiaryStorage saves and loads entries, newest first', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = DiaryStorage();
    await storage.saveEntries([
      DiaryEntry(text: 'old', createdAt: DateTime(2026, 12, 1, 8)),
      DiaryEntry(text: 'new', createdAt: DateTime(2026, 12, 5, 8)),
    ]);

    final loaded = await storage.loadEntries();
    expect(loaded.map((e) => e.text), ['new', 'old']);
  });

  testWidgets('Saved notes come back when the app starts again',
      (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    // "Ã–nceki oturumda" kaydedilmiÅŸ bir not varmÄ±ÅŸ gibi baÅŸlat.
    final saved = DiaryEntry(
      text: 'Slept badly',
      createdAt: DateTime(2026, 12, 4, 22, 10),
    );
    SharedPreferences.setMockInitialValues({
      DiaryStorage.storageKey: [jsonEncode(saved.toJson())],
    });

    await tester.pumpWidget(const SideEffectTrackerApp());
    await tester.tap(find.text('Diary'));
    await tester.pumpAndSettle();

    expect(find.text('Slept badly'), findsOneWidget);
    expect(find.text('04.12.2026 22:10'), findsOneWidget);

    // Yeni not kaydet -> listede ve cihaz deposunda gÃ¶rÃ¼nmeli.
    await tester.enterText(find.byKey(const Key('diaryInput')), 'Mild nausea');
    await tester.tap(find.byKey(const Key('saveNoteButton')));
    await tester.pumpAndSettle();

    expect(find.text('Mild nausea'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(DiaryStorage.storageKey)!.length, 2);
  });

  testWidgets('A note can be deleted and stays deleted', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final saved = DiaryEntry(
      text: 'Slept badly',
      createdAt: DateTime(2026, 12, 4, 22, 10),
    );
    SharedPreferences.setMockInitialValues({
      DiaryStorage.storageKey: [jsonEncode(saved.toJson())],
    });

    await tester.pumpWidget(const SideEffectTrackerApp());
    await tester.tap(find.text('Diary'));
    await tester.pumpAndSettle();
    expect(find.text('Slept badly'), findsOneWidget);

    // Sil -> listeden kaybolur. (Ekran mood ve hÄ±zlÄ± butonlarla uzadÄ±:
    // silme simgesi Ã¶nce gÃ¶rÃ¼nÃ¼r alana kaydÄ±rÄ±lÄ±r.)
    await tester.ensureVisible(find.byTooltip('Delete note'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete note'));
    await tester.pumpAndSettle();
    expect(find.text('Slept badly'), findsNothing);
    expect(find.text('No notes yet.'), findsOneWidget);

    // Cihazdaki kayÄ±t da silinmiÅŸ olmalÄ±.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(DiaryStorage.storageKey), isEmpty);
  });
}

