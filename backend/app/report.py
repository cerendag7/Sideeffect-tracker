"""Diary note in -> side-effect report out (week 6 integration).

    make_report(["aspirin", "omeprazole"], "I felt dizzy and sick after lunch")

1. Student 2's extract_symptoms() turns the note into side-effect names of our database
   (Gemini + fuzzy matching), e.g. ["Dizziness", "Nausea"].
2. check() matches those symptoms against the medicines (label frequency + openFDA).

If Gemini cannot be used (no API key, network or quota problem, or an answer
that is not valid JSON), the report still works: we fall back to Student 2's
simple keyword method, dictionary_evidence(), and say so in `note.warning`.
The same method is used when the user did not allow AI (use_ai=False): the note is then never sent
to Gemini.
"""

from datetime import date

from app.check import check
from app.sider import get_side_effect_names
from app.symptoms import dictionary_evidence, extract_symptoms


class EmptyNote(ValueError):
    """The diary note has no text."""


def make_report(medicines, note, use_ai=True, noted_on=None, today=None):
    """medicines: names or dicts with their dates (app/medicines.py); noted_on: date of the note (today)."""
    noted_on = noted_on or today or date.today()
    if not note.strip():
        raise EmptyNote("Diary note is empty.")

    terms = list(get_side_effect_names())
    extraction = extract_symptoms(note, sider_terms=terms) if use_ai else None

    if extraction is None:
        method = "dictionary"
        evidence = dictionary_evidence(note, terms)
        symptoms = list(evidence)
        unmatched = []
        warning = None  # the user's own choice, not a problem
    elif extraction["error"] == "empty_note":
        raise EmptyNote(extraction["message"])
    elif extraction["error"] is None:
        method = "gemini"
        symptoms = extraction["symptoms"]
        evidence = extraction.get("evidence", {})
        unmatched = extraction["unmatched"]
        warning = extraction["message"]
    else:  # "api_error" or "bad_response"
        method = "dictionary"
        evidence = dictionary_evidence(note, terms)
        symptoms = list(evidence)
        unmatched = []
        warning = (
            f"Gemini could not be used ({extraction['error']}: {extraction['message']}). "
            "Symptoms were found with simple keyword matching instead."
        )

    result = check(medicines, symptoms, noted_on=noted_on, today=today)
    return {
        "note": {
            "text": note,
            "date": str(noted_on),
            "method": method,          # "gemini" or "dictionary"
            "symptoms": symptoms,      # side-effect names found in the note
            "evidence": evidence,      # {"Dizziness": ["head is spinning"]}: the words behind each one
            "unmatched": unmatched,    # symptoms Gemini found that are not in our list
            "warning": warning,        # null when everything went normally
        },
        **result,
    }
