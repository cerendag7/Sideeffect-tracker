import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:side_effect_tracker/logic/app_events.dart';
import 'package:side_effect_tracker/logic/app_settings.dart';
import 'package:side_effect_tracker/screens/daily_diary_screen.dart';
import 'package:side_effect_tracker/screens/settings_screen.dart';
import 'package:side_effect_tracker/widgets/emergency_button.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Her testten önce ayarlar varsayılana döner (ortak tek nesne kullanılıyor).
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await appSettings.setThemeMode(ThemeMode.system);
    await appSettings.setTextScale(1.0);
    await appSettings.setAutoCheck(true);
  });

  test('AppSettings saves the choices and loads them again', () async {
    await appSettings.setThemeMode(ThemeMode.dark);
    await appSettings.setTextScale(1.2);
    await appSettings.setAutoCheck(false);

    final reloaded = AppSettings();
    await reloaded.load();

    expect(reloaded.themeMode, ThemeMode.dark);
    expect(reloaded.textScale, 1.2);
    expect(reloaded.autoCheck, isFalse);
  });

  testWidgets('Settings: choosing Dark changes the theme mode', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));

    await tester.tap(find.text('Dark'));
    await tester.pump();

    expect(appSettings.themeMode, ThemeMode.dark);
  });

  testWidgets('Settings: the automatic check can be turned off', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
    final toggle = find.byKey(const Key('autoCheckSwitch'));
    await tester.ensureVisible(toggle);

    await tester.tap(toggle);
    await tester.pump();

    expect(appSettings.autoCheck, isFalse);
  });

  testWidgets('Diary: saving a note sends the automatic check signal',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: DailyDiaryScreen()));
    await tester.pumpAndSettle();
    final before = noteSavedSignal.value;

    await tester.enterText(
        find.byKey(const Key('diaryInput')), 'Headache after lunch');
    await tester.tap(find.byKey(const Key('saveNoteButton')));
    await tester.pumpAndSettle();

    expect(noteSavedSignal.value, before + 1);
  });

  testWidgets('Diary: no signal when the automatic check is off',
      (tester) async {
    await appSettings.setAutoCheck(false);
    await tester.pumpWidget(const MaterialApp(home: DailyDiaryScreen()));
    await tester.pumpAndSettle();
    final before = noteSavedSignal.value;

    await tester.enterText(
        find.byKey(const Key('diaryInput')), 'Headache after lunch');
    await tester.tap(find.byKey(const Key('saveNoteButton')));
    await tester.pumpAndSettle();

    expect(noteSavedSignal.value, before);
  });

  testWidgets('112 button asks before it opens the dialer', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: Center(child: EmergencyButton())),
    ));

    await tester.tap(find.byTooltip('Call 112'));
    await tester.pumpAndSettle();
    expect(find.text('Call 112?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Call 112?'), findsNothing);
  });
}
