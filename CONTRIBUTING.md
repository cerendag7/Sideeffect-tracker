# How we work with branches

Each student works on their own branch. Work reaches `main` only through a pull request.

| Branch | Who | Folder |
|---|---|---|
| `backend/student1` | Student 1 — Backend | `backend/` (except the files below) |
| `student2-symptoms` | Student 2 — Symptom detection | `backend/app/symptoms.py`, `backend/scripts/gemini_*.py`, `backend/tests/test_symptoms.py`, `backend/tests/test_notes.json`, `backend/evaluation/` |
| `mobile/student3` | Student 3 — Mobile app | `mobile/` |
| `main` | everyone, through pull requests only | — |

Keep to your own folder or files. Then two pull requests almost never touch the same file,
and merging is easy. If you need a change in someone else's files, ask them first.

## First time

```
git fetch origin
git switch <your branch>          # e.g. git switch student2-symptoms
```

## Every work session

1. Get the latest `main` into your branch before you start:

   ```
   git switch <your branch>
   git pull
   git merge origin/main
   ```

2. Work, then commit and push to **your** branch:

   ```
   git add <files>
   git commit -m "Short description of the change"
   git push
   ```

3. When a piece of work is ready (usually the week's task), open a pull request on GitHub:
   **base: `main`** ← **compare: your branch**. Write what the PR adds and how to test it.

4. Another member looks at it, then it is merged into `main`.

## Rules

- Never commit directly to `main`.
- Never commit API keys or passwords. Use environment variables (`GEMINI_API_KEY`, `OPENFDA_API_KEY`).
- Do not commit `backend/data/` or `.venv/` (they are in `.gitignore`).
