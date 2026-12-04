# SideEffect Tracker — Backend

REST API that answers: *are the symptoms in my diary known side effects of my medicines?*
Data: SIDER 4.1 (drug labels) and openFDA (adverse-event reports). See [DATA.md](DATA.md).

> Educational prototype, not medical advice.

## Run it

From the project root, once:

```
python -m venv .venv
.venv\Scripts\activate            # Windows (macOS/Linux: source .venv/bin/activate)
pip install -r backend/requirements.txt
python backend/scripts/download_sider.py
python backend/scripts/build_db.py
```

Then start the server from the `backend` folder:

```
cd backend
uvicorn app.main:app --reload
```

Open <http://127.0.0.1:8000/docs> to try every endpoint in the browser.
From the Android emulator the server is at `http://10.0.2.2:8000`.

Optional: set `OPENFDA_API_KEY` (free at open.fda.gov) to raise openFDA's limit of 1,000 requests per day.

## Endpoints

Drug names: upper/lower case and small spelling mistakes are accepted (`Aspirn` → `aspirin`).
Symptom names: must be SIDER side-effect names (from `GET /side-effects`); case does not matter.

### `GET /drugs?search=asp&limit=20`

Drug names starting with `search`, for the medicine search box.

```json
["aspirin"]
```

### `GET /drugs/{name}/side-effects`

Known side effects of one drug, most frequent first. `frequency` fields are `null` when the label gives none.

```json
{
  "query": "Aspirn",
  "drug": "aspirin",
  "count": 70,
  "side_effects": [
    {"side_effect": "Acidosis", "frequency": null, "freq_lower": null, "freq_upper": null}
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
       {"drug": "aspirin", "frequency": null, "freq_lower": null, "freq_upper": null, "fda_reports": 28623},
       {"drug": "omeprazole", "frequency": "common", "freq_lower": 0.01, "freq_upper": 1.0, "fda_reports": 22280}
     ]},
    {"symptom": "Headache", "known_term": true, "is_known_side_effect": true,
     "matches": [{"drug": "omeprazole", "frequency": "common", "freq_lower": 0.01, "freq_upper": 1.0, "fda_reports": 16742}]},
    {"symptom": "I feel sad", "known_term": false, "is_known_side_effect": false, "matches": []}
  ]
}
```

| Field | Meaning |
|---|---|
| `known_term` | `false`: the symptom is not a SIDER side-effect name (map it with `GET /side-effects` first) |
| `is_known_side_effect` | at least one of the medicines lists this symptom on its label |
| `frequency` | as on the label: `"21%"`, `"common"`, `"rare"`, `"postmarketing"`, … or `null` |
| `freq_lower`, `freq_upper` | the same as numbers from 0 to 1 |
| `fda_reports` | FDA reports mentioning this drug and this reaction; `null` if openFDA was unreachable. A report can list several drugs, so this is not proof of cause. |

The first `/check` for a new drug–symptom pair takes 1–4 seconds (openFDA); answers are cached in `data/openfda_cache.db`.

## Files

| File | What it does |
|---|---|
| `app/main.py` | FastAPI endpoints |
| `app/sider.py` | SIDER database queries, fuzzy drug name matching |
| `app/openfda.py` | openFDA report counts with cache |
| `app/check.py` | medicines + symptoms → known side effects |
| `scripts/download_sider.py` | downloads SIDER, rebuilds drug names from PubChem |
| `scripts/build_db.py` | builds `data/sider.db` |
