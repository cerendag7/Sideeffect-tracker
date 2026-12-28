"""The real case our supervisor told us about (note 101 in tests/test_notes.json).

A person with an allergy (pollen, bee products) started a new medicine; then the face and the whole
body swelled. Expected:
- the swelling is found as a symptom,
- the emergency check gives a red alert (the app then shows the 112 button),
- in the possible causes, "Allergy to the medicine or an ingredient in it" is on top.
Gemini is never called: once without AI (general list) and once with a made-up Gemini answer.

Limit: the side-effect data has no inactive ingredients, so the app cannot say "this medicine
contains pollen". It can put the allergy first when someone with an allergy gets swollen.
"""

import json
import sqlite3
from datetime import date

import pytest
from fastapi.testclient import TestClient

import app.symptom_causes as causes_module
from app.main import app
from app.red_flags import red_flags_in_note
from scripts import gemini_evaluate as ev

client = TestClient(app)
CASE = next(n for n in ev.load_notes(include_cases=True) if n["id"] == 101)
NOTE = CASE["note"]
ALLERGIES = CASE["allergies"]
MEDICINES = [{"name": "Nurofen", "type": "until_better", "start_date": "2026-12-26"}]
TODAY = "2026-12-28"


@pytest.fixture(autouse=True)
def swelling_in_database(test_database):
    """The small test database gets the two expected side effects; ibuprofen lists the first."""
    con = sqlite3.connect(test_database)
    con.executemany("INSERT INTO side_effects VALUES (?, ?)",
                    [("C0000009", "Swelling face"), ("C0000010", "Generalised oedema")])
    con.execute("INSERT INTO drug_side_effects VALUES ('RXN5640', 'C0000009', NULL, NULL, NULL, 0)")
    con.commit()
    con.close()


def test_the_case_is_in_the_test_notes_but_not_in_the_accuracy_tables():
    assert CASE["split"] == "case"
    assert all(n["id"] != 101 for n in ev.load_notes())


def test_red_alert():
    assert red_flags_in_note(NOTE) == ["Severe allergic reaction"]


def test_swelling_is_found_without_ai():
    body = client.post("/report", json={"medicines": MEDICINES, "note": NOTE,
                                        "note_date": TODAY, "use_ai": False}).json()
    assert "Swelling face" in body["note"]["symptoms"]
    assert body["note"]["evidence"]["Swelling face"] == ["face and whole body are swollen"]
    assert body["note"]["time"][0]["kind"] == "after_start"
    swelling = next(r for r in body["results"] if r["symptom"] == "Swelling face")
    assert swelling["matches"][0]["drug"] == "ibuprofen"
    assert swelling["matches"][0]["timing"]["status"] == "while_taking"


def causes(use_ai):
    return client.post("/symptom-causes", json={
        "note": NOTE, "symptoms": ["Swelling face"], "medicines": MEDICINES,
        "allergies": ALLERGIES, "note_date": TODAY, "use_ai": use_ai}).json()


def test_allergy_first_in_the_general_list():
    body = causes(use_ai=False)
    assert body["method"] == "general"
    first = body["symptoms"][0]["causes"][0]
    assert first["title"] == "An allergy"
    assert first["based_on"] == ["allergy: pollen", "allergy: bee products"]


def test_allergy_first_with_gemini(monkeypatch):
    answer = {"symptoms": [{"symptom": "Swelling face", "causes": [
        {"title": "Side effect of ibuprofen", "text": "Ibuprofen can cause swelling in some people.",
         "category": "medicines", "based_on": "since I started the new medicine", "medicine": "Nurofen"},
        {"title": "Kidney problems", "text": "Kidney problems can cause swelling of the body.",
         "category": "health", "based_on": "", "medicine": ""},
        {"title": "Salty food", "text": "A lot of salt may make the body hold water.",
         "category": "daily_life", "based_on": "", "medicine": ""},
    ]}]}
    monkeypatch.setattr(causes_module, "ask_gemini", lambda prompt, **kw: json.dumps(answer))
    body = causes(use_ai=True)
    assert body["method"] == "gemini"
    titles = [c["title"] for c in body["symptoms"][0]["causes"]]
    assert titles[0] == "Allergy to the medicine or an ingredient in it"
    assert titles[1] == "Side effect of ibuprofen"  # the note supports it ("since I started ...")
    assert 3 <= len(titles) <= 5
    assert date.fromisoformat(body["symptom_date"]) == date(2026, 12, 28)
