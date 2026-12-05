"""Week 1: Send a single diary sentence to Gemini and print the raw response."""

from __future__ import annotations

import os
from google import genai

DEFAULT_MODEL = os.environ.get("GEMINI_MODEL", "gemini-2.5-flash")
SAMPLE_SENTENCE = "My head is spinning after taking my morning pill."


def main() -> None:
    api_key = os.environ.get("GEMINI_API_KEY")
    if not api_key:
        print("GEMINI_API_KEY ortam degiskeni tanimli degil.")
        return

    client = genai.Client(api_key=api_key)
    prompt = (
        "Extract any symptoms mentioned in this medication diary note:\n"
        f'"{SAMPLE_SENTENCE}"'
    )
    response = client.models.generate_content(
        model=DEFAULT_MODEL,
        contents=prompt,
    )
    print("Model:", DEFAULT_MODEL)
    print("Input:", SAMPLE_SENTENCE)
    print("Raw Response:\n", response.text)


if __name__ == "__main__":
    main()
