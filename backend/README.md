# SideEffect Tracker — Backend

REST API that answers: *are the symptoms in my diary known side effects of my medicines?*
It also warns about interactions, allergies, diseases and pregnancy, checks whether the dates of a symptom
and a medicine fit, suggests medicines that can cause a symptom ("Did you forget a medicine?"), keeps track of
stock and expiry, and makes a PDF report for the doctor and an emergency card.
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
python backend/scripts/download_titck.py     # Turkish medicines: brand names and ingredients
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

### Medicines: name or name with dates

Every endpoint that takes `medicines` accepts plain names **or** objects with how the medicine is taken
(the app's question "How long will you take it?"):

```json
["omeprazole",
 {"name": "Coraspin",  "type": "regular",      "start_date": "2026-06-01"},
 {"name": "Parol",     "type": "until_better", "start_date": "2026-12-24"},
 {"name": "Augmentin", "type": "set_days",     "start_date": "2026-12-10", "days": 7}]
```

| Field | Meaning |
|---|---|
| `type` | `regular` (Regularly), `until_better` (Until I feel better), `set_days` (For a set number of days) |
| `start_date` | first day |
| `end_date` | last day; for `set_days` it is calculated from `days` (`2026-12-10` + 7 days → `2026-12-16`); for `until_better` the app sends it when the user marks the medicine finished |

Answers list each medicine with `type`, `start_date`, `end_date` and `status`: `active`, `finished`
(end date passed: the app shows "Finished") or `not_started`; all `null` for a plain name.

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

**Dates and the timing rule.** Send `note_date` (default: today) and medicines with dates. Each match gets `timing`:

```json
"timing": {"status": "after_end", "fits": false, "days": 10,
           "message": "Noted 10 days after you finished Augmentin, so Augmentin is unlikely to be the cause."}
```

| `timing.status` | When | `fits` |
|---|---|---|
| `while_taking` | between the start and end date (`days` = day of taking it, day 1 = start) | `true` |
| `after_end_recent` | 1–3 days after the last dose (side effects can last a few days) | `true` |
| `after_end` | more than 3 days after the last dose | `false` |
| `before_start` | before the first dose: cannot be the cause | `false` |
| `unknown` | no dates | `null` |

`possible_cause` (per symptom) is `true` when at least one medicine with this side effect fits the dates
(or has no dates). Each match also has `fda_level` / `fda_text`, the FDA count in words:
`"Often reported"` (at least 1 in 100 FDA reports about the medicine mention it), `"Rarely reported"`
or `"Not reported to the FDA"`. The raw `fda_reports` number is still there.

Empty note → **400** `{"detail": {"message": "Diary note is empty."}}`.

### `GET /side-effects/{symptom}/drugs?limit=10&exclude=...`

"Did you forget a medicine?": widely used medicines whose label lists this symptom, most often reported
to the FDA together with it first. Medicines the user already takes are left out (`exclude`, repeat it
for each medicine; any name the other endpoints accept). `limit` is 1–50.

`/side-effects/Headache/drugs?limit=3&exclude=Parol`

```json
{"symptom": "Headache", "source": "openfda",
 "drugs": [{"name": "levothyroxine", "reports": 28340, "fda_level": "often", "fda_text": "Often reported", "frequency": null},
           {"name": "prednisone", "reports": 24627, "fda_level": "often", "fda_text": "Often reported", "frequency": null},
           {"name": "aspirin", "reports": 20799, "fda_level": "often", "fda_text": "Often reported", "frequency": null}]}
```

The list comes from about 130 widely used medicines (`COMMON_DRUGS` in `app/symptom_drugs.py`).
`source` is `"labels"` when openFDA could not be reached: then they are sorted by label frequency and
`reports` is `null`. Not a side-effect name → **404**. A report lists every medicine the patient took,
so a high number does not prove the medicine caused the symptom.

### `GET /possible-causes`

General possible causes of a symptom in three categories, the same for every symptom (not a diagnosis).
The app shows them in "Other possible causes", and alone when Gemini cannot make symptom-specific causes.

```json
{"categories": [{"category": "medicines", "title": "Medicines", "causes": ["A new medicine, or a new dose of an old one", "..."]},
                {"category": "health", "title": "Health", "causes": ["An infection such as a cold or the flu", "..."]},
                {"category": "daily_life", "title": "Daily life", "causes": ["Not enough sleep", "Stress or worry", "..."]}],
 "note": "Symptoms can have many causes. ..."}
```

### `POST /safety`

Interaction, double medicine, allergy, disease and pregnancy warnings. Medicines may be US, European or Turkish names; allergies and diseases are understood in English (common Turkish words work too).

```json
{"medicines": ["Coraspin", "warfarin", "Augmentin", "Nurofen", "Apranax"],
 "allergies": ["penicillin", "bee products"],
 "conditions": ["asthma"],
 "pregnant": true, "breastfeeding": false}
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
  "condition_alerts": [{"condition": "asthma", "matched": "asthma", "drug": "ibuprofen",
                        "severity": "warning", "evidence": ["..."]}],
  "pregnancy": {"pregnant": true, "breastfeeding": false},
  "pregnancy_alerts": [{"status": "pregnant", "drug": "warfarin", "severity": "contraindicated",
                        "message": "The warfarin label says not to use it during pregnancy.", "evidence": ["..."]}],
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
| `interactions` (2) | two ingredients of one medicine (amoxicillin and clavulanate in Augmentin) are not compared with each other |
| `doubles` | `same_ingredient` (Parol + Minoset are both paracetamol; `medicines` lists what the user wrote) or `same_class` (two NSAIDs, two blood thinners, …). Both have `name` and `drugs`. |
| `allergy_alerts.type` | `is_allergen` (the medicine itself), `same_group` (penicillin → amoxicillin), `related_group` (penicillin → cephalosporins), `label` (the label's allergy warning mentions it), `ingredient` (the medicine contains it: propolis for "bee products"), `related_ingredient` (it contains something that can contain it: propolis for "pollen") |
| `pregnancy_alerts` | with `pregnant` / `breastfeeding` (or "pregnant", "hamile", "emziriyorum" among the conditions). `severity`: `contraindicated` (do not use), `boxed_warning`, `warning` (avoid, risk to the baby), `info` (the label has advice: ask your doctor). From the label's contraindications, boxed warning, warnings and its pregnancy / nursing sections. |
| `unrecognized` | allergies and diseases we have no rule for; the app can say so |
| `labels` | per drug: `found`, `no_label` (openFDA has none), `unavailable` (openFDA could not be reached; no warnings for it) |

Known diseases: asthma, kidney, liver, heart failure, high blood pressure, diabetes, stomach ulcer, glaucoma,
epilepsy, bleeding disorder, heart rhythm, myasthenia gravis, G6PD, depression, thyroid, prostate
(Turkish and English words, see `CONDITIONS` in `app/safety.py`). Pregnancy and breastfeeding have their own check.
Allergies to what a medicine contains: bee products (propolis, royal jelly, bee pollen, beeswax, honey) and pollen,
found in the TİTCK ingredient list and the label's active and inactive ingredients (`INGREDIENT_ALLERGIES`).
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
{"patient": {"name": "Jane Doe", "birth_year": 1958, "sex": "female", "blood_type": "A Rh+",
             "pregnant": false, "breastfeeding": false,
             "allergies": ["penicillin"], "conditions": ["asthma"]},
 "medicines": [{"name": "Coraspin", "type": "regular", "start_date": "2026-06-01"}, "warfarin"],
 "entries": [{"date": "2026-12-10", "note": "My gums bleed when I brush my teeth", "symptoms": ["Gingival bleeding"]}],
 "include": {"patient": true, "medicines": true, "side_effects": true, "safety": true,
             "diary": true, "diary_notes": true}}
```

`include` is what the user chose on the "What goes into the report?" screen; a part set to `false` is left
out (`diary_notes: false` keeps the diary's dates and symptoms but not the note text). All parts are in by default.

`symptoms` of each entry are the ones `POST /report` found for that note. The PDF ("SideTrace: side-effect
report for the doctor") has: a red line on top when an emergency symptom was noted (chest pain, breathing
problems, severe allergic reaction), patient (blood type; pregnancy on its own line, not under diseases),
medicines (name as typed, active ingredient, how taken and dates), symptoms that are known side effects
(label frequency, only when the label gives one; boxed warning; "Often reported" / "Rarely reported";
days noted; emergency symptoms marked), safety warnings (as `POST /safety`, pregnancy included) and the diary.

### `POST /emergency-card` and `POST /emergency-card/pdf`

```json
{"name": "Jane Doe", "birth_date": "1958-03-02", "blood_type": "A Rh+",
 "allergies": ["penicillin"], "conditions": ["diabetes"], "pregnant": false, "breastfeeding": false,
 "medicines": ["Coraspin", "warfarin", "Lantus"],
 "emergency_contacts": [{"name": "John Doe", "relation": "son", "phone": "0532 000 00 00"}],
 "notes": "Heart valve surgery 2019"}
```

The JSON version returns the card with `medicines[].label` (`"Coraspin (aspirin)"`), `critical_warnings` for
paramedics (`"Anticoagulant: bleeding risk (warfarin)"`, `"Insulin: risk of low blood sugar (insulin glargine)"`, …)
and `emergency_number` `"112"`. With `pregnant` / `breastfeeding` (or those words among the conditions, which are
then taken out of `conditions`) the card has `"pregnancy": "Pregnant"` (or `"Breastfeeding"`, `"Pregnant and
breastfeeding"`; `null` otherwise) and a bold Pregnancy line. The `/pdf` version returns the card as an A6 PDF to print and carry.

### Errors

| Status | When |
|---|---|
| 400 | `POST /report` with an empty note |
| 404 | drug not found (with suggestions); `GET /side-effects/{symptom}/drugs` with a name that is not a side-effect name |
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
| `app/turkish.py` | Turkish medicines: brand and Turkish ingredient lookups |
| `app/datamatrix.py` | reads the square code (GS1 DataMatrix) on medicine boxes, for `POST /stock` |
| `app/medicines.py` | how a medicine is taken (type, start and end date) and the timing rule |
| `app/symptom_drugs.py` | medicines that can cause a symptom ("Did you forget a medicine?") |
| `app/possible_causes.py` | general possible causes: medicines, health, daily life |
| `app/labels.py` | drug label sections from openFDA, with cache |
| `app/safety.py` | interaction, double medicine, allergy, disease and pregnancy warnings |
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
| `tests/` | `test_api.py`, `test_openfda.py`, `test_meddra_synonyms.py`, `test_turkish.py`, `test_datamatrix.py`, `test_safety.py`, `test_stock_pdf.py`, `test_week8.py` (backend), `test_symptoms.py` and `test_notes.json` (Student 2) |
