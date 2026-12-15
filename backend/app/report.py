"""Diary note in -> side-effect report out (week 6 integration).

    make_report(["aspirin", "omeprazole"], "I felt dizzy and sick after lunch")

1. Student 2's extract_symptoms() turns the note into side-effect names of our database
   (Gemini + fuzzy matching), e.g. ["Dizziness", "Nausea"].
2. check() matches those symptoms against the medicines (label frequency + openFDA).

If Gemini cannot be used (no API key, network or quota problem, or an answer
that is not valid JSON), the report still works: we fall back to Student 2's
simple keyword method, extract_with_dictionary(), and say so in `note.warning`.
"""

from app.check import check
from app.sider import get_side_effect_names
from app.symptoms import extract_symptoms, extract_with_dictionary


class EmptyNote(ValueError):
    """The diary note has no text."""


def make_report(medicines, note):
    terms = list(get_side_effect_names())
    extraction = extract_symptoms(note, sider_terms=terms)

    if extraction["error"] == "empty_note":
        raise EmptyNote(extraction["message"])

    if extraction["error"] is None:
        method = "gemini"
        symptoms = extraction["symptoms"]
        unmatched = extraction["unmatched"]
        warning = extraction["message"]
    else:  # "api_error" or "bad_response"
        method = "dictionary"
        symptoms = extract_with_dictionary(note, terms)
        unmatched = []
        warning = (
            f"Gemini could not be used ({extraction['error']}: {extraction['message']}). "
            "Symptoms were found with simple keyword matching instead."
        )

    result = check(medicines, symptoms)
    return {
        "note": {
            "text": note,
            "method": method,          # "gemini" or "dictionary"
            "symptoms": symptoms,      # side-effect names found in the note
            "unmatched": unmatched,    # symptoms Gemini found that are not in our list
            "warning": warning,        # null when everything went normally
        },
        **result,
    }
