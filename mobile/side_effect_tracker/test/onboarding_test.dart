import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:side_effect_tracker/app.dart';
import 'package:side_effect_tracker/data/user_data.dart';
import 'package:side_effect_tracker/logic/app_settings.dart';
import 'package:side_effect_tracker/logic/user_profile.dart';
import 'package:side_effect_tracker/screens/settings_screen.dart';

import 'support/fake_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Her testten önce kayıtlar boş, profil ve ayarlar varsayılan.
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    appSettings.resetInMemory();
    await appProfile.load();
  });

  testWidgets('First start: the disclaimer must be accepted, then the app opens',
      (tester) async {
    // The profile step is longer now (emergency contact): use a tall test screen.
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      SideEffectTrackerApp(api: FakeApiClient(), requireOnboarding: true),
    );
    await tester.pumpAndSettle();

    expect(find.text('Welcome to SideTrace'), findsOneWidget);
    final next = find.byKey(const Key('onboardingNext'));
    // Without the tick the button is off.
    expect(tester.widget<FilledButton>(next).onPressed, isNull);

    await tester.tap(find.byKey(const Key('disclaimerCheck')));
    await tester.pump();
    expect(tester.widget<FilledButton>(next).onPressed, isNotNull);

    await tester.tap(next);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('profileName')), 'Arif');
    await tester.tap(find.text('18-40'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('onboardingNext')));
    await tester.pumpAndSettle();

    expect(find.text('You are all set'), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboardingStart')));
    await tester.pumpAndSettle();

    // The main screens are open now (Home tab).
    expect(find.byKey(const Key('homeOpenReport')), findsOneWidget);
    expect(appProfile.onboardingDone, isTrue);
    expect(appProfile.name, 'Arif');
    expect(appProfile.ageGroup, '18-40');
  });

  testWidgets('When the welcome screens were done, the app opens directly',
      (tester) async {
    SharedPreferences.setMockInitialValues({UserProfile.doneKey: true});
    await appProfile.load();

    await tester.pumpWidget(
      SideEffectTrackerApp(api: FakeApiClient(), requireOnboarding: true),
    );
    await tester.pumpAndSettle();

    expect(find.text('Welcome to SideTrace'), findsNothing);
    expect(find.byKey(const Key('homeOpenReport')), findsOneWidget);
  });

  test('Download my data: medicines, notes and profile are in the text',
      () async {
    SharedPreferences.setMockInitialValues({
      'medicines': ['aspirin'],
      'diary_entries': [
        '{"text":"Headache","createdAt":"2026-12-21T10:00:00.000"}',
      ],
      'ai_consent': true,
    });
    await appProfile.load();
    await appProfile.save(
        name: 'Arif', ageGroup: '18-40', allergies: 'penicillin');

    final data = jsonDecode(await UserData.exportJson()) as Map<String, dynamic>;

    expect(data['medicines'], ['aspirin']);
    expect((data['diaryNotes'] as List).first['text'], 'Headache');
    expect((data['profile'] as Map)['allergies'], 'penicillin');
    expect(data['aiAllowed'], true);
  });

  test('Delete all my data: storage, profile and settings are empty again',
      () async {
    SharedPreferences.setMockInitialValues({
      'medicines': ['aspirin'],
    });
    await appProfile.load();
    await appProfile.save(name: 'Arif', ageGroup: '18-40', allergies: '');
    await appProfile.completeOnboarding();
    await appSettings.setThemeMode(ThemeMode.dark);

    await UserData.deleteAll();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), isEmpty);
    expect(appProfile.onboardingDone, isFalse);
    expect(appProfile.name, '');
    expect(appSettings.themeMode, ThemeMode.system);
  });

  testWidgets('Settings: "Cancel" in the delete question keeps the data',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'medicines': ['aspirin'],
    });
    await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));

    await tester.scrollUntilVisible(
      find.text('Delete all my data'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Delete all my data'));
    await tester.pumpAndSettle();
    expect(find.text('Delete all my data?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('medicines'), ['aspirin']);
  });
}
