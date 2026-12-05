# SideEffect Tracker

A mobile app that helps people check whether the symptoms they write in a daily diary
are known side effects of the medicines they take.

> Educational prototype, not medical advice.

## How it works

```
Mobile app (Flutter)                         Backend (Python, FastAPI)
  medicine list  ───────────────────────►  /drugs, /drugs/{name}/side-effects
  daily diary note ──► symptom extraction (Gemini + rapidfuzz) ──► SIDER side-effect names
                                       └──►  POST /check  ──► known side effects,
  side-effect report  ◄──────────────────     label frequency (SIDER), FDA report counts (openFDA)
```

## Repository

| Folder | Part | Owner | Branch |
|---|---|---|---|
| [`backend/`](backend/) | Database (SIDER → SQLite), openFDA, REST API | Student 1 | `backend/student1` |
| [`backend/app/symptoms.py`](backend/app/symptoms.py) and its scripts/tests | Symptom extraction from diary notes (Gemini) | Student 2 | `student2-symptoms` |
| [`mobile/`](mobile/) | Flutter app: medicine list, diary, report, alert rules | Student 3 | `mobile/student3` |

Each student works on their own branch; work reaches `main` through pull requests.
See [CONTRIBUTING.md](CONTRIBUTING.md).

## Run it

- **Backend:** see [backend/README.md](backend/README.md) (setup, every endpoint with an example).
  Data sources are described in [backend/DATA.md](backend/DATA.md).
- **Mobile app:** see [mobile/README.md](mobile/README.md) (APK or Flutter).
- **Symptom extraction** needs a Gemini API key in the `GEMINI_API_KEY` environment variable.

## Data sources

- **SIDER 4.1** — side effects from drug labels (Kuhn et al., *Nucleic Acids Research* 2016). CC BY-NC-SA 4.0.
- **openFDA** — adverse-event reports sent to the US FDA.
- **PubChem** — drug names.
