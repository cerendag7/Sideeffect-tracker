# SideEffect Tracker — Mobile app "SideTrace" (Student 3)

This folder contains only the Flutter mobile work. Backend files are not touched here.

SideTrace is an Android app. You list your medicines, write short diary notes about how you feel,
and the app compares the symptoms in your notes with the known side effects on the drug labels.
It also warns about interactions, allergies and conditions, keeps medicine stock, and makes a PDF
for your doctor and an emergency card.

> Educational prototype, not medical advice. In an emergency call 112.

```
mobile/
├── namer_app/                 # Week 1: Flutter "Your first Flutter app" codelab
├── side_effect_tracker/       # The real app (weeks 2-7)  -> see its own README
└── docs/
    ├── screen_sketches.md     # 3 first screen sketches and transitions
    ├── alert_rules.md         # Alert rules table
    ├── student2_features.md   # Features added by Student 2 (voice, photo, charts, ...)
    └── week1..7_notes.md      # Weekly decisions and demo steps
```

## What the app does

| Area | Features |
|---|---|
| **Home** | Greeting, mood of the day (emoji), water tracker, today's summary, shortcuts |
| **Medicines** | Add and delete medicines (typos fixed by the backend), photo of the box (Gemini, only with permission), stock, safety check |
| **Diary** | Notes with date and time, quick symptom buttons, **body map**, voice input, mood |
| **Report** | Live report from the backend: symptoms found, alerts (red / orange / blue), frequency (Common / Rare / Unknown), FDA report counts, boxed warnings, "Why this alert?", risk indicator, **Call 112** and **Tell my contact** on serious results |
| **Insights** | Weekly charts, timeline, weekly summary in words |
| **Safety check** | Interactions between medicines, same medicine twice, allergy and condition warnings, with the label sentence as evidence |
| **Reports & tools** | **Doctor PDF report**, **emergency card PDF**, **medicine stock** (days left, refill, expiry) |
| **Settings** | Light / dark theme, text size, automatic check, profile, **app lock** (fingerprint or screen lock), **daily reminders**, download and delete my data |
| **Safety net** | 112 button on every main screen, "SERIOUS" tag, the app's own emergency-word check (works without the backend), SMS to an emergency contact |
| **Android** | Home-screen widget (Write a note, Call 112), new app name and icon |

## Run it

The app opens **without** the backend (Medicines and Diary work offline). The real side-effect report,
medicine name check, safety check, PDFs and stock need the backend.

Choose one way. A is the fastest and needs no setup.

### A) Install the APK (no Flutter needed)

1. Download the APK: [SideEffectTracker.apk](https://drive.google.com/file/d/1p-UY7FeBCLvHk0C93R588ycdquqUW1g8/view?usp=sharing) (about 50 MB, Android).
2. If Drive says it cannot scan for viruses, press **Download anyway** (normal for APK files).
3. Tap the file. If asked, allow installing from unknown sources.
4. If Play Protect warns, choose **Install anyway**. The app is not on Play Store, so this is normal.
5. Open **SideTrace** from the app list.

> The APK is built for one computer's IP address. For the live features the phone must reach the backend
> (same Wi-Fi, backend started with `--host 0.0.0.0`). Without the backend, Medicines, Diary, Home, body map,
> app lock and reminders still work.
> The APK is not stored in the repository (`build/` is in `.gitignore`); it is shared only through the link above.

### B) Run from source

**1. Requirements**

| Tool | Used for | Check |
|---|---|---|
| Git | Get the code | `git --version` |
| Flutter SDK (stable) | Build and run the app | `flutter --version` |
| Android Studio + Android SDK | Android tools and emulator | `flutter doctor` |
| Emulator **or** Android phone | Where the app runs | `flutter devices` |

Install Flutter: <https://docs.flutter.dev/install>, Android Studio: <https://developer.android.com/studio>

Windows tips:
- Install the Android SDK in a folder **without spaces** (for example `C:\Android\Sdk`).
- In Android Studio → **SDK Manager → SDK Tools** install: Command-line Tools, Platform-Tools, Emulator, **NDK (Side by side)**.
- The emulator needs virtualisation. If it does not start, turn on **Windows Hypervisor Platform** and **Virtual Machine Platform**, enable virtualisation in the BIOS and restart.
- If `flutter` commands hang while "fetching tags", add `--no-version-check` (for example `flutter --no-version-check test`).

**2. Get the code** (the repository is private; your GitHub account needs access)

```
git clone https://github.com/cerendag7/Sideeffect-tracker.git
cd Sideeffect-tracker
cd mobile/side_effect_tracker
flutter pub get
```

Expected last line: `Got dependencies!`

**3. (Optional) run the tests**

```
flutter test
```

Expected: `All tests passed!` (209 tests).

**4. Start an emulator or connect a phone**

```
flutter emulators
flutter emulators --launch <emulator id>
flutter devices
```

For a phone: turn on **Developer options → USB debugging**, plug in the cable and accept the prompt.
You should see `emulator-5554` or your phone's name.

**5. Run the app**

```
flutter run -d emulator-5554
```

The first build takes 5-15 minutes (Gradle downloads files). Then: `r` = hot reload, `R` = hot restart, `q` = quit.

> The app lock, reminders, PDF window, SMS and widget are Android features: use the emulator or a phone, not Chrome.

### Run with the backend

The backend runs in a separate PowerShell window and must stay open while you test. One-time setup
(run from the repository root, see [backend/README.md](../backend/README.md) for details):

```
python -m venv .venv
.venv\Scripts\activate
pip install -r backend/requirements.txt
python backend/scripts/download_sider.py
python backend/scripts/download_onsides.py
python backend/scripts/download_titck.py
python backend/scripts/build_db.py
```

Start it (every time; activate the venv first in a new terminal):

```
cd backend
python -m uvicorn app.main:app --host 0.0.0.0
```

- **Gemini (optional):** notes are processed with Gemini. Set the key **only in that terminal**, never in a file
  or a commit: `$env:GEMINI_API_KEY="..."` (before starting the server). Without a key the backend falls back to
  simple keyword matching and the app says which method was used.
- **Backend address** (`--dart-define=API_BASE_URL=...`):

| Where the app runs | Command |
|---|---|
| Android emulator (default) | `flutter run -d emulator-5554` (address `http://10.0.2.2:8000`) |
| Real phone (same Wi-Fi) | `flutter run --dart-define=API_BASE_URL=http://<PC_IP>:8000` (PC IP: `ipconfig`, Wi-Fi adapter) |
| Build an APK for a real phone | `flutter build apk --dart-define=API_BASE_URL=http://<PC_IP>:8000` |

- Phone and PC must be on the same network. Open `http://<PC_IP>:8000/docs` in the phone's browser first: if it opens, the app connects too.
- On Android the `INTERNET` permission and `usesCleartextTraffic` (for plain http) are set in `AndroidManifest.xml`.

## Try it: a demo path (about 5 minutes)

| Step | What to do | Expected |
|---|---|---|
| 1 | First start | Welcome screen with the disclaimer (must be ticked), then optional profile |
| 2 | Medicines: add `Aspirn` | Fixed to `aspirin`, "N known side effects" |
| 3 | Medicines: add `warfarin`, open **Safety check** (shield icon) | Interaction card aspirin + warfarin, "Why?" shows the label sentence |
| 4 | Diary: **Body map** → head → Pain → Add, then Save | Note "I have a headache." saved, "Checking it now..." |
| 5 | Report | Alerts with frequency and FDA numbers; "Symptoms found with Gemini / keyword matching" |
| 6 | Diary: `my face and lips are swollen and I can't breathe` | Red result with **Call 112** and **Tell my contact** |
| 7 | Home → **Reports & tools** → **Make the PDF** | The phone's PDF window shows the doctor report |
| 8 | Reports & tools → **Make the card** | Emergency card PDF |
| 9 | Stock: 10 pills, 3 per day | "3 days left", "buy more soon" |
| 10 | Settings → **Lock the app**, close and reopen | Lock screen, fingerprint opens the app |
| 11 | Long-press the home screen → Widgets → SideTrace | Write a note / Call 112 |

## Privacy and safety

- **Everything is saved on the phone** (`shared_preferences`): medicines, notes, results, profile, stock, mood, water, settings.
  **Settings → Download my data** copies all of it as JSON; **Delete all my data** removes it all (with a confirmation) and shows the welcome screens again.
- **What leaves the phone:** medicine names (checks), the note text (report), allergies and conditions (safety check),
  the data of a PDF (doctor report, emergency card) and stock numbers. The server stores none of it.
- **AI (Gemini):** used only if the user allows it (permission card). People under 18 (profile age group) never get AI.
  The Gemini key exists only as an environment variable of the backend; it is never in the app or the repository.
- **App lock:** optional; the phone's own fingerprint or screen lock. Asked at start and after 30 seconds in the background.
- **Notifications and widget:** reminders contain no health data; the widget shows no health data either.
- **The app never calls or sends a message by itself.** 112 opens the dialer, "Tell my contact" opens the message app with the text ready; the user presses the button.
- **No warning is not proof of safety.** The safety check and the report say so on screen.
- **Permissions:** `INTERNET`, `USE_BIOMETRIC`, `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, `VIBRATE`. Camera and microphone are used through the phone's own picker and speech window.

## Common problems

| Problem | Fix |
|---|---|
| `flutter` not recognised | Add Flutter's `bin` folder to PATH and open a **new** terminal |
| `flutter` commands hang | Use `flutter --no-version-check ...`; if needed `flutter clean` first |
| `flutter doctor`: Android SDK not found | `flutter config --android-sdk <SDK path>` |
| SDK path contains spaces | Move the SDK to a folder without spaces and run the `flutter config` command above |
| `flutter devices` shows no emulator | Wait 1-2 minutes after it opens, try again |
| Emulator "hardware acceleration" error | Turn on Windows Hypervisor Platform and Virtual Machine Platform, restart |
| Build fails with "NDK ... not installed" | Android Studio → SDK Manager → SDK Tools → **NDK (Side by side)** |
| Build stops while downloading | Run the same command again; downloads are kept |
| "Cannot reach the server" | Backend window open? Phone browser opens `http://<PC_IP>:8000/docs`? Real phone built with `--dart-define`? |
| `uvicorn` not recognised | Activate the venv first (`.venv\Scripts\Activate.ps1`) or use `python -m uvicorn` |
| Port 8000 already in use | Find it with `Get-NetTCPConnection -LocalPort 8000 -State Listen`, stop it with `Stop-Process -Id <number>` |
| "Gemini could not be used (GEMINI_API_KEY is not set)" | Expected without a key (keyword matching is used). For Gemini set `$env:GEMINI_API_KEY` before starting the server |
| Lock asks to "set up a fingerprint or screen lock" | The phone has no lock set; add one in the phone's Settings |

> Educational prototype, not medical advice.
