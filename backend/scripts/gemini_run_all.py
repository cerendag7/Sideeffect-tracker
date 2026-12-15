"""Produce every Student 2 result for weeks 1-6 with one command.

Run from the backend folder (needs data/sider.db and GEMINI_API_KEY):
    python scripts/gemini_run_all.py

Steps and files written (all in backend/evaluation/):
    week 1  logs/week1_gemini_hello.txt       first Gemini call
    week 2  week2_outputs.md                  10 notes and Gemini's output
    week 3  logs/week3_match_demo.txt         'I feel dizzy' -> 'Dizziness'
    week 5  results/dictionary.md, results/v1.md   accuracy tables
    week 6  results/v2.md, accuracy_before_after.md  improved prompt, comparison

About 210 Gemini calls in total, roughly 25 minutes on the free tier.
A method whose saved run has no Gemini errors is skipped, so after a quota
problem just run the command again (or tomorrow) and it continues.
Use --force to run everything again.
"""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

BACKEND_DIR = Path(__file__).resolve().parent.parent
EVAL_DIR = BACKEND_DIR / "evaluation"
RESULTS_DIR = EVAL_DIR / "results"
LOG_DIR = EVAL_DIR / "logs"
METHODS = ["dictionary", "v1", "v2"]


def run(args: list[str], log_name: str | None = None) -> int:
    """Run a script with the same Python, show its output and optionally save it."""
    print("\n$ python " + " ".join(args), flush=True)
    proc = subprocess.run([sys.executable, *args], cwd=BACKEND_DIR,
                          capture_output=True, text=True, encoding="utf-8")
    output = proc.stdout + proc.stderr
    print(output, end="")
    if log_name:
        LOG_DIR.mkdir(parents=True, exist_ok=True)
        (LOG_DIR / log_name).write_text(output, encoding="utf-8")
    return proc.returncode


def saved_run_ok(method: str) -> bool:
    """True if this method already has a complete saved run without Gemini errors."""
    f = RESULTS_DIR / f"{method}.json"
    if not f.exists():
        return False
    data = json.loads(f.read_text(encoding="utf-8"))
    return data["summary"]["notes"] == 100 and data["summary"]["errors"] == 0


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--force", action="store_true", help="run every step again")
    ap.add_argument("--delay", default="6", help="seconds between Gemini calls (default 6)")
    args = ap.parse_args()

    if not (BACKEND_DIR / "data" / "sider.db").exists():
        sys.exit("data/sider.db not found. Build it first (see backend/README.md).")
    if not os.environ.get("GEMINI_API_KEY"):
        sys.exit("Set GEMINI_API_KEY first (see evaluation/README.md, 'Run everything').")

    run(["scripts/gemini_hello.py"], "week1_gemini_hello.txt")
    run(["scripts/gemini_prompt_test.py", "--delay", args.delay])
    run(["scripts/gemini_match_demo.py"], "week3_match_demo.txt")

    for method in METHODS:
        if saved_run_ok(method) and not args.force:
            print(f"\n{method}: saved run is complete, skipped (use --force to run again)")
            continue
        run(["scripts/gemini_evaluate.py", "--method", method, "--delay", args.delay])

    missing = [m for m in METHODS if not saved_run_ok(m)]
    run(["scripts/gemini_evaluate.py", "--compare", *[m for m in METHODS if (RESULTS_DIR / f"{m}.json").exists()]])

    print("\n" + "=" * 60)
    if missing:
        print(f"NOT FINISHED: {', '.join(missing)} had Gemini errors (often the daily free quota).")
        print("Run the same command again later; finished methods are skipped.")
    else:
        print("Done. Upload the backend/evaluation folder to GitHub (student2-symptoms branch).")


if __name__ == "__main__":
    main()
