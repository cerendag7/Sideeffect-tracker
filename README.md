# SideEffect Tracker

A mobile app that helps people check whether the symptoms they write in a daily diary
are known side effects of the medicines they take.

> Educational prototype, not medical advice.

## How it works

```
Mobile app (Flutter)                       Backend (Python, FastAPI)
  medicine list    ── GET /drugs/{name}/side-effects ──►  drug found? (typos and other names accepted)
  daily diary note ── POST /report ──────────────────►  1. symptoms from the note (Gemini, Student 2)
                                                         2. known side effects of the medicines
                                                            (SIDER + OnSIDES: frequency, boxed warning)
                                                         3. FDA report counts (openFDA)
  side-effect report ◄──────────────────────────────── alerts shown by the app's rules
```

## Repository

| Folder | Part | Owner | Branch |
|---|---|---|---|
| [`backend/`](backend/) | Database (SIDER + OnSIDES + TİTCK → SQLite), openFDA, REST API: side effects, safety warnings, barcode/DataMatrix, stock, PDF report, emergency card | Student 1 | `backend/student1` |
| [`backend/app/symptoms.py`](backend/app/symptoms.py) and its scripts/tests | Symptom extraction from diary notes (Gemini) | Student 2 | `student2-symptoms` |
| [`mobile/`](mobile/) | Flutter app: medicine list, diary, report, alert rules | Student 3 | `mobile/student3`, `mobile/week5-6` |

Each student works on their own branch; work reaches `main` through pull requests.
See [CONTRIBUTING.md](CONTRIBUTING.md).

## Run it

- **Backend:** see [backend/README.md](backend/README.md) (setup, every endpoint with an example).
  Data sources are described in [backend/DATA.md](backend/DATA.md).
- **Mobile app:** see [mobile/README.md](mobile/README.md) (APK or Flutter).
- **Symptom extraction** needs a Gemini API key in the `GEMINI_API_KEY` environment variable.

## Data sources

- **SIDER 4.1** — side effects and their frequencies from drug labels (Kuhn et al., *Nucleic Acids Research* 2016). CC BY-NC-SA 4.0.
- **OnSIDES v3.1.1** — side effects read from 41,000 US, EU, UK and Japanese drug labels by a language model, including boxed warnings (Tanaka et al., *Med* 2025). Newer drugs than SIDER. CC BY 4.0.
- **TİTCK Ruhsatlı Beşeri Tıbbi Ürünler Listesi** — every medicine licensed in Türkiye with barcode, brand and ingredient; English ingredient names via the ATC codes (NLM RxClass).
- **openFDA drug labels** — contraindications, warnings and interactions of US package inserts, for the safety warnings.
- **openFDA** — adverse-event reports sent to the US FDA.
- **PubChem** — drug names.
