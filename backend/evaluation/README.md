# Symptom extraction — Student 2 (weeks 1–6)

How well does `extract_symptoms()` (`app/symptoms.py`) find the symptoms in a diary note?
We test it on 50 hand-labelled notes in [`tests/test_notes.json`](../tests/test_notes.json).

## Student 2 files and weeks

All scripts run from the `backend` folder, e.g. `python scripts/gemini_hello.py`.

| Week | Task | File | Show at the meeting |
|---|---|---|---|
| 1 | first Gemini call | `scripts/gemini_hello.py` | script running live |
| 2 | prompt that returns symptoms as JSON, 10 notes | `app/symptoms.py` (prompt), `scripts/gemini_prompt_test.py` → `evaluation/week2_outputs.md` | 10 notes and Gemini's output |
| 3 | match Gemini's terms to Student 1's database (rapidfuzz) | `app/symptoms.py` (`load_sider_terms`, `match_term_to_sider`), `scripts/gemini_match_demo.py` | 'I feel dizzy' → 'Dizziness' |
| 4 | `extract_symptoms(text)` with error handling, 25 test notes | `app/symptoms.py`, `tests/test_symptoms.py`, `tests/test_notes.json` | working function, 25 notes |
| 5 | 50 notes, evaluation, accuracy table | `tests/test_notes.json`, `scripts/gemini_evaluate.py` → `evaluation/results/v1.md` | accuracy table |
| 6 | study mistakes, improve prompt, evaluate again | `app/symptoms.py` (prompt v2), `evaluation/results/v2.md`, `evaluation/accuracy_before_after.md` | before/after table |

`extract_symptoms()` returns `{"symptoms", "unmatched", "gemini_terms", "error", "message"}`.
`error` is `null`, `"empty_note"`, `"api_error"` or `"bad_response"`. Student 1's `app/report.py`
uses this for `POST /report` and falls back to `extract_with_dictionary()` when `error` is not `null`.

## Test set

| Notes | Week | What they test |
|---|---|---|
| 1–25 | 4 | one or two symptoms in everyday words; notes with no symptoms; an empty note |
| 26–50 | 5 | harder cases: symptoms that are over, other people's symptoms, worries ("might make my hair fall out"), the disease a drug is taken for, spelling mistakes ("nausous", "hedache"), three symptoms in one note, the same symptom repeated, an instruction hidden in the note |

`expected` uses MedDRA preferred terms, the same names as in our database (`GET /side-effects`).

## Run it

From the `backend` folder, with `data/sider.db` built and `GEMINI_API_KEY` set:

```
python -m scripts.gemini_evaluate --method dictionary   # keyword method, no Gemini, a few seconds
python -m scripts.gemini_evaluate --method v1           # week 5: weeks 2-5 prompt (~5 min)
python -m scripts.gemini_evaluate --method v2           # week 6: improved prompt  (~5 min)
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
| `accuracy_before_after.md` | 6 | before/after accuracy table |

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

## Week 6: what changed in prompt v2

`v1` is kept unchanged in `app/symptoms.py` (`SYSTEM_INSTRUCTION_V1`) so the comparison is fair.
`v2` (`SYSTEM_INSTRUCTION_V2`) is the default now. To go back to v1 without changing code, set
`GEMINI_PROMPT_VERSION=v1`.

| Mistake type | Example note | Change in v2 |
|---|---|---|
| Symptom that is over counted | 27 "Yesterday's nausea is gone…" | rule + example: leave out symptoms that went away |
| Other person's symptom counted | 28 "My son has a fever…" | rule + example |
| Worry or question counted | 29 "…might make my hair fall out" | rule: leave out worries, questions, hypotheticals |
| Disease the drug is for counted | 26 "metformin for my diabetes" | rule + example |
| Two symptoms in one phrase, one missed | 8 "itchy red hives" | rule + example: split into Pruritus and Urticaria |
| Non-MedDRA name, not matched | "Sweating", "Sleepiness" | list of preferred terms in British spelling (`Diarrhoea`, `Dyspnoea`) |
| US spelling, word order or another name, not matched | "Blurred vision", "Peripheral edema", "Fever" | code: `extract_symptoms` also uses Student 1's `to_preferred_term` (`scripts/meddra_synonyms.py`), the same rules used for the drug labels |
| Everyday phrase not matched | `phrase` "drowsy", guess not a database name | code: `extract_symptoms` now also looks the phrase up in `DICTIONARY_MAP` |

After running v1, read the **Mistakes** section in `results/v1.md`. If a mistake type is not in
this table, add a rule or an example for it to `SYSTEM_INSTRUCTION_V2`, run v2 again and write it here.
Do not change the test notes to match the model's answers.

## Tests

`tests/test_symptoms.py` also checks the evaluation without Gemini: the test notes file
(50 notes, ids 1–50), the scoring numbers, the prompt version switch and the reports written
with a fake Gemini. `python -m pytest` from the `backend` folder.
