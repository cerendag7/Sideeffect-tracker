# SideEffect Tracker — Backend

REST API that answers: *are the symptoms in my diary known side effects of my medicines?*
Data: SIDER 4.1 and OnSIDES v3.1.1 (side effects on drug labels) and openFDA (adverse-event reports). See [DATA.md](DATA.md).

> Educational prototype, not medical advice.

## Run it

Tested with Python 3.12. From the project root, once:

```
python -m venv .venv
.venv\Scripts\activate            # Windows (macOS/Linux: source .venv/bin/activate)
pip install -r backend/requirements.txt
python backend/scripts/download_sider.py
python backend/scripts/download_onsides.py
python backend/scripts/build_db.py
```

Then start the server from the `backend` folder:

```
cd backend
uvicorn app.main:app --reload
```

Open <http://127.0.0.1:8000/docs> to try every endpoint in the browser.
From the Android emulator the server is at `http://10.0.2.2:8000`.
For a real phone on the same Wi-Fi, start it with `uvicorn app.main:app --host 0.0.0.0` and use the computer's IP address.

Environment variables (never commit their values):

| Variable | Needed for | Without it |
|---|---|---|
| `GEMINI_API_KEY` | `POST /report` symptom extraction with Gemini (free key: <https://aistudio.google.com/apikey>) | `/report` still works with simple keyword matching and says so in `note.warning` |
| `GEMINI_MODEL` | another Gemini model | `gemini-3.5-flash-lite` (`gemini-2.5-flash` is closed to new users) |
| `GEMINI_PROMPT_VERSION` | `v1` to use the older prompt (see `evaluation/README.md`) | `v2`, the improved prompt |
| `OPENFDA_API_KEY` | more than 1,000 openFDA requests per day (free at open.fda.gov) | works, within that limit |

Set a variable in the same terminal, before `uvicorn`: `$env:GEMINI_API_KEY="..."` on Windows
PowerShell, `export GEMINI_API_KEY="..."` on macOS/Linux. It is gone when the terminal closes.

## Tests

From the `backend` folder:

```
python -m pytest
```

The tests use a small database written in `tests/conftest.py` and never call openFDA or Gemini,
so they need no data files, no keys and no internet.

## Endpoints

Drug names: upper/lower case and small spelling mistakes are accepted (`Aspirn` → `aspirin`).
Symptom names: must be side-effect names from our database (from `GET /side-effects`); case does not matter.

### `GET /`

Checks that the server is running: `{"status": "ok", "docs": "/docs"}`.

### `GET /drugs?search=asp&limit=20`

Drug names starting with `search`, for the medicine search box. `limit` is 1–100.
Each drug is listed once, under its US name; European names are found too
(`search=parac` → `["acetaminophen"]`, `search=salbut` → `["albuterol"]`). See `app/drug_aliases.py`.

```json
["aspirin"]
```

### `GET /drugs/{name}/side-effects`

Known side effects of one drug (SIDER and OnSIDES merged), most frequent first. `frequency` fields are `null` when the label gives none
(OnSIDES has no frequencies). `boxed_warning` is `true` when the side effect is in the label's boxed warning, the most serious kind.
`sources` says which database lists it.

```json
{
  "query": "Aspirn",
  "drug": "aspirin",
  "count": 87,
  "side_effects": [
    {"side_effect": "Acidosis", "frequency": null, "freq_lower": null, "freq_upper": null,
     "boxed_warning": false, "sources": ["SIDER"]}
  ]
}
```

Not found → **404**:

```json
{"detail": {"message": "Drug 'insulin' not found",
            "suggestions": ["insulin aspart", "insulin lispro", "insulin detemir"]}}
```

### `GET /side-effects`

All 4,190 side-effect names (MedDRA preferred terms). Symptom extraction maps the user's words to these.

```json
["5'nucleotidase increased", "AIDS dementia complex", "Abasia", "..."]
```

### `POST /check`

Which symptoms are known side effects of which medicines.

Request:

```json
{"medicines": ["Aspirn", "omeprazole", "xyz"],
 "symptoms": ["nausea", "Headache", "I feel sad"]}
```

Response:

```json
{
  "medicines": [{"query": "Aspirn", "drug": "aspirin"},
                {"query": "omeprazole", "drug": "omeprazole"}],
  "unknown_medicines": [{"query": "xyz", "suggestions": []}],
  "results": [
    {"symptom": "Nausea", "known_term": true, "is_known_side_effect": true,
     "matches": [
       {"drug": "aspirin", "frequency": null, "freq_lower": null, "freq_upper": null, "boxed_warning": false, "fda_reports": 28623},
       {"drug": "omeprazole", "frequency": "common", "freq_lower": 0.01, "freq_upper": 1.0, "boxed_warning": false, "fda_reports": 22280}
     ]},
    {"symptom": "Headache", "known_term": true, "is_known_side_effect": true,
     "matches": [{"drug": "omeprazole", "frequency": "common", "freq_lower": 0.01, "freq_upper": 1.0, "boxed_warning": false, "fda_reports": 16742}]},
    {"symptom": "I feel sad", "known_term": false, "is_known_side_effect": false, "matches": []}
  ]
}
```

| Field | Meaning |
|---|---|
| `known_term` | `false`: the symptom is not a side-effect name in our database (map it with `GET /side-effects` first) |
| `is_known_side_effect` | at least one of the medicines lists this symptom on its label |
| `frequency` | as on the label: `"21%"`, `"common"`, `"rare"`, `"postmarketing"`, … or `null` |
| `freq_lower`, `freq_upper` | the same as numbers from 0 to 1 |
| `boxed_warning` | `true`: in the boxed warning of this drug's label (OnSIDES), the app should show it as serious |
| `fda_reports` | FDA reports mentioning this drug and this reaction; `null` if openFDA was unreachable. A report can list several drugs, so this is not proof of cause. |

The first `/check` for a new drug–symptom pair takes 1–4 seconds (openFDA); answers are cached in `data/openfda_cache.db`.

### `POST /report`

The full app flow: a diary note goes in, the report comes out. The symptoms in the note are found
with Student 2's `extract_symptoms` (Gemini, then matched to our side-effect names), then checked exactly like `POST /check`.

Request:

```json
{"medicines": ["omeprazole", "aspirin"],
 "note": "Since this morning I feel dizzy and a bit sick, and my head hurts. No rash."}
```

Response: the same fields as `POST /check`, plus `note`:

```json
{
  "note": {
    "text": "Since this morning I feel dizzy and a bit sick, and my head hurts. No rash.",
    "method": "gemini",
    "symptoms": ["Dizziness", "Nausea", "Headache"],
    "unmatched": [],
    "warning": null
  },
  "medicines": [...], "unknown_medicines": [...],
  "results": [
    {"symptom": "Dizziness", "known_term": true, "is_known_side_effect": true,
     "matches": [{"drug": "omeprazole", "frequency": "2.8%", "freq_lower": 0.028, "freq_upper": 0.028, "boxed_warning": false, "fda_reports": 14188},
                 {"drug": "aspirin", "frequency": null, "freq_lower": null, "freq_upper": null, "boxed_warning": false, "fda_reports": 23326}]}
  ]
}
```

| Field | Meaning |
|---|---|
| `note.method` | `"gemini"`, or `"dictionary"` when Gemini could not be used (no key, network, quota, bad answer) and simple keyword matching was used instead |
| `note.symptoms` | side-effect names found in the note; negated ones ("no rash") are left out |
| `note.unmatched` | symptoms Gemini found that are not in our side-effect list (not checked) |
| `note.warning` | why the fallback was used; `null` normally |

Empty note → **400** `{"detail": {"message": "Diary note is empty."}}`.

### Errors

| Status | When |
|---|---|
| 400 | `POST /report` with an empty note |
| 404 | drug not found (with suggestions) |
| 422 | request body has the wrong shape (FastAPI explains which field) |
| 503 | `data/sider.db` has not been built yet (the message says which scripts to run) |

## Files

| File | What it does |
|---|---|
| `app/main.py` | FastAPI endpoints |
| `app/sider.py` | database queries (SIDER + OnSIDES merged by name), fuzzy drug name matching |
| `app/drug_aliases.py` | other names of a drug (paracetamol → acetaminophen, salbutamol → albuterol) |
| `app/openfda.py` | openFDA report counts with cache |
| `app/check.py` | medicines + symptoms → known side effects |
| `app/report.py` | diary note → symptoms (Student 2's module) → report |
| `app/symptoms.py` | symptom extraction: Gemini, keyword dictionary fallback, matching to our side-effect names (Student 2) |
| `scripts/download_sider.py` | downloads SIDER, rebuilds drug names from PubChem |
| `scripts/download_onsides.py` | downloads the OnSIDES data release |
| `scripts/build_db.py` | builds `data/sider.db` from SIDER and OnSIDES |
| `scripts/meddra_synonyms.py` | maps OnSIDES terms ("Bleeding") to MedDRA preferred terms ("Haemorrhage"); also used by `app/symptoms.py` |
| `scripts/gemini_*.py` | Student 2: first Gemini call, prompt test, matching demo, evaluation (`gemini_run_all.py` runs them all) |
| `evaluation/` | Student 2: accuracy of the dictionary and Gemini methods on 100 notes, and the mistakes |
| `tests/` | `test_api.py`, `test_openfda.py`, `test_meddra_synonyms.py` (backend), `test_symptoms.py` and `test_notes.json` (Student 2) |
