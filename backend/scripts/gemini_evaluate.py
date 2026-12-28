"""Evaluate symptom extraction on the 100 hand-labelled test notes and compare the methods.

Notes 1-50 ("dev") were used while building the dictionary and prompt v2.
Notes 51-100 ("test") were written afterwards and never used to change the code,
so the test-set numbers are the fair comparison of the dictionary and Gemini methods.

For every note in tests/test_notes.json the extracted symptoms are compared
with the expected ones:
    correct = expected and found
    missed  = expected but not found
    wrong   = found but not expected

Run from the backend folder (needs data/sider.db and GEMINI_API_KEY):

    python -m scripts.gemini_evaluate --method v1          # week 5: baseline prompt
    python -m scripts.gemini_evaluate --method v2          # week 6: improved prompt
    python -m scripts.gemini_evaluate --method dictionary  # keyword method, no Gemini
    python -m scripts.gemini_evaluate --compare dictionary v1 v2   # before/after table

Each run writes evaluation/results/<method>.json (every answer, so the table can
be rebuilt without calling Gemini again) and evaluation/results/<method>.md
(accuracy table + list of mistakes to study).
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import time
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

BACKEND_DIR = Path(__file__).resolve().parent.parent
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

from app.symptoms import (  # noqa: E402
    DEFAULT_DB_PATH,
    DEFAULT_MODEL,
    PROMPT_VERSIONS,
    extract_symptoms,
    extract_with_dictionary,
    load_sider_terms,
)

NOTES_PATH = BACKEND_DIR / "tests" / "test_notes.json"
RESULTS_DIR = BACKEND_DIR / "evaluation" / "results"
METHODS = ["dictionary", *sorted(PROMPT_VERSIONS)]
SPLITS = [  # (key, label) in the order the tables show them
    ("test", "Test set: notes 51-100, not used while developing"),
    ("dev", "Development set: notes 1-50"),
    ("all", "All notes"),
]


def summarize_splits(rows: list[dict[str, Any]]) -> dict[str, dict[str, Any]]:
    """summarize() for each split; a split with no notes (e.g. --ids) is left out."""
    out = {}
    for key, _ in SPLITS:
        part = rows if key == "all" else [r for r in rows if r.get("split", "dev") == key]
        if part:
            out[key] = summarize(part)
    return out


# ---------------------------------------------------------------- scoring

def score_note(expected: list[str], found: list[str]) -> dict[str, list[str]]:
    """Compare one note's expected and found symptoms (case does not matter)."""
    exp = {e.lower(): e for e in expected}
    fnd = {f.lower(): f for f in found}
    return {
        "correct": [exp[k] for k in exp if k in fnd],
        "missed": [exp[k] for k in exp if k not in fnd],
        "wrong": [fnd[k] for k in fnd if k not in exp],
    }


def _pct(x: float | None) -> str:
    return "—" if x is None else f"{x * 100:.1f}%"


def summarize(rows: list[dict[str, Any]]) -> dict[str, Any]:
    """Totals and accuracy numbers for one run."""
    correct = sum(len(r["correct"]) for r in rows)
    missed = sum(len(r["missed"]) for r in rows)
    wrong = sum(len(r["wrong"]) for r in rows)
    precision = correct / (correct + wrong) if correct + wrong else None
    recall = correct / (correct + missed) if correct + missed else None
    f1 = (2 * precision * recall / (precision + recall)
          if precision and recall else (0.0 if precision is not None and recall is not None else None))
    exact = sum(1 for r in rows if not r["missed"] and not r["wrong"])
    no_sym = [r for r in rows if not r["expected"]]
    no_sym_ok = sum(1 for r in no_sym if not r["found"])
    errors = sum(1 for r in rows if r.get("error") in ("api_error", "bad_response"))
    return {
        "notes": len(rows),
        "expected_symptoms": correct + missed,
        "correct": correct,
        "missed": missed,
        "wrong": wrong,
        "precision": precision,
        "recall": recall,
        "f1": f1,
        "exact_notes": exact,
        "exact_note_rate": exact / len(rows) if rows else None,
        "no_symptom_notes": len(no_sym),
        "no_symptom_correct": no_sym_ok,
        "errors": errors,
    }


def mistake_type(row: dict[str, Any], term: str, kind: str) -> str:
    """Rough label to help study the mistakes (week 6)."""
    if row.get("error") in ("api_error", "bad_response"):
        return f"Gemini error ({row['error']})"
    if row.get("method") == "dictionary":
        return "not in keyword list" if kind == "missed" else "keyword matched wrongly"
    if kind == "missed":
        raw = [t.lower() for t in row.get("gemini_terms", []) + row.get("unmatched", [])]
        if raw and any(term.lower()[:5] in t or t[:5] in term.lower() for t in raw):
            return "found by Gemini but mapped to another term / not matched"
        if row.get("unmatched"):
            return "missed (Gemini gave a term that is not in our database)"
        return "missed by Gemini"
    if not row["expected"]:
        return "extra symptom in a note with no symptoms (negation, other person, past, disease)"
    return "extra symptom (wrong term or not in note)"


# ---------------------------------------------------------------- running

def load_notes(path: Path = NOTES_PATH, include_cases: bool = False) -> list[dict[str, Any]]:
    """The 100 labelled notes. Notes with split "case" (real cases told to us, from note 101 on)
    are left out of the accuracy tables so the numbers stay comparable; --ids can still run them."""
    notes = json.loads(path.read_text(encoding="utf-8"))["notes"]
    return notes if include_cases else [n for n in notes if n.get("split") != "case"]


def run_method(method: str, notes: list[dict[str, Any]], terms: list[str], *,
               delay: float = 0.0, ask_fn: Any = None, model: str | None = None,
               verbose: bool = True) -> list[dict[str, Any]]:
    """Extract symptoms from every note with one method and score them."""
    rows = []
    failures_in_a_row = 0
    for i, item in enumerate(notes):
        note = item["note"]
        if method == "dictionary":
            res = {"symptoms": extract_with_dictionary(note, terms), "unmatched": [],
                   "gemini_terms": [], "error": None, "message": None}
        else:
            res = extract_symptoms(note, sider_terms=terms, prompt_version=method,
                                   ask_fn=ask_fn, model=model)
            # Don't wait after empty notes: Gemini was not called.
            if delay and i < len(notes) - 1 and res["error"] != "empty_note":
                time.sleep(delay)

        row = {
            "id": item["id"], "split": item.get("split", "dev"), "method": method, "note": note, "expected": item["expected"],
            "found": res["symptoms"], "unmatched": res["unmatched"],
            "gemini_terms": res["gemini_terms"], "error": res["error"],
            "message": res["message"],
            **score_note(item["expected"], res["symptoms"]),
        }
        rows.append(row)
        # Wrong key, no internet or no quota: stop instead of failing on every note.
        if res["error"] == "api_error":
            failures_in_a_row += 1
            if failures_in_a_row >= 3 and all(r["error"] in ("api_error", "empty_note") for r in rows):
                raise SystemExit(f"Gemini failed 3 times in a row, stopping: {res['message']}")
        elif res["error"] != "empty_note":
            failures_in_a_row = 0
        if verbose:
            mark = "OK " if not row["missed"] and not row["wrong"] else "ERR"
            extra = f"  [{res['error']}]" if res["error"] else ""
            print(f"{mark} [{item['id']:>2}] expected={item['expected']} found={res['symptoms']}{extra}")
    return rows


# ---------------------------------------------------------------- reports

def _table_rows(name: str, s: dict[str, Any]) -> str:
    return (f"| {name} | {s['correct']} | {s['missed']} | {s['wrong']} | "
            f"{_pct(s['precision'])} | {_pct(s['recall'])} | {_pct(s['f1'])} | "
            f"{s['exact_notes']}/{s['notes']} | {s['no_symptom_correct']}/{s['no_symptom_notes']} | "
            f"{s['errors']} |")


TABLE_HEADER = (
    "| Method | Correct | Missed | Wrong | Precision | Recall | F1 | Notes fully right | "
    "No-symptom notes left empty | Gemini errors |\n"
    "|---|---|---|---|---|---|---|---|---|---|"
)

TABLE_KEY = """- **Correct**: expected symptoms that were found. **Missed**: expected but not found. **Wrong**: found but not expected.
- **Precision** = correct / (correct + wrong): of the symptoms we report, how many are right.
- **Recall** = correct / (correct + missed): of the symptoms in the notes, how many we find.
- **F1**: one number combining precision and recall.
- **Notes fully right**: notes with no missed and no wrong symptom."""


def write_run_report(method: str, rows: list[dict[str, Any]], meta: dict[str, Any]) -> Path:
    s = summarize(rows)
    by_split = summarize_splits(rows)
    RESULTS_DIR.mkdir(parents=True, exist_ok=True)
    (RESULTS_DIR / f"{method}.json").write_text(
        json.dumps({"meta": meta, "summary": s, "by_split": by_split, "rows": rows},
                   indent=2, ensure_ascii=False),
        encoding="utf-8")

    lines = [f"# Symptom extraction accuracy — `{method}`", "",
             f"Run: {meta['date']} · model: {meta['model']} · notes: {s['notes']}", "",
             TABLE_HEADER]
    lines += [_table_rows(label, by_split[key]) for key, label in SPLITS if key in by_split]
    lines += ["", TABLE_KEY, "", "## Mistakes", ""]
    bad = [r for r in rows if r["missed"] or r["wrong"]]
    if not bad:
        lines.append("None.")
    else:
        lines += ["| Note | Text | Expected | Found | Mistake | Type |", "|---|---|---|---|---|---|"]
        for r in bad:
            for kind in ("missed", "wrong"):
                for term in r[kind]:
                    text = r["note"].replace("|", "/")
                    lines.append(f"| {r['id']} | {text} | {', '.join(r['expected']) or '—'} | "
                                 f"{', '.join(r['found']) or '—'} | {kind}: {term} | "
                                 f"{mistake_type(r, term, kind)} |")
        types: dict[str, int] = {}
        for r in bad:
            for kind in ("missed", "wrong"):
                for term in r[kind]:
                    t = mistake_type(r, term, kind)
                    types[t] = types.get(t, 0) + 1
        lines += ["", "### Mistake types", "", "| Type | Count |", "|---|---|"]
        lines += [f"| {t} | {n} |" for t, n in sorted(types.items(), key=lambda x: -x[1])]
    path = RESULTS_DIR / f"{method}.md"
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    return path


def write_comparison(methods: list[str]) -> Path:
    """Before/after table from saved runs (no Gemini calls)."""
    lines = ["# Symptom extraction — comparison of the methods", "",
             "`dictionary` = keyword method, `v1` = Gemini with the weeks 2-5 prompt, "
             "`v2` = Gemini with the improved week 6 prompt.", ""]
    runs = {}
    for m in methods:
        f = RESULTS_DIR / f"{m}.json"
        if not f.exists():
            raise SystemExit(f"No saved run for '{m}'. Run: python -m scripts.gemini_evaluate --method {m}")
        runs[m] = json.loads(f.read_text(encoding="utf-8"))
    for key, label in SPLITS:
        present = [m for m in methods if key in runs[m].get("by_split", {"all": 1})]
        if not present:
            continue
        lines += [f"## {label}", "", TABLE_HEADER]
        for m in present:
            summary = runs[m]["by_split"][key] if "by_split" in runs[m] else runs[m]["summary"]
            lines.append(_table_rows(m, summary))
        lines.append("")
    lines += [TABLE_KEY, ""]
    for m, data in runs.items():
        lines.append(f"- `{m}`: {data['meta']['date']}, model {data['meta']['model']}")

    if len(methods) >= 2:
        a, b = methods[-2], methods[-1]
        ra = {r["id"]: r for r in runs[a]["rows"]}
        rb = {r["id"]: r for r in runs[b]["rows"]}
        fixed = [i for i in ra if (ra[i]["missed"] or ra[i]["wrong"]) and i in rb
                 and not rb[i]["missed"] and not rb[i]["wrong"]]
        broke = [i for i in ra if not ra[i]["missed"] and not ra[i]["wrong"] and i in rb
                 and (rb[i]["missed"] or rb[i]["wrong"])]
        lines += ["", f"## `{a}` → `{b}`", "",
                  f"- Notes fixed: {', '.join(map(str, fixed)) or 'none'}",
                  f"- Notes that got worse: {', '.join(map(str, broke)) or 'none'}"]
    path = BACKEND_DIR / "evaluation" / "accuracy_before_after.md"
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    return path


# ---------------------------------------------------------------- CLI

def main(argv: list[str] | None = None) -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--method", choices=METHODS, help="dictionary, or a Gemini prompt version")
    ap.add_argument("--compare", nargs="+", metavar="METHOD",
                    help="build the before/after table from saved runs, e.g. --compare v1 v2")
    ap.add_argument("--delay", type=float, default=6.0,
                    help="seconds between Gemini calls (free tier allows about 10 per minute)")
    ap.add_argument("--ids", type=int, nargs="+", help="only these note ids (quick check)")
    ap.add_argument("--model", default=None, help=f"Gemini model (default {DEFAULT_MODEL})")
    ap.add_argument("--db", type=Path, default=DEFAULT_DB_PATH, help="path to sider.db")
    args = ap.parse_args(argv)

    if args.compare:
        print("Wrote", write_comparison(args.compare))
        return
    if not args.method:
        ap.error("give --method or --compare")

    terms = load_sider_terms(args.db)
    if not terms:
        raise SystemExit(f"No side-effect names found in {args.db}. "
                         "Build the database first (scripts/build_db.py).")
    if args.method != "dictionary" and not os.environ.get("GEMINI_API_KEY"):
        raise SystemExit("Set GEMINI_API_KEY first.")

    notes = load_notes(include_cases=bool(args.ids))
    if args.ids:
        notes = [n for n in notes if n["id"] in set(args.ids)]

    missing = sorted({e for n in notes for e in n["expected"]} - set(terms))
    if missing:
        print("WARNING: expected terms not in the database (they can never be found):", missing)

    rows = run_method(args.method, notes, terms, delay=args.delay, model=args.model)
    meta = {"method": args.method,
            "model": "—" if args.method == "dictionary" else (args.model or DEFAULT_MODEL),
            "date": datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M UTC")}
    path = write_run_report(args.method, rows, meta)
    s = summarize(rows)
    for key, label in SPLITS:
        part = summarize_splits(rows).get(key)
        if part and key != "all":
            print(f"{label}: precision {_pct(part['precision'])}  recall {_pct(part['recall'])}  "
                  f"F1 {_pct(part['f1'])}")
    print(f"\nAll notes: precision {_pct(s['precision'])}  recall {_pct(s['recall'])}  F1 {_pct(s['f1'])}  "
          f"fully right {s['exact_notes']}/{s['notes']}  errors {s['errors']}")
    print("Wrote", path)


if __name__ == "__main__":
    main()
