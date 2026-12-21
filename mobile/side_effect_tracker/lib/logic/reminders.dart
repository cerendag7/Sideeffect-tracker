import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Schedules the phone's own notifications. An interface, so tests use a fake.
abstract class ReminderScheduler {
  /// Asks for the notification permission (Android 13+). true if allowed.
  Future<bool> requestPermission();

  /// A notification every day at [hour]:[minute] (local time). Replaces the one with the same [id].
  Future<void> scheduleDaily({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
  });

  Future<void> cancel(int id);
}

/// Used when no real scheduler is set (tests that do not care about reminders).
class NoReminderScheduler implements ReminderScheduler {
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<void> scheduleDaily({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
  }) async {}
  @override
  Future<void> cancel(int id) async {}
}

/// The scheduler the app uses. main.dart puts the real one here; tests put a fake.
ReminderScheduler reminderScheduler = NoReminderScheduler();

/// One daily reminder: on/off and the time of day.
class Reminder {
  Reminder({
    required this.id,
    required this.key,
    required this.title,
    required this.body,
    required this.hour,
    required this.minute,
  });

  final int id;

  /// Used in the saved keys ("reminder_diary_on").
  final String key;
  final String title;
  final String body;
  final int hour;
  final int minute;
  bool enabled = false;
  late int hourValue = hour;
  late int minuteValue = minute;

  String get timeText =>
      '${hourValue.toString().padLeft(2, '0')}:${minuteValue.toString().padLeft(2, '0')}';
}

/// The two daily reminders: take the medicines, write the diary. Saved on the phone.
class AppReminders extends ChangeNotifier {
  final Reminder medicine = Reminder(
    id: 1,
    key: 'medicine',
    title: 'Medicine time',
    body: 'Time to take your medicine.',
    hour: 9,
    minute: 0,
  );
  final Reminder diary = Reminder(
    id: 2,
    key: 'diary',
    title: 'How do you feel?',
    body: 'Write a short note in your SideTrace diary.',
    hour: 20,
    minute: 0,
  );

  List<Reminder> get all => [medicine, diary];

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final r in all) {
        r.enabled = prefs.getBool('reminder_${r.key}_on') ?? false;
        r.hourValue = prefs.getInt('reminder_${r.key}_hour') ?? r.hour;
        r.minuteValue = prefs.getInt('reminder_${r.key}_minute') ?? r.minute;
      }
    } catch (_) {}
    notifyListeners();
  }

  /// Turns a reminder on or off. Returns false if the phone did not allow notifications.
  Future<bool> setEnabled(Reminder r, bool on) async {
    if (on) {
      final allowed = await reminderScheduler.requestPermission();
      if (!allowed) return false;
    }
    r.enabled = on;
    await _apply(r);
    await _save(r);
    notifyListeners();
    return true;
  }

  Future<void> setTime(Reminder r, int hour, int minute) async {
    r.hourValue = hour;
    r.minuteValue = minute;
    await _apply(r);
    await _save(r);
    notifyListeners();
  }

  /// At every app start: schedules again (this also fixes the hour after a clock change).
  Future<void> rescheduleAll() async {
    for (final r in all) {
      await _apply(r);
    }
  }

  Future<void> _apply(Reminder r) async {
    try {
      if (r.enabled) {
        await reminderScheduler.scheduleDaily(
          id: r.id,
          title: r.title,
          body: r.body,
          hour: r.hourValue,
          minute: r.minuteValue,
        );
      } else {
        await reminderScheduler.cancel(r.id);
      }
    } catch (_) {
      // A notification problem must never stop the app.
    }
  }

  Future<void> _save(Reminder r) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('reminder_${r.key}_on', r.enabled);
      await prefs.setInt('reminder_${r.key}_hour', r.hourValue);
      await prefs.setInt('reminder_${r.key}_minute', r.minuteValue);
    } catch (_) {}
  }

  /// After "Delete all my data": switch both off and cancel the notifications.
  Future<void> resetAndCancel() async {
    for (final r in all) {
      r.enabled = false;
      r.hourValue = r.hour;
      r.minuteValue = r.minute;
      try {
        await reminderScheduler.cancel(r.id);
      } catch (_) {}
    }
    notifyListeners();
  }
}

final AppReminders appReminders = AppReminders();
