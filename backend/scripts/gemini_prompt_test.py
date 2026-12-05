"""Week 2: Print Gemini extraction output for the first 10 diary notes."""

from __future__ import annotations

import json
import os
from pathlib import Path
from app.symptoms import extract_symptoms

NOTES_PATH = Path(__file__).resolve().parent.parent / "tests" / "test_notes.json"


def main() -> None:
    if not os.environ.get("GEMINI_API_KEY"):
        print("Set GEMINI_API_KEY before running.")
        return
    data = json.loads(NOTES_PATH.read_text(encoding="utf-8"))
    for item in data["notes"][:10]:
        res = extract_symptoms(item["note"])
        print(f"[{item['id']}] {item['note']}")
        print("   ->", json.dumps(res, ensure_ascii=False))


if __name__ == "__main__":
    main()
