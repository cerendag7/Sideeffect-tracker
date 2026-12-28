# Symptom extraction — Student 2 (weeks 1–6)

How well does `extract_symptoms()` (`app/symptoms.py`) find the symptoms in a diary note?
We test it on 100 hand-labelled notes in [`tests/test_notes.json`](../tests/test_notes.json)
and compare the two methods, the keyword dictionary and Gemini, with precision and recall.

## What the project asks of Student 2

| Project sheet | Where |
|---|---|
| Detect symptoms in free-text diary notes | `extract_symptoms()` in `app/symptoms.py` |
| Map everyday words ("my head is spinning") to standard side-effect terms | Gemini prompt + `match_term_to_sider` (rapidfuzz) + Student 1's `to_preferred_term` + `DICTIONARY_MAP` |
| Build a simple dictionary method first | `extract_with_dictionary()` and `DICTIONARY_MAP` in `app/symptoms.py` |
| Then a Gemini method | `extract_symptoms()`, prompts `v1` and `v2` |
| Compare them (precision and recall) | `scripts/gemini_evaluate.py` → `evaluation/accuracy_before_after.md` |
| About 100 example sentences to test both | `tests/test_notes.json`, 100 notes |
| Deliverable: symptom detection module | `app/symptoms.py`, used by Student 1's `POST /report` |
| Deliverable: test set | `tests/test_notes.json` |
| Deliverable: comparison of the two methods | `evaluation/accuracy_before_after.md` (written by the script) |

## Student 2 files and weeks

All scripts run from the `backend` folder, e.g. `python scripts/gemini_hello.py`.

| Week | Task | File | Show at the meeting |
|---|---|---|---|
| 1 | first Gemini call | `scripts/gemini_hello.py` → `evaluation/logs/week1_gemini_hello.txt` | script running live |
| 2 | prompt that returns symptoms as JSON, 10 notes | `app/symptoms.py` (prompt), `scripts/gemini_prompt_test.py` → `evaluation/week2_outputs.md` | 10 notes and Gemini's output |
| 3 | match Gemini's terms to Student 1's database (rapidfuzz) | `app/symptoms.py` (`load_sider_terms`, `match_term_to_sider`), `scripts/gemini_match_demo.py` → `evaluation/logs/week3_match_demo.txt` | 'I feel dizzy' → 'Dizziness' |
| 4 | `extract_symptoms(text)` with error handling, 25 test notes | `app/symptoms.py`, `tests/test_symptoms.py`, `tests/test_notes.json` | working function, 25 notes |
| 5 | 50 notes, evaluation, accuracy table (extended to 100 notes for the project sheet) | `tests/test_notes.json`, `scripts/gemini_evaluate.py` → `evaluation/results/v1.md` | accuracy table |
| 6 | study mistakes, improve prompt, evaluate again | `app/symptoms.py` (prompt v2), `evaluation/results/v2.md`, `evaluation/accuracy_before_after.md` | before/after table |
| 9 | possible causes per symptom, time and medicines in the note, causes that are not medicines, the supervisor's case | `app/symptom_causes.py`, `app/note_context.py`, `tests/test_symptom_causes.py`, `tests/test_supervisor_case.py` | "slept 3 hours" puts sleep on top; the allergy case |

`extract_symptoms()` returns `{"symptoms", "unmatched", "gemini_terms", "error", "message"}`.
`error` is `null`, `"empty_note"`, `"api_error"` or `"bad_response"`. Student 1's `app/report.py`
uses this for `POST /report` and falls back to `extract_with_dictionary()` when `error` is not `null`.

## Test set

| Notes | Week | What they test |
|---|---|---|
| 1–25 | 4 | one or two symptoms in everyday words; notes with no symptoms; an empty note |
| 26–50 | 5 | harder cases: symptoms that are over, other people's symptoms, worries ("might make my hair fall out"), the disease a drug is taken for, spelling mistakes ("nausous", "hedache"), three symptoms in one note, the same symptom repeated, an instruction hidden in the note |
| 51–100 | 6 | the same kinds of notes, written after the dictionary and prompt v2 were finished |
| 101 | 9 | a real case our supervisor told us about (`"split": "case"`): swelling of the face and body after a new medicine, in someone with an allergy to pollen and bee products |

`expected` uses MedDRA preferred terms, the same names as in our database (`GET /side-effects`).
17 of the 100 notes have no symptom, so wrong extra symptoms are measured too.

**Development and test set.** Notes 1–50 (`"split": "dev"`) were used while building the dictionary
and prompt v2, so both methods are expected to do well on them. Notes 51–100 (`"split": "test"`) were
written afterwards and never used to change the code. Every table shows the two sets separately;
**the test set is the fair comparison of the methods.** Do not change the code or the dictionary
because of a mistake on notes 51–100: that would make the test set a development set.

**Real cases (`"split": "case"`).** Note 101 is kept out of the accuracy tables, so the numbers of the
100 notes stay comparable; `scripts/gemini_evaluate.py --method v2 --ids 101` still runs it.
`tests/test_supervisor_case.py` checks the whole result: the swelling is found, the emergency check
gives a red alert (the app shows the 112 button), and "Allergy to the medicine or an ingredient in it"
is the first possible cause. Limit: the side-effect data has no inactive ingredients, so the app cannot
say that a medicine contains pollen; it puts the allergy first when someone with an allergy gets swollen.

## Run everything (weeks 1-6) with one command

On a computer with the project, after Student 1's setup in `backend/README.md`
(virtual environment, `pip install -r backend/requirements.txt`, `data/sider.db` built):

```
cd backend
$env:GEMINI_API_KEY="your key"        # Windows PowerShell (macOS/Linux: export GEMINI_API_KEY="your key")
python scripts/gemini_run_all.py
```

It runs weeks 1, 2 and 3, then the dictionary, v1 and v2 on all 100 notes, then the comparison,
and saves everything in `backend/evaluation/` (about 210 Gemini calls, roughly 25 minutes).
If it ends with `NOT FINISHED` (usually the free daily quota), run the same command again later:
finished parts are skipped. Never commit the key. Then upload the `evaluation` folder.

## Run it step by step

From the `backend` folder, with `data/sider.db` built and `GEMINI_API_KEY` set:

```
python -m scripts.gemini_evaluate --method dictionary   # keyword method, no Gemini, a few seconds
python -m scripts.gemini_evaluate --method v1           # week 5: weeks 2-5 prompt (~10 min)
python -m scripts.gemini_evaluate --method v2           # week 6: improved prompt  (~10 min)
python -m scripts.gemini_evaluate --compare dictionary v1 v2
```

- The script waits 6 seconds between Gemini calls because the free tier allows about 10 calls a minute.
  With a paid key use `--delay 0`.
- Check a few notes quickly: `--method v2 --ids 27 30 40`.
- Each run saves every answer in `results/<method>.json` and writes `results/<method>.md`:
  the accuracy table and a list of every mistake. `--compare` rebuilds the before/after table
  from these files without calling Gemini again.

Output:

| File | Week | Show at the meeting |
|---|---|---|
| `results/v1.md` | 5 | accuracy table (correct, missed, wrong) |
| `results/v2.md` | 6 | accuracy table after the prompt change |
| `accuracy_before_after.md` | 6 | comparison of dictionary, v1 and v2 on the test set, the development set and all notes |

## Numbers

| Number | Meaning |
|---|---|
| Correct / Missed / Wrong | expected and found / expected but not found / found but not expected |
| Precision | correct ÷ (correct + wrong): of the symptoms we report, how many are right |
| Recall | correct ÷ (correct + missed): of the symptoms in the notes, how many we find |
| F1 | precision and recall in one number |
| Notes fully right | notes with nothing missed and nothing wrong |

For this app a **missed** symptom is worse than a wrong one: the user is not told that a symptom
may be a side effect. So look at recall first.

## Results (15 December 2026)

Run with `scripts/gemini_run_all.py` on the full database (2,080 drugs, 5,113 side-effect names),
model `gemini-3.5-flash-lite`. The full tables and every mistake are in `accuracy_before_after.md`
and `results/`.

**Test set: notes 51-100, not used while developing (the fair comparison)**

| Method | Precision | Recall | F1 |
|---|---|---|---|
| Dictionary | 79.4% | 56.2% | 65.9% |
| Gemini, prompt v1 | 93.9% | 95.8% | 94.8% |
| Gemini, prompt v2 | 100.0% | 97.9% | 98.9% |

**All 100 notes**

| Method | Precision | Recall | F1 | Notes fully right |
|---|---|---|---|---|
| Dictionary | 84.5% | 59.4% | 69.8% | 59/100 |
| Gemini, prompt v1 | 91.3% | 93.1% | 92.2% | 91/100 |
| Gemini, prompt v2 | 99.0% | 99.0% | 99.0% | 98/100 |

What this shows:
- The dictionary is precise but misses almost half of the symptoms: it only knows the exact
  phrases in `DICTIONARY_MAP`. It also fails on the test set where a symptom is denied in a way it
  does not recognise ("has completely cleared up", "worried that … could give me diarrhea").
- Gemini finds almost every symptom, including everyday and misspelled wording.
- On the development set v2 is expected to be better, because it was changed for those notes.
  On the test set, which was not used for that, v2 is also better than v1 (F1 94.8% → 98.9%).
- Limits: 50 test notes are few, and Gemini's answers can change a little between runs, so a
  difference of one or two notes is not meaningful. One person wrote the expected answers.
- When Gemini cannot be used, `POST /report` falls back to the dictionary, which is why the
  dictionary includes the emergency phrases (chest pain, difficulty breathing, allergic reaction).
- 16 December: during app testing Student 1 found phrases the dictionary missed ("feel a bit
  sick", "fever", "bleeding") and a bug: "I was never this tired" was treated as a negation.
  Both were fixed, more common everyday words were added ("nauseous", "vomited", "cough",
  "sleepy", "exhausted", "itching", "sweating", "weak"), and the dictionary was run again
  (the Gemini runs are unchanged). The dictionary numbers above are the new ones.
  - Some of these words also appear in test notes, so the dictionary's test-set numbers are now
    a little optimistic. This only makes the baseline stronger; Gemini is still far better.
  - The new words also show the limits of keywords: "My son has a fever" (note 28) and "My mother
    felt nauseous" (note 71) are counted for the user, and "Nose started bleeding" (note 36)
    becomes Haemorrhage instead of Epistaxis. Gemini gets all three right. The words are kept,
    because for the fallback, finding a symptom matters more than these mistakes.

- 17 December: the dictionary now also uses the emergency rules of `app/red_flags.py` (next section).
  Development notes 41 and 42 are fixed by this; nothing changed on the test set. This run used the names
  expected in the test notes plus the dictionary's own names instead of the full `sider.db`. With that list the
  old code gives exactly the old saved answers, so the numbers can be compared.

## Emergency symptoms: missing wordings and typing mistakes

An emergency symptom must be found without Gemini and without internet. The first version looked for 24 fixed
phrases, so "my chest hurts" or "dificulty breathing" gave no red alert. `app/red_flags.py` and the app's
`lib/logic/red_flag_matcher.dart` now share two kinds of rules:

- pairs of words close together in one sentence part: chest … hurts, can't … breathe, tongue … swollen;
- fixed phrases ("out of breath", "allergic reaction").

Words of 5-7 letters may have one typing mistake, longer ones two. Short words must be exact, because "can" and
"cant" mean the opposite.

`tests/red_flag_notes.json` has 72 notes and is run against both versions:

| | Emergency notes found | Other notes left quiet |
|---|---|---|
| Before (24 phrases) | 8 of 51 | 21 of 21 |
| Now | 51 of 51 | 21 of 21 |

These notes were written together with the rules, so this shows what was fixed, not how well new notes will do.
Known limits: "no chest pain" and other people's symptoms still give a red alert in the app (on purpose, the safe
side), only English is understood, and only the three groups chest pain, breathing and severe allergy are covered.
Stroke signs, fainting, heavy bleeding or thoughts of suicide give no red alert.

## Week 6: the mistakes of prompt v1 and what changed in v2

`v1` is kept unchanged in `app/symptoms.py` (`SYSTEM_INSTRUCTION_V1`) so the comparison is fair.
`v2` (`SYSTEM_INSTRUCTION_V2`) is the default. To go back to v1 without changing code, set
`GEMINI_PROMPT_VERSION=v1`.

v1 already handled negation, other people's symptoms, symptoms that are over and hidden
instructions correctly (notes 23-29, 45, 48, 53, 71-74, 98, 99). Its real mistakes were these:

| v1 mistake (`results/v1.md`) | Notes | Change in v2 |
|---|---|---|
| Not the standard preferred term: "Oedema", "Face oedema", "Flushing", "Nervousness" + "Feeling jittery", "Initial insomnia" + "Middle insomnia" | 17, 41, 43, 47, 97 | list of the preferred terms to use (Oedema peripheral, Swelling face, Hot flush, Anxiety, Insomnia, …) |
| Two symptoms in one phrase, one missed: "itchy red hives" → only Urticaria | 8 | rule + example: split into Pruritus and Urticaria |
| The same symptom twice under two names: "Nasal congestion" + "Nasal obstruction" | 44 | rule: each symptom once |
| The disease the drug is taken for: "ibuprofen for my period pain" → Dysmenorrhoea | 93 | rule + example: leave out the disease the medicine is for |
| Symptom missed: "Chest pain when I breathe deeply" | 88 | (fixed in v2 without a specific rule) |

Code changes that help both prompts: Student 1's `to_preferred_term` (`scripts/meddra_synonyms.py`)
maps US spelling, word order and synonyms ("Blurred vision", "Peripheral edema", "Fever"), and
`DICTIONARY_MAP` is used when Gemini's term is not a database name ("drowsy").

**Mistakes v2 still makes:**
- Note 44 "Stuffy nose all day, can't breathe through it": also reports Dyspnoea. Arguably
  defensible, since the writer says they cannot breathe; it is counted as wrong.
- Note 96 "I think I'm having an allergic reaction to the new tablet": Hypersensitivity missed.
  The rule "leave out worries and hypotheticals" was probably applied to "I think". This is in
  the test set, so the prompt was deliberately **not** changed for it (that would make the test
  set unfair). For the app this matters: an allergic reaction is a red-flag symptom, and the
  keyword dictionary (which would find it) is only used when Gemini fails. A possible improvement
  for later: always add the dictionary's red-flag phrases to Gemini's result.

Do not change the test notes or the prompt because of a mistake on notes 51-100.

## Tests

`tests/test_symptoms.py` also checks the evaluation without Gemini: the test notes file
(100 notes, ids 1–100, dev and test sets), the scoring numbers, the prompt version switch and the reports written
with a fake Gemini. `python -m pytest` from the `backend` folder.
