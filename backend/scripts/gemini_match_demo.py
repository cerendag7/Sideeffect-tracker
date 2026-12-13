"""Week 3: match symptom words to the side-effect names in Student 1's database.

Run from the backend folder (needs data/sider.db; GEMINI_API_KEY only for part 2):
    python scripts/gemini_match_demo.py
    python scripts/gemini_match_demo.py "I feel dizzy" "my stomach hurts"

Part 1 (no Gemini): spelling variants -> database names with rapidfuzz.
Part 2 (Gemini):    a sentence -> Gemini's term -> database name, e.g. 'I feel dizzy' -> 'Dizziness'.
"""

from __future__ import annotations

import os
import sys
from pathlib import Path

BACKEND_DIR = Path(__file__).resolve().parent.parent
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

from app.symptoms import MATCH_CUTOFF, extract_symptoms, load_sider_terms, match_term_to_sider  # noqa: E402

SPELLING_EXAMPLES = ["dizziness", "DIZZINESS", "Dizzines", "Diarrhea", "Headach", "Dyspnea", "Nausia"]
SENTENCE_EXAMPLES = ["I feel dizzy", "My stomach hurts and I feel queasy", "No headache today"]


def main() -> None:
    terms = load_sider_terms()
    if not terms:
        print("data/sider.db not found. Build it first (see backend/README.md).")
        return
    print(f"{len(terms)} side-effect names in the database.\n")

    print(f"Part 1: rapidfuzz matching (cutoff {MATCH_CUTOFF:.0f})")
    for word in SPELLING_EXAMPLES:
        name, score = match_term_to_sider(word, terms)
        print(f"  {word!r:14} -> {name!r} ({score})")

    if not os.environ.get("GEMINI_API_KEY"):
        print("\nPart 2 skipped: set GEMINI_API_KEY to send sentences to Gemini.")
        return
    print("\nPart 2: sentence -> Gemini -> database name")
    for sentence in sys.argv[1:] or SENTENCE_EXAMPLES:
        res = extract_symptoms(sentence, sider_terms=terms)
        result = res["symptoms"] if not res["error"] else f"error: {res['error']} ({res['message']})"
        print(f"  {sentence!r} -> Gemini {res['gemini_terms']} -> {result}")
        if res["unmatched"]:
            print(f"     not in database: {res['unmatched']}")


if __name__ == "__main__":
    main()
