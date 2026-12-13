"""Week 2: run the symptom prompt on the first 10 test notes and save Gemini's output.

Run from the backend folder (needs GEMINI_API_KEY; data/sider.db for matching):
    python scripts/gemini_prompt_test.py
    python scripts/gemini_prompt_test.py --count 10 --prompt v1

Prints each note with Gemini's answer and writes evaluation/week2_outputs.md.
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import time
from pathlib import Path

BACKEND_DIR = Path(__file__).resolve().parent.parent
if str(BACKEND_DIR) not in sys.path:  # so "python scripts/..." works, not only "python -m"
    sys.path.insert(0, str(BACKEND_DIR))

from app.symptoms import DEFAULT_PROMPT_VERSION, PROMPT_VERSIONS, extract_symptoms, load_sider_terms  # noqa: E402

NOTES_PATH = BACKEND_DIR / "tests" / "test_notes.json"
OUTPUT_PATH = BACKEND_DIR / "evaluation" / "week2_outputs.md"


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--count", type=int, default=10, help="how many notes (default 10)")
    ap.add_argument("--prompt", choices=sorted(PROMPT_VERSIONS), default=DEFAULT_PROMPT_VERSION)
    ap.add_argument("--delay", type=float, default=6.0, help="seconds between calls (free tier)")
    args = ap.parse_args()

    if not os.environ.get("GEMINI_API_KEY"):
        print("Set GEMINI_API_KEY before running.")
        return

    terms = load_sider_terms()
    if not terms:
        print("WARNING: data/sider.db not found, so every symptom will be in 'unmatched'.")

    notes = json.loads(NOTES_PATH.read_text(encoding="utf-8"))["notes"][: args.count]
    lines = [f"# Week 2: Gemini output for {len(notes)} notes (prompt {args.prompt})", "",
             "| # | Note | Expected | Gemini terms | Matched to database | Error |",
             "|---|---|---|---|---|---|"]
    for i, item in enumerate(notes):
        res = extract_symptoms(item["note"], sider_terms=terms, prompt_version=args.prompt)
        print(f"[{item['id']}] {item['note']}")
        print("   ->", json.dumps(res, ensure_ascii=False))
        lines.append(f"| {item['id']} | {item['note'].replace('|', '/')} | "
                     f"{', '.join(item['expected']) or '—'} | {', '.join(res['gemini_terms']) or '—'} | "
                     f"{', '.join(res['symptoms']) or '—'} | {res['error'] or ''} |")
        if args.delay and i < len(notes) - 1 and res["error"] != "empty_note":
            time.sleep(args.delay)

    OUTPUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT_PATH.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\nWrote", OUTPUT_PATH)


if __name__ == "__main__":
    main()
