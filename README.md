# SideEffect Tracker

A mobile app that helps people check whether the symptoms they write in a daily diary
are known side effects of the medicines they take.

> Educational prototype, not medical advice.

## How it works

```
Mobile app (Flutter)                       Backend (Python, FastAPI)
  medicine list    ── GET /drugs/{name}/side-effects ──►  drug found? (typos and other names accepted)
  daily diary note ── POST /report ──────────────────►  1. symptoms from the note (Gemini, keyword fallback; Student 2)
                                                         2. known side effects of the medicines
                                                            (SIDER + OnSIDES: frequency, boxed warning)
                                                         3. FDA report counts (openFDA)
  side-effect report ◄──────────────────────────────── alerts shown by the app's rules
  safety check      ── POST /safety ─────────────────►  interactions, double medicines, allergy and condition warnings
  medicine stock    ── POST /stock ──────────────────►  days left, refill and expiry (the phone keeps the numbers)
  doctor PDF        ── POST /report/pdf ─────────────►  PDF made from what the app sends (nothing is stored)
  emergency card    ── POST /emergency-card/pdf ─────►  A6 PDF card
```

The app also keeps working **without** the backend (medicines and diary are saved on the phone).
Everything private stays on the phone; see [Privacy](mobile/README.md#privacy-and-safety).

## Repository

| Folder | Part | Owner | Branch |
|---|---|---|---|
| [`backend/`](backend/) | Database (SIDER + OnSIDES + TİTCK → SQLite), openFDA, REST API: side effects, safety and pregnancy warnings, timing rule, "Did you forget a medicine?", stock, PDF report, emergency card | Student 1 | `backend/student1` |
| [`backend/app/symptoms.py`](backend/app/symptoms.py), its scripts/tests and [`backend/evaluation/`](backend/evaluation/) | Symptom detection in diary notes: keyword dictionary and Gemini, 100 test notes, comparison of the two | Student 2 | `student2-symptoms` |
| [`mobile/`](mobile/) | Flutter app (SideTrace): medicines, diary, live report, alert rules, safety check, doctor PDF, emergency card, stock, reminders, app lock, body map, widget | Student 3 | `mobile/student3`, `mobile/week5-6`, `mobile/week7` (all merged into `main`) |

Each student works on their own branch; work reaches `main` through pull requests.
See [CONTRIBUTING.md](CONTRIBUTING.md).

## Run it

- **Backend:** see [backend/README.md](backend/README.md) (setup, every endpoint with an example). 315 automated tests.
  Data sources are described in [backend/DATA.md](backend/DATA.md).
- **Mobile app:** see [mobile/README.md](mobile/README.md) (APK or Flutter). 209 automated tests.
- **Symptom extraction** uses Gemini (`gemini-3.5-flash-lite`) with a free API key from
  <https://aistudio.google.com/apikey> in the `GEMINI_API_KEY` environment variable.
  Without a key the app still works with simple keyword matching and says so.

## Results

Symptom detection on 50 test notes that were not used while developing
(details: [backend/evaluation/README.md](backend/evaluation/README.md)):

| Method | Precision | Recall | F1 |
|---|---|---|---|
| Keyword dictionary | 79.4% | 56.2% | 65.9% |
| Gemini (improved prompt) | 100.0% | 97.9% | 98.9% |

## Data sources

- **SIDER 4.1** — side effects and their frequencies from drug labels (Kuhn et al., *Nucleic Acids Research* 2016). CC BY-NC-SA 4.0.
- **OnSIDES v3.1.1** — side effects read from 41,000 US, EU, UK and Japanese drug labels by a language model, including boxed warnings (Tanaka et al., *Med* 2025). Newer drugs than SIDER. CC BY 4.0.
- **TİTCK Ruhsatlı Beşeri Tıbbi Ürünler Listesi** — every medicine licensed in Türkiye with barcode, brand and ingredient; English ingredient names via the ATC codes (NLM RxClass).
- **openFDA drug labels** — contraindications, warnings and interactions of US package inserts, for the safety warnings.
- **openFDA** — adverse-event reports sent to the US FDA.
- **PubChem** — drug names.
