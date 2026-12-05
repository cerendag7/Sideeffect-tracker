# How to run the mobile app

This guide explains, step by step, how to run the SideEffect Tracker mobile app (`mobile/side_effect_tracker`).
The app works **on its own**: it does not need the backend or the symptom extraction module.

- Medicine list: kept in the app and saved on the phone
- Daily diary: saved on the phone
- Side-effect report: uses **sample data** (the screen says so)

Choose one of the three ways below. Option A is the fastest and needs no installation.

---

## Option A: Install the APK on an Android phone (no Flutter needed)

Use this if you only want to see the app.

1. Get `app-release.apk` from Student 3 (it is sent as a file, it is not stored in the repository).
2. Copy it to an Android phone and tap the file.
3. If Android asks to allow installing from this source, allow it.
4. If Play Protect warns about an unknown app, choose **Install anyway**. This is normal for a prototype that is not on the Play Store.
5. Open **SideEffect Tracker** from the app list.

---

## Option B: Run from the source code (Android emulator or phone)

### 1. What you need
| Tool | Why | How to check |
|---|---|---|
| Git | download the code | `git --version` |
| Flutter SDK (stable) | build and run the app | `flutter --version` |
| Android Studio + Android SDK | Android tools and emulator | `flutter doctor` |
| Emulator **or** an Android phone | where the app runs | `flutter devices` |

Install Flutter from https://docs.flutter.dev/install and Android Studio from https://developer.android.com/studio.
Tips for Windows:
- Install the Android SDK in a folder **without spaces** (for example `C:\Android\Sdk`). Folder names with spaces, such as a user name like `Arif Arslan`, can break the build.
- In Android Studio, open **SDK Manager → SDK Tools** and make sure these are installed: Command-line Tools, Platform-Tools, Emulator and **NDK (Side by side)**.
- The emulator needs virtualization. If it does not start, turn on **Windows Hypervisor Platform** and **Virtual Machine Platform** in Windows features, and enable virtualization in the BIOS.

Check everything with:
```
flutter doctor
```
**Flutter** and **Android toolchain** must show a green check. A red mark for *Visual Studio* can be ignored (it is only for Windows desktop apps).

### 2. Get the code
The repository is private, so your GitHub account must have access.
```
git clone https://github.com/cerendag7/Sideeffect-tracker.git
cd Sideeffect-tracker
git checkout mobile/student3
```
`git checkout` is only needed until the pull request is merged into `main`.

### 3. Install the packages
```
cd mobile/side_effect_tracker
flutter pub get
```
Expected: the last line says `Got dependencies!`.

### 4. (Optional) Run the tests
```
flutter test
```
Expected: `All tests passed!`.

### 5. Start an emulator or connect a phone
Emulator:
```
flutter emulators
flutter emulators --launch <emulator id>
```
Wait until the Android home screen appears (1-3 minutes). A phone works too: turn on **Developer options → USB debugging**, connect the cable and accept the prompt on the phone.

Check that Flutter sees the device:
```
flutter devices
```
You should see a line such as `emulator-5554` (or your phone).

### 6. Run the app
```
flutter run -d emulator-5554
```
Use the device id from the previous step. **The first build takes 5-15 minutes** because Gradle downloads its files. Later builds take seconds. When it is ready, the app opens on the device.

While `flutter run` is active in the terminal: `r` = hot reload, `R` = hot restart, `q` = quit.

### Run in Chrome instead (no Android needed)
The `web/` folder is not stored in the repository, so create it once:
```
flutter create --platforms=web .
flutter run -d chrome --web-port=5000
```
Keep `--web-port=5000`: the browser stores the notes per address, so a changing port would look like lost data.

---

## What to try in the app

| Screen | Do this | Expected result |
|---|---|---|
| Medicines | Press **Add** with an empty field | "Please enter a medicine name." |
| Medicines | Add `Aspirin`, then add `aspirin` | The second one is refused: "This medicine is already in the list." |
| Medicines | Press the trash icon | The medicine is removed |
| Medicines | Close the app completely and open it again | The medicines are still there |
| Diary | Write a note and press **Save note** | The note appears at the top with date and time |
| Diary | Close the app and open it again | The notes come back with their dates |
| Diary | Press the trash icon on a note | The note is deleted, and stays deleted after a restart |
| Report | Look at the top of the screen | A box says that sample data is used |
| Report | Select **Chest pain**, **Difficulty breathing** or **Severe allergic reaction** | A red "Seek medical help now" alert appears; **None** hides it |
| Report | Open **Alert rules** | A table explains frequency and when an alert is shown |

---

## Problems and fixes

| Problem | What to do |
|---|---|
| `flutter` is not recognized | Add the Flutter `bin` folder to PATH and open a **new** terminal |
| `flutter doctor`: Android SDK not found | Run `flutter config --android-sdk <path to your SDK>` |
| `flutter doctor`: SDK path contains spaces | Move the SDK to a folder without spaces and run the `flutter config` command above |
| `flutter devices` does not show the emulator | Wait one or two minutes after starting it, then run `flutter devices` again |
| Emulator says it needs hardware acceleration | Enable Windows Hypervisor Platform and Virtual Machine Platform, then restart the computer |
| Build fails with "NDK ... not installed" | Install **NDK (Side by side)** in Android Studio → SDK Manager → SDK Tools |
| Build stops while downloading | Run the same command again; downloaded files are kept |

---

> This is an educational prototype, not medical advice.
