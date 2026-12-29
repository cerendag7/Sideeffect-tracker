import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:side_effect_tracker/app.dart';
import 'package:side_effect_tracker/data/mood_storage.dart';
import 'package:side_effect_tracker/data/water_storage.dart';
import 'package:side_effect_tracker/logic/user_profile.dart';
import 'package:side_effect_tracker/screens/daily_diary_screen.dart';
import 'package:side_effect_tracker/screens/home_screen.dart';

import 'support/fake_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await appProfile.load();
  });

  test('Water: the count is saved per day', () async {
    final monday = WaterStorage(now: () => DateTime(2026, 12, 21, 9));
    final tuesday = WaterStorage(now: () => DateTime(2026, 12, 22, 9));

    expect(await monday.today(), 0);
    expect(await monday.setToday(3), 3);
    expect(await monday.today(), 3);
    expect(await tuesday.today(), 0); // A new day starts at zero.
  });

  test('Water: the count stays between 0 and the maximum', () async {
    final storage = WaterStorage(now: () => DateTime(2026, 12, 21));

    expect(await storage.setToday(-2), 0);
    expect(await storage.setToday(99), WaterStorage.maxGlasses);
  });

  test('Mood: today\'s mood is saved and read again', () async {
    final storage = MoodStorage(now: () => DateTime(2026, 12, 21));

    expect(await storage.today(), isNull);
    await storage.setToday(3);
    expect(await storage.today(), 3);
  });

  testWidgets('Home: greeting with the name, water buttons and mood',
      (tester) async {
    await appProfile.save(name: 'Arif', ageGroup: '', allergies: '');
    await tester.pumpWidget(MaterialApp(
      home: HomeScreen(
        refresh: ValueNotifier(0),
        now: () => DateTime(2026, 12, 21, 9),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Good morning'), findsOneWidget);
    expect(find.text('Arif'), findsOneWidget);
    expect(find.text('0 / 8 glasses'), findsOneWidget);

    await tester.tap(find.byKey(const Key('waterAdd')));
    await tester.pumpAndSettle();
    expect(find.text('1 / 8 glasses'), findsOneWidget);

    await tester.tap(find.byKey(const Key('waterRemove')));
    await tester.pumpAndSettle();
    expect(find.text('0 / 8 glasses'), findsOneWidget);

    await tester.tap(find.byKey(const Key('mood_3')));
    await tester.pumpAndSettle();
    expect(await MoodStorage().today(), 3);
  });

  testWidgets('Diary: a quick symptom button adds a sentence to the note',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: DailyDiaryScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ActionChip, 'Headache'));
    await tester.pump();
    await tester.tap(find.widgetWithText(ActionChip, 'Nausea'));
    await tester.pump();

    final field = tester.widget<TextField>(find.byKey(const Key('diaryInput')));
    expect(field.controller!.text, 'I have a headache. I feel nauseous.');
  });

  testWidgets('The side menu opens Insights', (tester) async {
    await tester.pumpWidget(SideEffectTrackerApp(api: FakeApiClient()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('openMenuButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('menuCall112')), findsOneWidget);

    await tester.tap(find.byKey(const Key('menuInsights')));
    await tester.pumpAndSettle();
    expect(find.text('Your week'), findsOneWidget);
  });

  testWidgets('The bottom menu has a Home tab with the water tracker',
      (tester) async {
    await tester.pumpWidget(SideEffectTrackerApp(api: FakeApiClient()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('waterAdd')), findsOneWidget);
  });
}
