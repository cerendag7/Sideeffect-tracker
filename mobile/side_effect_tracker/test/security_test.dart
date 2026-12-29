import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:side_effect_tracker/app.dart';
import 'package:side_effect_tracker/data/user_data.dart';
import 'package:side_effect_tracker/logic/app_lock.dart';
import 'package:side_effect_tracker/logic/biometric_auth.dart';
import 'package:side_effect_tracker/logic/reminders.dart';
import 'package:side_effect_tracker/logic/user_profile.dart';
import 'package:side_effect_tracker/screens/daily_diary_screen.dart';
import 'package:side_effect_tracker/screens/medicine_list_screen.dart';
import 'package:side_effect_tracker/screens/settings_screen.dart';

import 'support/fake_api.dart';

/// Fake phone check: no real dialog.
class _FakeBiometric implements BiometricAuth {
  _FakeBiometric({this.available = true, this.passes = true});

  bool available;
  bool passes;
  int asked = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> authenticate(String reason) async {
    asked++;
    return passes;
  }
}

/// Fake notification system: remembers what was scheduled.
class _FakeScheduler implements ReminderScheduler {
  _FakeScheduler({this.allowed = true});

  bool allowed;
  final Map<int, String> scheduled = {}; // id -> "HH:MM"
  final List<int> cancelled = [];

  @override
  Future<bool> requestPermission() async => allowed;

  @override
  Future<void> scheduleDaily({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
  }) async {
    scheduled[id] =
        '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
  }

  @override
  Future<void> cancel(int id) async {
    scheduled.remove(id);
    cancelled.add(id);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeBiometric bio;
  late _FakeScheduler scheduler;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    bio = _FakeBiometric();
    scheduler = _FakeScheduler();
    biometricAuth = bio;
    reminderScheduler = scheduler;
    appProfile.resetInMemory();
    appLock.resetInMemory();
    await appReminders.resetAndCancel();
    scheduler.cancelled.clear();
  });

  tearDown(() {
    biometricAuth = LocalBiometricAuth();
    reminderScheduler = NoReminderScheduler();
  });

  group('App lock', () {
    test('Cannot be turned on without a fingerprint or screen lock', () async {
      bio.available = false;
      final problem = await appLock.enable();
      expect(problem, isNotNull);
      expect(appLock.enabled, isFalse);
    });

    test('Stays off if the check is not passed', () async {
      bio.passes = false;
      expect(await appLock.enable(), isNotNull);
      expect(appLock.enabled, isFalse);
    });

    test('Turns on after one successful check and is saved', () async {
      expect(await appLock.enable(), isNull);
      expect(appLock.enabled, isTrue);
      expect(appLock.isLocked, isFalse); // The user just passed it.
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(AppLock.enabledKey), isTrue);
    });

    test('Locks again only after a longer time in the background', () async {
      await appLock.enable();
      final t0 = DateTime.now().add(const Duration(minutes: 5));

      appLock.onPaused(t0);
      appLock.onResumed(t0.add(const Duration(seconds: 10)));
      expect(appLock.isLocked, isFalse, reason: 'a short break does not lock');

      appLock.onPaused(t0);
      appLock.onResumed(t0.add(const Duration(seconds: 45)));
      expect(appLock.isLocked, isTrue);

      expect(await appLock.unlock(), isTrue);
      expect(appLock.isLocked, isFalse);
    });

    test('A new start is locked when the lock is on', () async {
      SharedPreferences.setMockInitialValues({AppLock.enabledKey: true});
      await appLock.load();
      expect(appLock.isLocked, isTrue);
    });

    testWidgets('The lock screen opens the app after the check', (tester) async {
      SharedPreferences.setMockInitialValues({
        AppLock.enabledKey: true,
        UserProfile.doneKey: true,
      });
      bio.passes = false; // The first automatic check is cancelled.
      await tester.pumpWidget(
        SideEffectTrackerApp(api: FakeApiClient(), requireOnboarding: true),
      );
      await tester.pumpAndSettle();

      expect(find.text('SideTrace is locked'), findsOneWidget);
      expect(find.byKey(const Key('homeOpenReport')), findsNothing);

      bio.passes = true;
      await tester.tap(find.byKey(const Key('unlockButton')));
      await tester.pumpAndSettle();

      expect(find.text('SideTrace is locked'), findsNothing);
      expect(find.byKey(const Key('homeOpenReport')), findsOneWidget);
    });

    testWidgets('Settings: the switch turns the lock on', (tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('appLockSwitch')));
      await tester.pumpAndSettle();
      expect(appLock.enabled, isTrue);
      expect(bio.asked, 1);
    });
  });

  group('Reminders', () {
    test('Turning on schedules the daily notification; off cancels it', () async {
      expect(await appReminders.setEnabled(appReminders.medicine, true), isTrue);
      expect(scheduler.scheduled[1], '09:00');

      await appReminders.setTime(appReminders.medicine, 7, 30);
      expect(scheduler.scheduled[1], '07:30');

      await appReminders.setEnabled(appReminders.medicine, false);
      expect(scheduler.scheduled.containsKey(1), isFalse);
    });

    test('Without the notification permission the reminder stays off', () async {
      scheduler.allowed = false;
      expect(await appReminders.setEnabled(appReminders.diary, true), isFalse);
      expect(appReminders.diary.enabled, isFalse);
      expect(scheduler.scheduled, isEmpty);
    });

    test('The choice is saved and scheduled again at the next start', () async {
      await appReminders.setEnabled(appReminders.diary, true);
      await appReminders.setTime(appReminders.diary, 21, 15);

      // A new start: forget in memory, read from the phone, schedule again.
      scheduler.scheduled.clear();
      appReminders.diary.enabled = false;
      await appReminders.load();
      await appReminders.rescheduleAll();
      expect(appReminders.diary.enabled, isTrue);
      expect(scheduler.scheduled[2], '21:15');
    });

    testWidgets('Settings: the switch and the time show the reminder',
        (tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
      await tester.pumpAndSettle();

      expect(find.textContaining('Every day at 20:00'), findsOneWidget);
      // The tile centre is the "tap to change" time text; tap the real Switch.
      await tester.tap(find.descendant(
        of: find.byKey(const Key('diaryReminderSwitch')),
        matching: find.byType(Switch),
      ));
      await tester.pumpAndSettle();
      expect(scheduler.scheduled[2], '20:00');
    });
  });

  test('Download my data shows lock and reminders; delete resets them', () async {
    await appLock.enable();
    await appReminders.setEnabled(appReminders.medicine, true);

    final json = jsonDecode(await UserData.exportJson()) as Map<String, dynamic>;
    final settings = json['settings'] as Map<String, dynamic>;
    expect(settings['appLock'], isTrue);
    expect((settings['reminders'] as Map)['medicine'], '09:00');

    await UserData.deleteAll();
    expect(appLock.enabled, isFalse);
    expect(appReminders.medicine.enabled, isFalse);
    expect(scheduler.cancelled, containsAll([1, 2]));
  });

  group('Empty screens', () {
    testWidgets('Medicines', (tester) async {
      await tester.pumpWidget(
          MaterialApp(home: MedicineListScreen(api: FakeApiClient())));
      await tester.pumpAndSettle();
      expect(find.text('No medicines yet'), findsOneWidget);
    });

    testWidgets('Diary', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: DailyDiaryScreen()));
      await tester.pumpAndSettle();
      expect(find.text('No notes yet.'), findsOneWidget);
    });
  });
}
