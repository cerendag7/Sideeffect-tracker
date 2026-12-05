"""Unit tests for app.symptoms (Week 4)."""

from __future__ import annotations

import json
import unittest

from app.symptoms import (
    extract_symptoms,
    extract_with_dictionary,
    match_term_to_sider,
    parse_gemini_answer,
)

SAMPLE_SIDER_TERMS = [
    "Abdominal pain",
    "Anxiety",
    "Arthralgia",
    "Back pain",
    "Constipation",
    "Decreased appetite",
    "Depressed mood",
    "Diarrhoea",
    "Dizziness",
    "Dry mouth",
    "Dyspepsia",
    "Dyspnoea",
    "Fatigue",
    "Headache",
    "Insomnia",
    "Myalgia",
    "Nausea",
    "Night sweats",
    "Palpitations",
    "Pruritus",
    "Rash",
    "Somnolence",
    "Tinnitus",
    "Tremor",
    "Vision blurred",
    "Vomiting",
]


class TestSymptomsModule(unittest.TestCase):
    def test_empty_note_returns_empty_note_error(self) -> None:
        for empty in ("", "   \n\t  "):
            res = extract_symptoms(empty, sider_terms=SAMPLE_SIDER_TERMS, ask_fn=lambda _: "{}")
            self.assertEqual(res["error"], "empty_note")
            self.assertEqual(res["symptoms"], [])

    def test_no_symptom_note_returns_empty_list_without_error(self) -> None:
        res = extract_symptoms(
            "Feeling completely fine today.",
            sider_terms=SAMPLE_SIDER_TERMS,
            ask_fn=lambda _: json.dumps({"symptoms": []}),
        )
        self.assertIsNone(res["error"])
        self.assertEqual(res["symptoms"], [])
        self.assertEqual(res["unmatched"], [])

    def test_bad_gemini_json_returns_bad_response_error(self) -> None:
        res = extract_symptoms(
            "I feel dizzy.",
            sider_terms=SAMPLE_SIDER_TERMS,
            ask_fn=lambda _: "not valid json {{{",
        )
        self.assertEqual(res["error"], "bad_response")
        self.assertEqual(res["symptoms"], [])

    def test_api_error_is_handled_gracefully(self) -> None:
        def failing_ask(_: str) -> str:
            raise RuntimeError("503 Service Unavailable")

        res = extract_symptoms(
            "I feel dizzy.",
            sider_terms=SAMPLE_SIDER_TERMS,
            ask_fn=failing_ask,
        )
        self.assertEqual(res["error"], "api_error")
        self.assertEqual(res["symptoms"], [])
        self.assertIn("503", res["message"] or "")

    def test_sider_matching_and_unmatched_handling(self) -> None:
        def fake_ask(_: str) -> str:
            return json.dumps(
                {
                    "symptoms": [
                        {"phrase": "head spinning", "meddra_guess": "Dizziness"},
                        {"phrase": "made up issue", "meddra_guess": "NonexistentTermXYZ"},
                    ]
                }
            )

        res = extract_symptoms(
            "Head spinning and made up issue.",
            sider_terms=SAMPLE_SIDER_TERMS,
            ask_fn=fake_ask,
        )
        self.assertIsNone(res["error"])
        self.assertEqual(res["symptoms"], ["Dizziness"])
        self.assertIn("NonexistentTermXYZ", res["unmatched"])

    def test_missing_sider_terms_never_puts_raw_guess_in_symptoms(self) -> None:
        res = extract_symptoms(
            "I feel dizzy.",
            sider_terms=[],
            ask_fn=lambda _: json.dumps({"symptoms": [{"phrase": "dizzy", "meddra_guess": "Dizziness"}]}),
        )
        self.assertEqual(res["symptoms"], [])
        self.assertEqual(res["unmatched"], ["Dizziness"])

    def test_opposite_polarity_blocked_in_fuzzy_match(self) -> None:
        mapped, _ = match_term_to_sider("Increased appetite", SAMPLE_SIDER_TERMS, cutoff=70.0)
        self.assertIsNone(mapped)

    def test_dictionary_baseline_ignores_negation(self) -> None:
        found = extract_with_dictionary(
            "No headache today, just stomach ache.",
            sider_terms=SAMPLE_SIDER_TERMS,
        )
        self.assertEqual(found, ["Abdominal pain"])

    def test_parse_gemini_answer_strips_code_fence(self) -> None:
        parsed = parse_gemini_answer('```json\n{"symptoms":[{"phrase":"nausea","meddra_guess":"Nausea"}]}\n```')
        self.assertEqual(parsed, [{"phrase": "nausea", "meddra_guess": "Nausea"}])


if __name__ == "__main__":
    unittest.main()
