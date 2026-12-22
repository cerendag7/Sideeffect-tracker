# Week 7 — Welcome screen, safety, documents and the rest of the feature list

## What was done
- **Welcome and disclaimer** (`onboarding_screen.dart`): the "educational prototype, not medical advice" screen must be accepted
  once; then an optional profile (name, age group, allergies, emergency contact). Under 18: the AI permission stays off.
- **Settings** (`settings_screen.dart`, `app_settings.dart`): light / dark theme, text size, automatic check after saving a note.
- **Profile, download and delete my data** (`user_profile.dart`, `user_data.dart`): everything stays on the phone;
  download copies JSON, delete asks first and returns to the welcome screens.
- **Home** (`home_screen.dart`): greeting, mood emoji, water tracker, today's summary. **Quick symptom buttons** and the **body map** in the diary.
- **Safety first:** 112 button on every main screen, "SERIOUS" tag, **Tell my contact** (SMS), app name and icon "SideTrace".
- **Backend features connected:** `POST /safety` (safety check), `POST /stock` (medicine stock), `POST /report/pdf` (doctor report),
  `POST /emergency-card/pdf` (emergency card). The phone keeps the data; the server only calculates or builds the PDF and stores nothing.
- **App lock** (fingerprint or screen lock), **daily reminders**, **empty screens**, small **animations**, **home-screen widget**.
- Tests: 55 → **209**.

## Technical decision of the week
**Private data stays on the phone; the server only calculates.** Stock numbers, profile, notes and results are kept in
`shared_preferences`. The backend gets only what a request needs (medicine names, allergies, the data of a PDF) and keeps nothing.
Features that need the real phone (fingerprint, notifications, the PDF window) are written behind small interfaces
(`BiometricAuth`, `ReminderScheduler`, `PdfShare`), so the tests run without a phone and the live defence can explain
each part in one sentence.

## Demo steps
1. Delete all my data → welcome screen, tick the disclaimer, fill the profile.
2. Medicines: `Aspirn` → `aspirin`; add `warfarin`; **Safety check** shows the interaction and the label sentence.
3. Diary: body map → head → Pain → note saved → Report shows alerts with frequency.
4. Diary: `my face and lips are swollen and I can't breathe` → red result, **Call 112**, **Tell my contact**.
5. Reports & tools: doctor PDF, emergency card; stock "3 days left".
6. Settings: dark theme, text size, app lock (close and reopen), reminder.
7. Home screen: widget.

## User test (about 10 people)
Plan and questionnaire: see `docs/user_test.md` (added with the results).
