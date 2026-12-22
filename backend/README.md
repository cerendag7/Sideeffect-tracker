# SideEffect Tracker — Backend

REST API that answers: *are the symptoms in my diary known side effects of my medicines?*
It also warns about interactions, allergies and diseases, reads medicine boxes (barcode and DataMatrix code),
keeps track of stock and expiry, and makes a PDF report for the doctor and an emergency card.
Data: SIDER 4.1 and OnSIDES v3.1.1 (side effects on drug labels), openFDA (adverse-event reports and drug labels)
and the TİTCK list of Turkish medicines. See [DATA.md](DATA.md).

> Educational prototype, not medical advice.

## Run it

Tested with Python 3.12. From the project root, once:

```
python -m venv .venv
.venv\Scripts\activate            # Windows (macOS/Linux: source .venv/bin/activate)
pip install -r backend/requirements.txt
python backend/scripts/download_sider.py
python backend/scripts/download_onsides.py
python backend/scripts/download_titck.py     # Turkish medicines: barcodes and brand names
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

The tests use a small database and short made-up drug labels written in `tests/conftest.py`
and never call openFDA or Gemini, so they need no data files, no keys and no internet.

## Endpoints

Drug names: upper/lower case and small spelling mistakes are accepted (`Aspirn` → `aspirin`),
and so are Turkish brand and ingredient names (`Parol` → `acetaminophen`, `varfarin` → `warfarin`).
Symptom names: must be side-effect names from our database (from `GET /side-effects`); case does not matter.

### `GET /`

Checks that the server is running: `{"status": "ok", "docs": "/docs"}`.

### `GET /drugs?search=asp&limit=20`

Drug names starting with `search`, for the medicine search box. `limit` is 1–100.
Each drug is listed once, under its US name; European names are found too
(`search=parac` → `["acetaminophen"]`, `search=salbut` → `["albuterol"]`). See `app/drug_aliases.py`.
Turkish brands are found too (`search=parol` → `["acetaminophen"]`).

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

All 5,113 side-effect names (MedDRA preferred terms). Symptom extraction maps the user's words to these.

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

### `GET /barcode/{barcode}`

The Turkish medicine with this barcode (the 13 digits under the barcode on the box; a 14-digit GTIN is accepted too).

```json
{"barcode": "8699508010752", "product": "ONADRON 0.75 MG TABLET, 100 TABLET", "brand": "onadron",
 "atc": "H02AB02", "ingredients_turkish": "dekzametazon",
 "ingredients": [{"turkish": "dekzametazon", "drug": "dexamethasone", "in_side_effect_database": true}]}
```

`drug` is the English name to use with the other endpoints (`null` if we could not find one);
`in_side_effect_database` says whether `/drugs/{name}/side-effects` knows it. Unknown barcode → **404**.

### `POST /scan`

What the phone's camera read on the box: the square code (GS1 DataMatrix) or a plain barcode.

```json
{"code": "(01)08699508010752(21)ABC123(17)280131(10)LOT42"}
```

```json
{"gtin": "08699508010752", "barcode": "8699508010752", "serial": "ABC123", "batch": "LOT42",
 "expiry": "2028-01-31", "expired": false, "days_to_expiry": 409,
 "product": {"product": "ONADRON 0.75 MG TABLET, 100 TABLET", "...": "same as GET /barcode"}}
```

All forms a scanner gives are accepted: with brackets, with the invisible GS separators (ASCII 29), or without them.
An expiry day of `00` means the last day of the month. Unreadable code → **400**. See `app/datamatrix.py`.

### `POST /safety`

Interaction, double medicine, allergy and disease warnings. Medicines may be US, European or Turkish names; allergies and diseases are understood in English (common Turkish words work too).

```json
{"medicines": ["Coraspin", "warfarin", "Augmentin", "Nurofen", "Apranax"],
 "allergies": ["penicillin"],
 "conditions": ["asthma", "pregnant"]}
```

```json
{
  "medicines": [{"query": "Coraspin", "drugs": ["aspirin"]},
                {"query": "Augmentin", "drugs": ["amoxicillin", "clavulanate"]}, "..."],
  "unknown_medicines": [],
  "interactions": [
    {"drugs": ["aspirin", "warfarin"], "severity": "interaction",
     "evidence": [{"label_of": "warfarin", "section": "drug_interactions", "mentions": "antiplatelet",
                   "text": "…Antiplatelet Agents aspirin, cilostazol, clopidogrel, …"}]}
  ],
  "doubles": [{"type": "same_class", "name": "NSAIDs", "drugs": ["ibuprofen", "naproxen"]}],
  "allergy_alerts": [{"allergy": "penicillin", "drug": "amoxicillin", "type": "same_group",
                      "message": "amoxicillin belongs to the penicillins.", "evidence": ["..."]}],
  "condition_alerts": [{"condition": "pregnant", "matched": "pregnancy", "drug": "warfarin",
                        "severity": "contraindicated", "evidence": ["..."]}],
  "unrecognized": {"allergies": [], "conditions": []},
  "labels": {"aspirin": "found", "warfarin": "found", "...": "..."},
  "disclaimer": "Based on US drug labels (openFDA) and the Turkish medicine list (TİTCK). ..."
}
```

| Field | Meaning |
|---|---|
| `interactions` | two medicines whose US labels mention each other, or each other's drug class ("NSAIDs" in the warfarin label for ibuprofen) |
| `severity` | `contraindicated` (label: do not use) > `boxed_warning` > `interaction` / `warning` (label mentions it). Lists are sorted most serious first. |
| `evidence` | the label sentence, so the app can show *why* |
| `doubles` | `same_ingredient` (Parol + Minoset are both paracetamol; `medicines` lists what the user wrote) or `same_class` (two NSAIDs, two blood thinners, …). Both have `name` and `drugs`. |
| `allergy_alerts.type` | `is_allergen` (the medicine itself), `same_group` (penicillin → amoxicillin), `related_group` (penicillin → cephalosporins), `label` (the label's allergy warning mentions it) |
| `unrecognized` | allergies and diseases we have no rule for; the app can say so |
| `labels` | per drug: `found`, `no_label` (openFDA has none), `unavailable` (openFDA could not be reached; no warnings for it) |

Known diseases: asthma, kidney, liver, heart failure, high blood pressure, diabetes, stomach ulcer, glaucoma,
epilepsy, bleeding disorder, heart rhythm, myasthenia gravis, G6PD, depression, thyroid, prostate, pregnancy, breastfeeding
(Turkish and English words, see `CONDITIONS` in `app/safety.py`).
The first check of a new drug takes 1–3 seconds (openFDA); labels are cached in `data/openfda_cache.db`.
A label that mentions nothing is **not** proof that a combination is safe.

### `POST /stock`

Days left, refill reminder and expiry of each box. The phone keeps the numbers; the server only calculates.

```json
{"items": [{"medicine": "Parol", "pills_left": 10, "daily_dose": 3,
            "datamatrix": "(01)08699508010752(21)A1(17)270105(10)L1"}]}
```

```json
[{"medicine": "Parol", "pills_left": 10, "daily_dose": 3, "days_left": 3, "runs_out_on": "2026-12-21",
  "refill_soon": true, "expiry": "2027-01-05", "expired": false, "expires_soon": true,
  "expires_before_finished": false, "serial": "A1", "batch": "L1",
  "product": "ONADRON 0.75 MG TABLET, 100 TABLET",
  "warnings": ["Only 3 day(s) left: buy more soon.", "This box expires on 2027-01-05.",
               "The scanned box is ONADRON 0.75 MG TABLET, 100 TABLET, not Parol."]}]
```

`refill_soon`: 7 days or less. `expires_soon`: within 30 days. `expiry` can also be sent directly instead of a DataMatrix code.

### `POST /report/pdf`

A PDF to show the doctor (`application/pdf`). The app sends the diary it keeps; nothing is stored on the server.

```json
{"patient": {"name": "Jane Doe", "birth_year": 1958, "sex": "female",
             "allergies": ["penicillin"], "conditions": ["asthma"]},
 "medicines": ["Coraspin", "warfarin"],
 "entries": [{"date": "2026-12-10", "note": "My gums bleed when I brush my teeth", "symptoms": ["Gingival bleeding"]}]}
```

`symptoms` of each entry are the ones `POST /report` found for that note. The PDF has: patient, medicines
(name as typed + active ingredient), symptoms that are known side effects (label frequency, boxed warning,
FDA reports, days noted), safety warnings (as `POST /safety`) and the diary.

### `POST /emergency-card` and `POST /emergency-card/pdf`

```json
{"name": "Jane Doe", "birth_date": "1958-03-02", "blood_type": "A Rh+",
 "allergies": ["penicillin"], "conditions": ["diabetes"], "medicines": ["Coraspin", "warfarin", "Lantus"],
 "emergency_contacts": [{"name": "John Doe", "relation": "son", "phone": "0532 000 00 00"}],
 "notes": "Heart valve surgery 2019"}
```

The JSON version returns the card with `medicines[].label` (`"Coraspin (aspirin)"`), `critical_warnings` for
paramedics (`"Anticoagulant: bleeding risk (warfarin)"`, `"Insulin: risk of low blood sugar (insulin glargine)"`, …)
and `emergency_number` `"112"`. The `/pdf` version returns the card as an A6 PDF to print and carry.

### Errors

| Status | When |
|---|---|
| 400 | `POST /report` with an empty note; `POST /scan` with a code that cannot be read |
| 404 | drug not found (with suggestions); barcode not in the TİTCK list |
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
| `app/turkish.py` | Turkish medicines: barcode, brand and Turkish ingredient lookups |
| `app/datamatrix.py` | reads the square code (GS1 DataMatrix) on medicine boxes |
| `app/labels.py` | drug label sections from openFDA, with cache |
| `app/safety.py` | interaction, double medicine, allergy and disease warnings |
| `app/stock.py` | days left, refill and expiry |
| `app/pdf_report.py` | doctor's PDF report and emergency card (fpdf2) |
| `app/symptoms.py` | symptom extraction: Gemini, keyword dictionary fallback, matching to our side-effect names (Student 2) |
| `scripts/download_sider.py` | downloads SIDER, rebuilds drug names from PubChem |
| `scripts/download_onsides.py` | downloads the OnSIDES data release |
| `scripts/download_titck.py` | downloads the TİTCK medicine list and the English names of its ATC codes (RxNav) |
| `scripts/titck.py` | reads the TİTCK list, finds brands and the English name of each Turkish ingredient |
| `scripts/build_db.py` | builds `data/sider.db` from SIDER, OnSIDES and the TİTCK list |
| `scripts/meddra_synonyms.py` | maps OnSIDES terms ("Bleeding") to MedDRA preferred terms ("Haemorrhage"); also used by `app/symptoms.py` |
| `scripts/gemini_*.py` | Student 2: first Gemini call, prompt test, matching demo, evaluation (`gemini_run_all.py` runs them all) |
| `evaluation/` | Student 2: accuracy of the dictionary and Gemini methods on 100 notes, and the mistakes |
| `tests/` | `test_api.py`, `test_openfda.py`, `test_meddra_synonyms.py`, `test_turkish.py`, `test_datamatrix.py`, `test_safety.py`, `test_stock_pdf.py` (backend), `test_symptoms.py` and `test_notes.json` (Student 2) |
