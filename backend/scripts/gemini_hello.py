"""Week 1: send one diary sentence to Gemini and print the raw answer.

Run from the backend folder:
    python scripts/gemini_hello.py
"""

from __future__ import annotations

import os

DEFAULT_MODEL = os.environ.get("GEMINI_MODEL", "gemini-3.5-flash-lite")
SAMPLE_SENTENCE = "My head is spinning after taking my morning pill."


def main() -> None:
    api_key = os.environ.get("GEMINI_API_KEY")
    if not api_key:
        print("Set the GEMINI_API_KEY environment variable first.")
        return

    from google import genai

    client = genai.Client(api_key=api_key)
    prompt = (
        "Extract any symptoms mentioned in this medication diary note:\n"
        f'"{SAMPLE_SENTENCE}"'
    )
    try:
        response = client.models.generate_content(model=DEFAULT_MODEL, contents=prompt)
    except Exception as exc:  # no internet, wrong key, quota
        print(f"Gemini request failed: {exc}")
        return

    print("Model:", DEFAULT_MODEL)
    print("Input:", SAMPLE_SENTENCE)
    print("Raw response:\n", response.text)


if __name__ == "__main__":
    main()
