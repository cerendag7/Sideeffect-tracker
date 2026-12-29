"""Student 2, week 9: possible causes per symptom, time in the note, medicines in the note,
causes that are not medicines, short courses that ended, weekly summary. Gemini is never called."""

import json
from datetime import date

import pytest
from fastapi.testclient import TestClient

import app.openfda as openfda
import app.symptom_causes as causes_module
from app.main import app
from app.note_context import mentioned_medicines, note_factors, onset_date, time_phrases
from app.symptom_causes import symptom_causes

client = TestClient(app)
THURSDAY = date(2026, 12, 24)


# ---------- time in the note ----------

@pytest.mark.parametrize("note, text, kind, day", [
    ("Headache since Monday.", "since Monday", "since", "2026-12-21"),
    ("Nausea for 3 days now", "for 3 days", "since", "2026-12-22"),
    ("It started two days ago", "it started two days ago", "since", "2026-12-22"),
    ("Dizzy since yesterday", "since yesterday", "since", "2026-12-23"),
    ("Tired since the 20th", "since the 20th", "since", "2026-12-20"),
    ("Headaches since December 15", "since December 15", "since", "2026-12-15"),
    ("Felt sick last night", "last night", "when", "2026-12-23"),
    ("Worse after my dose", "after my dose", "after_dose", None),
    ("Rash since I started the new medicine", "since I started the new medicine", "after_start", None),
])
def test_time_phrases(note, text, kind, day):
    (phrase,) = time_phrases(note, THURSDAY)
    assert (phrase["text"].lower(), phrase["kind"], phrase["date"]) == (text.lower(), kind, day)


def test_medicine_in_a_time_phrase_and_the_onset():
    phrases = time_phrases("Started two days ago after taking Parol", THURSDAY)
    assert [p["kind"] for p in phrases] == ["since", "after_dose"]
    assert phrases[1]["medicine"] == "Parol"
    assert onset_date(phrases) == date(2026, 12, 22)
    assert onset_date(time_phrases("No time here", THURSDAY)) is None


# ---------- medicines in the note ----------

def test_medicines_written_in_the_note_but_not_listed():
    note = "Took a Nurofen and two Parol for the pain, also some water and aspirin."
    assert mentioned_medicines(note, listed=["Parol"]) == [
        {"query": "Nurofen", "drugs": ["ibuprofen"]},
        {"query": "aspirin", "drugs": ["aspirin"]},
    ]
    assert mentioned_medicines(note, listed=["Parol", "ibuprofen", "aspirin"]) == []


def test_no_guessing_for_medicine_names():
    assert mentioned_medicines("I took aspirn and something for my head") == []


def test_report_lists_medicines_from_the_note():
    body = client.post("/report", json={"medicines": ["omeprazole"], "note": "Dizzy after a Nurofen",
                                        "use_ai": False}).json()
    assert body["note"]["mentioned_medicines"] == [
        {"query": "Nurofen", "drugs": ["ibuprofen"], "lists": ["Dizziness"]}]


def test_medicine_from_the_note_comes_first_in_the_list_of_ten(monkeypatch):
    # FDA counts of the "Did you forget a medicine?" list: made up, no internet
    monkeypatch.setattr(openfda, "_ask_reaction_drugs",
                        lambda side_effect: {"ASPIRIN": 900, "OMEPRAZOLE": 500, "IBUPROFEN": 100})
    plain = client.get("/side-effects/Nausea/drugs").json()["drugs"]
    assert plain[0]["name"] != "acetaminophen"
    body = client.get("/side-effects/Nausea/drugs?mentioned=Parol&mentioned=Nurofen").json()
    first, second = body["drugs"][:2]
    assert (first["name"], first["mentioned_in_note"], first["on_label"]) == ("acetaminophen", True, False)
    assert (second["name"], second["mentioned_in_note"], second["on_label"]) == ("ibuprofen", True, True)
    assert [d["name"] for d in body["drugs"]].count("ibuprofen") == 1
    assert all(not d["mentioned_in_note"] for d in body["drugs"][2:])
    assert len(client.get("/side-effects/Nausea/drugs?limit=1&mentioned=Nurofen").json()["drugs"]) == 1


# ---------- causes that are not medicines ----------

def test_factors_found_in_the_note():
    note = "Slept 3 hours, drank 4 coffees and didn't drink much water. Exam tomorrow, so stressed."
    assert {f["id"]: f["words"] for f in note_factors(note)} == {
        "sleep": ["Slept 3 hours"], "stress": ["Exam", "stressed"],
        "water": ["didn't drink much water"], "caffeine": ["4 coffees"]}


@pytest.mark.parametrize("note", ["I didn't drink alcohol.", "No stress at all.", "one coffee", "Slept 8 hours"])
def test_factors_not_found(note):
    assert note_factors(note) == []


def test_allergies_from_the_profile_count():
    assert note_factors("Itchy", allergies=["pollen", " "]) == [
        {"id": "allergy", "title": "Allergy to the medicine or an ingredient in it", "words": ["allergy: pollen"]}]


# ---------- possible causes ----------

def gemini(*causes, symptom="Headache"):
    return lambda prompt: json.dumps({"symptoms": [{"symptom": symptom, "causes": [
        {"title": t, "text": x, "category": c, "based_on": b, "medicine": m} for t, x, c, b, m in causes]}]})


GOOD = [
    ("Dehydration", "Not drinking enough fluids can cause headaches.", "daily_life", "", ""),
    ("Tension", "Tight neck muscles may cause a headache.", "health", "", ""),
    ("Eye strain", "Long reading can cause headaches.", "daily_life", "", ""),
]


def test_note_puts_sleep_on_top_and_gemini_causes_are_kept():
    body = symptom_causes("Slept 3 hours, now my head hurts", ["Headache"], ask_fn=gemini(*GOOD), today=THURSDAY)
    titles = [c["title"] for c in body["symptoms"][0]["causes"]]
    assert body["method"] == "gemini"
    assert titles == ["Not enough sleep", "Dehydration", "Tension", "Eye strain"]
    assert body["symptoms"][0]["causes"][0]["based_on"] == ["Slept 3 hours"]


def test_gemini_cause_with_the_users_words_is_ranked_first():
    body = symptom_causes("Had three beers last night, head hurts", ["Headache"], today=THURSDAY,
                          ask_fn=gemini(*GOOD, ("Alcohol", "Alcohol can cause a headache the next day.",
                                                "daily_life", "Had three beers", "")))
    first = body["symptoms"][0]["causes"][0]
    assert (first["title"], first["factor"], first["based_on"]) == ("Alcohol", "alcohol", ["Had three beers"])


@pytest.mark.parametrize("bad", [
    ("Migraine", "You have migraine.", "health", "", ""),                    # diagnosis, no may/can
    ("Migraine", "You definitely have migraine, it can hurt.", "health", "", ""),
    ("Medicine", "You should stop taking it, it can cause this.", "medicines", "", ""),
    ("Tumour", "A tumour causes this.", "health", "", ""),                   # no may/can
])
def test_unsafe_causes_are_dropped(bad):
    body = symptom_causes("Head hurts", ["Headache"], ask_fn=gemini(bad, *GOOD), today=THURSDAY)
    assert [c["title"] for c in body["symptoms"][0]["causes"]] == ["Dehydration", "Tension", "Eye strain"]


def test_based_on_words_must_be_in_the_note():
    body = symptom_causes("Head hurts", ["Headache"], today=THURSDAY,
                          ask_fn=gemini(("Stress", "Stress can cause this.", "daily_life", "busy week at work", ""), *GOOD))
    assert body["symptoms"][0]["causes"][0]["based_on"] == []


def test_a_short_course_that_ended_long_before_is_never_a_cause():
    meds = [{"name": "omeprazole", "type": "set_days", "start_date": "2026-12-01", "days": 5}]
    body = symptom_causes("Head hurts", ["Headache"], medicines=meds, today=THURSDAY, ask_fn=gemini(
        ("Omeprazole", "Omeprazole can cause headaches.", "medicines", "", "omeprazole"), *GOOD))
    assert "Omeprazole" not in [c["title"] for c in body["symptoms"][0]["causes"]]


def test_a_course_that_fits_the_dates_can_be_a_cause():
    meds = [{"name": "omeprazole", "type": "set_days", "start_date": "2026-12-01", "days": 5}]
    body = symptom_causes("Headache since December 3", ["Headache"], medicines=meds, today=THURSDAY, ask_fn=gemini(
        ("Omeprazole", "Omeprazole can cause headaches.", "medicines", "", "omeprazole"), *GOOD))
    assert body["symptom_date"] == "2026-12-03"
    assert body["symptoms"][0]["causes"][0]["medicine"] == "omeprazole"


def test_too_few_gemini_causes_are_filled_from_the_general_list():
    body = symptom_causes("Head hurts", ["Headache"], ask_fn=gemini(GOOD[0]), today=THURSDAY)
    causes = body["symptoms"][0]["causes"]
    assert len(causes) == 3 and causes[0]["source"] == "gemini" and causes[1]["source"] == "general"


@pytest.mark.parametrize("answer", ["nonsense", "{}", '{"symptoms": 3}', '{"symptoms": []}'])
def test_without_a_usable_gemini_answer_only_the_general_list(answer):
    body = symptom_causes("Slept 3 hours, head hurts", ["Headache"], ask_fn=lambda p: answer, today=THURSDAY)
    assert body["method"] == "general" and body["warning"]
    causes = body["symptoms"][0]["causes"]
    assert all(c["source"] == "general" for c in causes)
    assert causes[0]["title"] == "Not enough sleep" and causes[0]["based_on"] == ["Slept 3 hours"]


def test_without_permission_gemini_is_not_called(monkeypatch):
    def must_not_run(*args, **kwargs):
        raise AssertionError("Gemini was called without permission")

    monkeypatch.setattr(causes_module, "ask_gemini", must_not_run)
    body = client.post("/symptom-causes", json={"note": "Head hurts", "symptoms": ["Headache"]}).json()
    assert body["method"] == "general" and body["warning"] is None


def test_endpoint_without_symptoms_and_without_a_gemini_key(monkeypatch):
    monkeypatch.delenv("GEMINI_API_KEY", raising=False)
    assert client.post("/symptom-causes", json={"note": "Fine", "symptoms": []}).json()["symptoms"] == []
    body = client.post("/symptom-causes", json={"note": "Head hurts", "symptoms": ["Headache"],
                                                "use_ai": True}).json()
    assert body["method"] == "general" and "GEMINI_API_KEY" in body["warning"]


# ---------- time in the timing rule ----------

def test_since_in_the_note_moves_the_symptom_date_for_the_timing_rule():
    meds = [{"name": "omeprazole", "type": "set_days", "start_date": "2026-12-01", "days": 5}]
    late = client.post("/report", json={"medicines": meds, "note": "My head hurts",
                                        "note_date": "2026-12-24", "use_ai": False}).json()
    early = client.post("/report", json={"medicines": meds, "note": "My head hurts since December 3",
                                         "note_date": "2026-12-24", "use_ai": False}).json()
    assert late["results"][0]["matches"][0]["timing"]["status"] == "after_end"
    assert late["results"][0]["possible_cause"] is False
    assert early["note"]["symptom_date"] == "2026-12-03"
    assert early["results"][0]["matches"][0]["timing"]["status"] == "while_taking"


# ---------- weekly summary: regular and short-term medicines ----------

def test_weekly_summary_keeps_regular_and_short_term_medicines_apart():
    days = [{"date": "2026-12-21", "notes": 1, "symptoms": ["Nausea"], "level": "info"},
            {"date": "2026-12-27", "notes": 1, "symptoms": [], "level": "none"}]
    medicines = [
        {"name": "warfarin", "type": "regular", "start_date": "2026-01-01"},
        {"name": "Augmentin", "type": "set_days", "start_date": "2026-12-18", "days": 5},
        {"name": "Parol", "type": "until_better", "start_date": "2026-12-26"},
        {"name": "Largopen", "type": "set_days", "start_date": "2026-11-01", "days": 5},  # ended before
        "omeprazole",
    ]
    body = client.post("/weekly-summary", json={"days": days, "medicines": medicines}).json()
    assert "Regular medicines: warfarin." in body["text"]
    assert "Short-term medicines: Augmentin (finished on 22 December), Parol (until you feel better)." in body["text"]
    assert "Other medicines: omeprazole." in body["text"]
    assert "Largopen" not in body["text"]
    assert body["medicines"]["short_term"][0] == {"name": "Augmentin", "end_date": "2026-12-22", "finished": True}


def test_weekly_summary_without_medicine_types():
    days = [{"date": "2026-12-21", "notes": 1, "symptoms": [], "level": "none"}]
    body = client.post("/weekly-summary", json={"days": days, "medicines": ["omeprazole"]}).json()
    assert body["text"].endswith("Medicines: omeprazole.")
