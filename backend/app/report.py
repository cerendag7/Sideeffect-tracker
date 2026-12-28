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
from app.note_context import mentioned_medicines, onset_date, time_phrases
from app.sider import get_side_effect_names, get_side_effects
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

    # Time in the note (Student 2): "since Monday" means the symptom began on Monday, so the
    # timing rule uses that day; a short course that ended before it is then not linked.
    phrases = time_phrases(note, noted_on)
    symptom_date = onset_date(phrases) or noted_on
    result = check(medicines, symptoms, noted_on=symptom_date, today=today)

    # Medicines written in the note but missing from the list, and which symptoms their label lists
    mentioned = mentioned_medicines(note, medicines)
    for item in mentioned:
        on_label = {e["side_effect"].lower() for d in item["drugs"] for e in get_side_effects(d)}
        item["lists"] = [s for s in symptoms if s.lower() in on_label]
    return {
        "note": {
            "text": note,
            "date": str(noted_on),
            "method": method,          # "gemini" or "dictionary"
            "symptoms": symptoms,      # side-effect names found in the note
            "evidence": evidence,      # {"Dizziness": ["head is spinning"]}: the words behind each one
            "unmatched": unmatched,    # symptoms Gemini found that are not in our list
            "warning": warning,        # null when everything went normally
            "time": phrases,           # [{"text": "since Monday", "kind": "since", "date": "2026-12-21", ...}]
            "symptom_date": str(symptom_date),  # used for the timing rule
            "mentioned_medicines": mentioned,   # [{"query": "Nurofen", "drugs": ["ibuprofen"], "lists": [...]}]
        },
        **result,
    }
