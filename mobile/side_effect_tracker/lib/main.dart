import 'package:flutter/material.dart';
import 'package:side_effect_tracker/app.dart';
import 'package:side_effect_tracker/data/notification_scheduler.dart';
import 'package:side_effect_tracker/logic/reminders.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Real phone notifications for the reminders; schedule them again at every start.
  reminderScheduler = PhoneReminderScheduler();
  try {
    await appReminders.load();
    await appReminders.rescheduleAll();
  } catch (_) {
    // Reminders are optional: the app must open even if this fails.
  }
  // İlk açılışta karşılama ve uyarı ekranı gösterilir.
  runApp(const SideEffectTrackerApp(requireOnboarding: true));
}
