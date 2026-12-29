# Student 2 features

| Feature | Files | How it works |
|---|---|---|
| Emergency symptoms with typing mistakes and other wordings | `backend/app/red_flags.py`, `lib/logic/red_flag_matcher.dart` | Needs no internet. Both files have the same rules and are tested with `backend/tests/red_flag_notes.json`. **If you change one, change the other too.** |
| "Why this alert?" | `lib/widgets/why_this_alert.dart`, `highlighted_note.dart`, `lib/logic/alert_reason.dart` | Highlights the words in the note that caused the alert and names the rule. The words come from the backend (`note.evidence`). |
| Risk indicator | `lib/widgets/risk_indicator.dart`, `lib/logic/risk_level.dart` | Shows the most serious alert of the note: High, Medium, Low or None. It is not a medical score. |
| Charts, timeline, weekly summary | `lib/screens/insights_screen.dart`, `lib/widgets/week_charts.dart`, `lib/logic/week_stats.dart`, `backend/app/weekly_summary.py` | Calculated from checked notes. The summary is written by code; "Write it with AI" is optional. |
| AI permission | `lib/widgets/ai_consent.dart`, `lib/data/ai_consent_storage.dart` | **Off** by default. Without permission the app sends `use_ai: false` and the note is not sent to Gemini. |
| Help screen | `lib/screens/help_screen.dart` | Question mark in the top bar of Diary, Report and Insights. |
| Voice note | `lib/data/speech_input.dart`, `MainActivity.kt` | Opens the phone's speech window. The text goes into the box; the user reads it and saves. Android and English only. |
| Medicine from a photo of the box | `lib/widgets/medicine_photo_button.dart`, `backend/app/medicine_photo.py` | Gemini reads the photo. Nothing is added before the user confirms. Needs a Gemini key and the AI permission. |

| Possible causes of each symptom | `backend/app/symptom_causes.py`, `lib/widgets/possible_causes_view.dart` | 3 to 5 causes per symptom, written by Gemini in "may / can" language, never a diagnosis. Code checks each one and puts the causes the note supports first ("slept 3 hours" puts sleep on top). Without AI only the general list is shown. |
| Time in the note | `backend/app/note_context.py` (`time_phrases`) | "since Monday", "for 3 days", "after my dose", "since I started the new medicine". The day a "since" phrase points to is used for the timing rule. |
| Medicines in the note that are not in the list | `note_context.py` (`mentioned_medicines`), report screen | "I took a Nurofen" → card with "Add to my list". The medicine comes first in the "Did you forget a medicine?" list of 10. Exact names only, no guessing. |
| Causes that are not medicines | `note_context.py` (`note_factors`) | sleep, alcohol, stress, water, caffeine, missed meal, exercise, heat, screen, infection, food, a new medicine, allergy, hormones. "I didn't drink alcohol" does not count. |
| A short course that ended is not linked | `lib/logic/report_summary.dart`, `alert_reason.dart`, `live_report_view.dart` | A medicine whose dates do not fit (it ended more than 3 days before the symptom) gives no side-effect alert and is shown as "not linked", with the reason. |
| Weekly summary: regular and short-term medicines apart | `backend/app/weekly_summary.py`, `lib/logic/week_stats.dart` | "Regular medicines: warfarin. Short-term medicines: Augmentin (finished on 22 December)." Written by code, never by the AI. |
| The chart counts symptoms, not notes | `lib/widgets/week_charts.dart` | Title "Different symptoms per day", a caption under it, and "2 different symptoms in 1 note" when a bar is tapped. |

Paths starting with `lib/` are in `mobile/side_effect_tracker/`.

## Backend changes

| Endpoint | Change |
|---|---|
| `POST /report` | New request field `use_ai` (`true` if left out). New answer field `note.evidence`: `{"Dizziness": ["feel dizzy"]}` |
| `POST /weekly-summary` | New. Gets only dates, symptom names and alert levels, never the notes. If the AI text adds a number, a symptom or advice, plain sentences are used instead. |
| `POST /medicine-from-photo` | New. `{"image_base64": "..."}`, JPEG, PNG or WebP, 5 MB at most. `drug` is `null` if the name is not exactly in the database; `suggestions` then has similar names. |

| `POST /report` (week 9) | New in `note`: `time` (time phrases), `symptom_date` (the day the timing rule uses) and `mentioned_medicines` (`[{"query": "Nurofen", "drugs": ["ibuprofen"], "lists": ["Headache"]}]`) |
| `POST /symptom-causes` | New. `{"note", "symptoms", "medicines", "allergies", "note_date", "use_ai"}` → for each symptom 3 to 5 causes `{"title", "text", "category", "based_on", "source"}`. `method` is `gemini` or `general` (AI not allowed or not available: only the general list). |
| `GET /side-effects/{symptom}/drugs` | New parameter `mentioned` (repeat it): medicines from the note come first, with `mentioned_in_note: true` and `on_label`. |
| `POST /weekly-summary` | New field `medicines` (names with `type` and dates): regular and short-term are kept apart in the text and in the answer's `medicines`. |

Open <http://127.0.0.1:8000/docs> to try them.

### Week 9: what Student 3 needs to do

The app still saves medicines as plain names, so the backend does not know which ones are regular and
which are short-term. Everything above is ready for it: when the medicine screen asks "How long will you
take it?", change `medicines` in `ApiClient.report()` and `NoteChecker.check()` to `List<Object>` and send
objects (`{"name", "type", "start_date", "end_date"}`) instead of names. Then the timing rule, "not linked", and the regular / short-term sentence of the
weekly summary work in the app too. The "Did you forget a medicine?" list is not shown in the app yet;
when it is, pass `note.mentionedMedicines` as `mentioned`.

## For Student 3: merging with the SideTrace design

`flutter pub get` is needed once, because `image_picker` was added. Commit the new `pubspec.lock`.

Git shows a conflict in three files. Keep **both** sides:

| File | Result |
|---|---|
| `daily_diary_screen.dart`, `side_effect_report_screen.dart` | `titleSpacing: 20, actions: const [HelpButton(), SettingsButton()],` |
| `medicine_list_screen.dart` | keep both imports, `medicine_photo_button.dart` and `settings_button.dart` |

Then, to make the new screens match SideTrace:

1. `insights_screen.dart`: import `widgets/settings_button.dart` and use
   `titleSpacing: 20, actions: const [HelpButton(), SettingsButton()],` in the `AppBar`.
2. `app_theme.dart`, for green, white and cream cards (black in the dark theme):

   | Colour | Light | Dark |
   |---|---|---|
   | `surfaceContainerLow` (cards) | `0xFFFAF6EC` | `0xFF1A1F1D` |
   | `surfaceContainerHigh` (dialogs) | `0xFFFFFDF7` | `0xFF1A1F1D` |
   | `tertiaryContainer` (highlighted words) | `0xFFF3E3BC` | `0xFF4A3F22` |
   | `onTertiaryContainer` | `0xFF121614` | `0xFFF6E9C8` |
   | `StatusColors.info` | `0xFFDCEFE8`, `0xFF124A3E` | `0xFF1F3A33`, `0xFF8FDCC5` |

The risk colours are in `lib/utils/risk_style.dart`. Red is used only for emergencies.

Useful for the next tasks:

- **Check a note automatically when it is saved:** call `NoteChecker(api).check(entry, medicines)` (`lib/logic/note_checker.dart`).
  It reads the AI permission itself and saves the result, so Insights fills up on its own.
- **Delete or download my data:** include `CheckHistoryStorage.storageKey` and `AiConsentStorage.storageKey`.
- **Fingerprint lock:** `local_auth` needs `MainActivity` to be a `FlutterFragmentActivity`. Keep the voice note code when you change it.

## Gemini terms: read before publishing

From <https://ai.google.dev/gemini-api/terms>:

- In the free version, Google may use what is sent to improve its products, and people may read it. Use made-up notes in demos.
- An app offered to users in the European Economic Area, Switzerland or the United Kingdom needs the paid version.
- It must not be used in apps for people under 18 or to give medical advice.
