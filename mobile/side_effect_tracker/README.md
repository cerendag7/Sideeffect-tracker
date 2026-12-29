# SideTrace — Flutter mobile app (Student 3)

An Android app that keeps a medicine list, takes daily diary notes and compares the symptoms in the notes
with the known side effects of the medicines. It also checks interactions, allergies and conditions, keeps
medicine stock, and makes a PDF for the doctor and an emergency card.

Medicines, notes and everything else are saved on the phone. **With the backend running**, medicine names are
checked and the report comes from real data (SIDER + OnSIDES + openFDA). **Without the backend** the app still opens:
medicines are added without checking, and the Report screen can show example data (Sample).

> Educational prototype, not medical advice. In an emergency call 112.

## Quick start

Setup, the APK link and detailed steps are in [mobile/README.md](../README.md). In short:

```
flutter pub get
flutter test
flutter run
```

(If a flutter command hangs on "fetching tags", use `flutter --no-version-check ...`.)

## Screens

The bottom bar (`widgets/bottom_bar.dart`) has **four tabs**: Home, Diary, Medicines, Report. Everything else is in the **side menu** (`widgets/app_menu.dart`): Insights, Safety check, Medicine stock, Reports & tools, Settings, Help and AI, and Call 112. Screens keep their state when you switch tabs (`IndexedStack`).
The app opens on **Home**. A welcome screen with the disclaimer comes first on the very first start.

| Screen | File | What it does |
|---|---|---|
| **Home** | `screens/home_screen.dart` | Greeting, one main card (mood of the day + **Write a diary note**) and four tiles: last result, water (goal 8 glasses), medicines, **Safety check** |
| **Medicines** | `screens/medicine_list_screen.dart` | Add and delete medicines. Empty names and duplicates (Aspirin / aspirin) are refused. The backend checks the name (`Aspirn` → `aspirin`, suggestions when not found, added unchecked when the server is down). Photo of the box (Gemini, only with permission). Links under the list: **Safety check**, **Medicine stock** |
| **Diary** | `screens/daily_diary_screen.dart` | The note box comes first, with voice input, **Body map** and Save inside it; 6 quick symptom buttons below. Automatic date and time, newest first, delete. Saving can check the note right away (setting). The mood is chosen on Home |
| **Report** | `screens/side_effect_report_screen.dart` | **Live:** the latest note and the medicines go to the backend; symptoms found are shown as alert cards (red / orange / blue) with medicine, frequency (**Common / Rare / Unknown**), FDA report count, boxed warning, "Why this alert?" and a risk indicator. **See an example report** opens hand-written example data and red-flag demos (for when there is no server) |
| **Insights** | `screens/insights_screen.dart` | Weekly charts, timeline, "your week in words" (only counted numbers are sent, never the notes) |
| **Safety check** | `screens/safety_screen.dart` | `POST /safety`: interactions, same medicine twice, allergy and condition warnings, each with the label sentence ("Why?") |
| **Reports & tools** | `screens/reports_screen.dart` | **Doctor report** and **emergency card** as PDF (the phone's print / save-as-PDF window), links to stock and safety |
| **Medicine stock** | `screens/stock_screen.dart` | Pills left, pills per day, expiry date → `POST /stock` → days left, refill and expiry warnings |
| **Body map** | `screens/body_map_screen.dart` | Tap a body part, choose Pain / Itching / Rash / Swelling / Numbness → one sentence is added to the diary note |
| **Settings** | `screens/settings_screen.dart` | Theme (system / light / dark), text size, automatic check, profile, download / delete my data, **app lock**, **reminders** |
| **Profile** | `screens/profile_screen.dart` | Name, age group, allergies, conditions, blood type, emergency contact (all optional) |
| **Welcome** | `screens/onboarding_screen.dart` | Disclaimer (must be ticked), optional profile, ready screen |
| **Lock** | `screens/lock_screen.dart` | Shown when the app lock is on |

**Alert rules (6 rules, the first match is used):** red flag → boxed warning → Rare → Common → Unknown → symptom not in the list.
Source of the rules: [docs/alert_rules.md](../docs/alert_rules.md) (also shown in the app under **Report → Alert rules**).

**Emergency safety net:** the Live report also searches the note for emergency words (`chest pain`,
`shortness of breath`, `swollen face`, ...) with the app's own code (`logic/red_flag_matcher.dart`). A red card is
shown even if the backend misses it, has no key, or is down. On a high-risk result the app shows **Call 112**
(opens the dialer) and **Tell my contact** (opens the message app with the text ready). Limit: plain word search also
warns on "no chest pain"; this stays on the safe side on purpose.

**How symptoms are found:** the report says whether **Gemini** or **simple keyword matching** found them.
The Gemini key is an environment variable of the backend (`GEMINI_API_KEY`); it is never written to a file or committed.
Gemini is used only if the user allowed AI, and never for people under 18.

## Look of the app

Colours, fonts (Manrope and Outfit, licences in `assets/fonts/`), corners and buttons are in `lib/theme/app_theme.dart`: change a value there and every screen follows.
The drawings (capsule, gauge, glass, shield, faces) are code in `widgets/illustrations.dart`; the coloured top of a screen is `widgets/page_header.dart`.

## Connecting to the backend

The address is in `lib/config/api_config.dart`. Default `http://10.0.2.2:8000` (the emulator's address for the PC's localhost).

| Where it runs | Command |
|---|---|
| Emulator | `flutter run` |
| Real phone (same Wi-Fi) | `flutter run --dart-define=API_BASE_URL=http://<PC_IP>:8000` |
| APK | `flutter build apk --dart-define=API_BASE_URL=http://<PC_IP>:8000` |

Start the backend with `python -m uvicorn app.main:app --host 0.0.0.0` (needed for a real phone). Check
`http://<PC_IP>:8000/docs` in the phone's browser first. Android 9+ blocks plain `http`;
`AndroidManifest.xml` allows it with `usesCleartextTraffic="true"` (the backend runs on the local network, not on https).

**Endpoints the app uses** (all calls go through one class, `data/api_client.dart`):

| Endpoint | Used for |
|---|---|
| `GET /drugs/{name}/side-effects` | Check a medicine name |
| `POST /report` | Diary note → symptoms → report (`use_ai` = the user's permission) |
| `POST /weekly-summary` | The week in words (counted numbers only) |
| `POST /medicine-from-photo` | Read a medicine box photo (Gemini) |
| `POST /safety` | Interactions, allergies, conditions |
| `POST /stock` | Days left, refill, expiry |
| `POST /report/pdf` | Doctor report PDF |
| `POST /emergency-card/pdf` | Emergency card PDF |

## Folder structure

```
lib/
├── main.dart                   # starts reminders, then runApp
├── app.dart                    # MaterialApp, light/dark themes, text size, welcome and lock gates
├── config/api_config.dart      # backend address
├── screens/                    # Screens (UI only)
│   ├── home_shell.dart  home_screen.dart  medicine_list_screen.dart  daily_diary_screen.dart
│   ├── side_effect_report_screen.dart  insights_screen.dart  help_screen.dart
│   ├── safety_screen.dart  reports_screen.dart  stock_screen.dart  body_map_screen.dart
│   └── settings_screen.dart  profile_screen.dart  onboarding_screen.dart  lock_screen.dart
├── logic/                      # Rules in plain Dart (no UI, easy to test)
│   ├── medicine_store.dart  alert_rules.dart  red_flag_matcher.dart  frequency_mapper.dart  report_summary.dart
│   ├── app_settings.dart  user_profile.dart  app_events.dart          # global settings, profile, tab/refresh signals
│   ├── app_lock.dart  biometric_auth.dart                              # app lock (the phone check is behind an interface)
│   ├── reminders.dart                                                 # two daily reminders (scheduler behind an interface)
│   └── contact_message.dart  body_map.dart  document_builder.dart  pdf_share.dart
├── models/                     # Data models (diary entry, api models, safety models, stock models, mood, ...)
├── data/                       # Data layer
│   ├── api_client.dart         # the only class that talks HTTP
│   ├── *_storage.dart          # medicines, diary, check history, mood, water, stock, AI consent (on the phone)
│   ├── user_data.dart          # download / delete all my data
│   ├── notification_scheduler.dart   # real phone notifications
│   └── speech_input.dart  sample_report_data.dart
├── widgets/                    # Small reusable widgets (alert card, risk indicator, emergency button,
│                               #  tell-contact button, mood picker, water tracker, body figure, empty state, ...)
└── utils/                      # date format, day key, risk style
android/app/src/main/
├── AndroidManifest.xml         # permissions, widget and reminder receivers
├── kotlin/.../MainActivity.kt  # FlutterFragmentActivity (fingerprint dialog) + voice channel
├── kotlin/.../SideTraceWidget.kt  # home-screen widget
└── res/{layout,xml,drawable}   # widget files
test/                           # Unit and widget tests
```

Layers: a **screen** only draws and takes input; **logic** knows the rules; **data** stores and fetches; **models** describe the data.
Anything that needs the real phone (fingerprint, notifications, the PDF window) sits behind a small **interface**
(`BiometricAuth`, `ReminderScheduler`, `PdfShare`) so the tests use a fake and never open a system window.

## Where is the data?

All on the phone, in `shared_preferences`. Nothing is kept on the server.

| Data | Key | Format |
|---|---|---|
| Medicines | `medicines` | List of text |
| Diary notes | `diary_entries` | JSON text per note (date in ISO 8601) |
| Check results | `check_history` | JSON per note (symptom names and alert levels, not the text) |
| AI permission | `ai_consent` | true / false |
| Profile | `profile_*`, `onboarding_done` | Text (name, age group, allergies, conditions, blood type, emergency contact) |
| Mood, water | `mood_log`, `water_log` | JSON {day: value} |
| Stock | `stock` | JSON {medicine: pills, daily dose, expiry} |
| Settings | `settings_*`, `lock_enabled`, `reminder_*` | Theme, text size, auto check, lock, reminder times |
| Live report | — | Only in the screen's memory; asked from the backend again each time |

**Why `shared_preferences`?** The data is small and simple. A database (SQLite) would be needless complexity at this size,
and the storage classes are the single place to change if that ever grows. Uninstalling the app deletes the data.

## Technologies

| Technology | Used for |
|---|---|
| Flutter / Dart (Material 3) | UI |
| `shared_preferences` | Storage on the phone |
| `http` | Backend calls |
| `url_launcher` | Dialer (112) and message app (SMS) |
| `local_auth` | Fingerprint / screen lock |
| `flutter_local_notifications`, `timezone` | Daily reminders |
| `printing` | Show / save / print the PDFs |
| `image_picker` | Photo of a medicine box |
| `flutter_test`, `flutter_lints` | Tests and code quality |

Version `0.7.0+7` (`pubspec.yaml`). No state-management package: screens use `StatefulWidget`,
and a few `ChangeNotifier` / `ValueNotifier` objects (`appSettings`, `appProfile`, `appLock`, `appReminders`, signals) for shared state.
`pubspec.yaml` pins `image` (`dependency_overrides`) because the newest `image` needs a newer `archive` than this Flutter picks.

## Tests

```
flutter test
```

Expected: `All tests passed!` (**209 tests**).

| Test file | What it checks |
|---|---|
| `api_client_test.dart` | Backend calls and answers (fake HTTP client) |
| `frequency_test.dart` | Backend frequency → Common / Rare / Unknown |
| `live_report_test.dart` | Live report screen, alert choice, emergency-word check |
| `medicine_store_test.dart`, `medicine_persistence_test.dart` | Empty name, duplicates, delete, saved and restored |
| `diary_test.dart` | Add, delete, restored after reopening |
| `report_test.dart` | Common / Rare alerts, red-flag rules |
| `widget_test.dart` | Tabs open, basic flows |
| `settings_test.dart` | Theme, text size, automatic check |
| `onboarding_test.dart` | Disclaimer must be accepted, profile, download and delete my data |
| `home_test.dart` | Greeting, water and mood saved per day, quick symptom buttons |
| `contact_test.dart` | Emergency contact, SMS text and link, profile fields |
| `safety_test.dart` | `/safety` answer shown, offline error, empty result |
| `security_test.dart` | App lock, reminders, empty screens |
| `documents_test.dart` | Doctor PDF and emergency card requests, stock |
| `body_map_test.dart` | Body map sentences and the diary connection |
| `student2_test.dart` | Student 2's features (red flags, charts, why-this-alert, ...) |

## Weekly notes

Files, widget choices, decisions and demo steps of each week:
[week1](../docs/week1_notes.md) · [week2](../docs/week2_notes.md) · [week3](../docs/week3_notes.md) · [week4](../docs/week4_notes.md) · [week5](../docs/week5_notes.md) · [week6](../docs/week6_notes.md) · [week7](../docs/week7_notes.md).
Screen sketches: [screen_sketches.md](../docs/screen_sketches.md). Student 2's features: [student2_features.md](../docs/student2_features.md).
