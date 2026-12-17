"""Student 2's additions to the API: evidence, AI permission, weekly summary, medicine photo.
Gemini is never called."""

import base64
import json

import pytest
from fastapi.testclient import TestClient

import app.medicine_photo as photo
import app.report as report
import app.symptoms as symptoms
import app.weekly_summary as weekly
from app.main import app

client = TestClient(app)
JPEG = b"\xff\xd8\xff\xe0" + b"0" * 50


def b64(data):
    return base64.b64encode(data).decode()


# ---------- evidence ("Why this alert?") ----------

def test_evidence_has_only_words_that_are_in_the_note():
    answer = json.dumps({"symptoms": [
        {"phrase": "head  IS spinning", "meddra_guess": "Dizziness"},
        {"phrase": "upset stomach", "meddra_guess": "Nausea"},  # not in the note
    ]})
    res = symptoms.extract_symptoms("My Head is\nspinning.", sider_terms=["Dizziness", "Nausea"],
                                    ask_fn=lambda _: answer)
    assert res["evidence"] == {"Dizziness": ["Head is\nspinning"], "Nausea": []}


def test_evidence_does_not_match_inside_a_word():
    assert symptoms.words_in_note("grasshopper", "ass") is None
    assert symptoms.words_in_note("a rash.", "rash") == "rash"


def test_report_sends_evidence(monkeypatch):
    monkeypatch.delenv("GEMINI_API_KEY", raising=False)
    note = client.post("/report", json={"medicines": ["aspirin"], "note": "So Dizzy today"}).json()["note"]
    assert note["evidence"] == {"Dizziness": ["Dizzy"]}


# ---------- AI permission ----------

def test_without_permission_the_note_is_never_sent_to_gemini(monkeypatch):
    def must_not_run(*args, **kwargs):
        raise AssertionError("Gemini was called without permission")

    monkeypatch.setattr(report, "extract_symptoms", must_not_run)
    monkeypatch.setattr(symptoms, "ask_gemini", must_not_run)
    data = client.post("/report", json={"medicines": ["aspirin"], "note": "I feel dizzy", "use_ai": False}).json()
    assert data["note"]["method"] == "dictionary"
    assert data["note"]["symptoms"] == ["Dizziness"]
    assert data["note"]["warning"] is None


def test_empty_note_without_permission():
    assert client.post("/report", json={"medicines": [], "note": "  ", "use_ai": False}).status_code == 400


# ---------- weekly summary ----------

DAYS = [
    {"date": "2026-12-14", "notes": 2, "symptoms": ["Nausea", "nausea", "Headache"], "level": "info"},
    {"date": "2026-12-15", "notes": 1, "symptoms": ["Nausea"], "level": "urgent"},
    {"date": "2026-12-16", "notes": 0, "symptoms": [], "level": "none"},
]


def test_plain_summary_counts_days():
    data = client.post("/weekly-summary", json={"days": DAYS}).json()
    assert data["method"] == "plain"
    assert data["text"].startswith("You wrote 3 notes on 2 days. Most often: Nausea (2 days), Headache (1 day).")
    assert "On 15 December you wrote about a symptom that can be an emergency." in data["text"]


def test_summary_of_an_empty_week():
    assert client.post("/weekly-summary", json={"days": []}).json()["text"] == "There are no checked notes in this week."


def ask_weekly(monkeypatch, text):
    seen = []

    def fake(prompt, **kwargs):
        seen.append(prompt)
        return json.dumps({"summary": text})

    monkeypatch.setattr(weekly, "ask_gemini", fake)
    return client.post("/weekly-summary", json={"days": DAYS, "use_ai": True}).json(), seen


def test_ai_summary_is_used_when_it_fits_the_facts(monkeypatch):
    data, seen = ask_weekly(monkeypatch, "You wrote 3 notes this week. Nausea came up on 2 days.")
    assert data["method"] == "gemini"
    assert data["text"].startswith("You wrote 3 notes this week.")
    assert "emergency number" in data["text"]  # added by code, not by Gemini
    assert len(seen) == 1


@pytest.mark.parametrize("text", [
    "Nausea came up on 5 days.",                        # wrong number
    "You had nausea and dizziness.",                    # a symptom that was not given
    "Nausea came up. You should stop taking aspirin.",  # advice
    "",
])
def test_ai_summary_that_adds_something_is_not_used(monkeypatch, text):
    data, _ = ask_weekly(monkeypatch, text)
    assert data["method"] == "plain"
    assert data["text"].startswith("You wrote 3 notes on 2 days.")


def test_summary_works_when_gemini_fails(monkeypatch):
    monkeypatch.delenv("GEMINI_API_KEY", raising=False)
    data = client.post("/weekly-summary", json={"days": DAYS, "use_ai": True}).json()
    assert data["method"] == "plain"
    assert "GEMINI_API_KEY" in data["warning"]


# ---------- medicine from a photo ----------

def read(items, data=JPEG):
    return photo.read_medicine_photo(b64(data), ask_fn=lambda _p, _i: json.dumps({"items": items}))["items"]


def test_photo_finds_the_database_name():
    (item,) = read([{"brand": "Parol", "ingredient": "paracetamol", "strength": "500 mg"}])
    assert item == {"brand": "Parol", "ingredient": "paracetamol", "strength": "500 mg",
                    "drug": "acetaminophen", "suggestions": []}


def test_photo_salt_is_left_out():
    (item,) = read([{"brand": "X", "ingredient": "Omeprazole sodium", "strength": ""}])
    assert item["drug"] == "omeprazole"


def test_photo_similar_name_is_only_a_suggestion():
    """esomeprazole is another medicine than omeprazole."""
    (item,) = read([{"brand": "Nexium", "ingredient": "esomeprazole", "strength": "40 mg"}])
    assert item["drug"] is None
    assert item["suggestions"] == ["omeprazole"]


def test_photo_with_two_ingredients_and_a_repeated_one():
    items = read([{"brand": "A", "ingredient": n, "strength": ""} for n in ("ibuprofen", "aspirin", "Aspirin")])
    assert [i["drug"] for i in items] == ["ibuprofen", "aspirin"]


def test_photo_endpoint_errors(monkeypatch):
    monkeypatch.delenv("GEMINI_API_KEY", raising=False)
    assert client.post("/medicine-from-photo", json={"image_base64": "not base64!"}).status_code == 400
    assert client.post("/medicine-from-photo", json={"image_base64": b64(b"%PDF-1.7")}).status_code == 400
    assert client.post("/medicine-from-photo", json={"image_base64": b64(JPEG)}).status_code == 503


def test_photo_unusable_gemini_answer():
    for raw in ("nonsense", "{}", '{"items": 3}'):
        with pytest.raises(photo.PhotoReadingFailed):
            photo.read_medicine_photo(b64(JPEG), ask_fn=lambda _p, _i, raw=raw: raw)


def test_gemini_request_carries_the_photo(monkeypatch):
    """The real google-genai request objects are built; only the network call is replaced."""
    from google import genai

    calls = []

    class FakeClient:
        def __init__(self, api_key):
            self.models = self

        def generate_content(self, **kwargs):
            calls.append(kwargs)
            return type("Answer", (), {"text": '{"items": []}'})()

    monkeypatch.setattr(genai, "Client", FakeClient)
    monkeypatch.setenv("GEMINI_API_KEY", "test")
    response = client.post("/medicine-from-photo", json={"image_base64": b64(JPEG)})
    assert response.json() == {"items": []}
    part, prompt = calls[0]["contents"]
    assert part.inline_data.mime_type == "image/jpeg" and part.inline_data.data == JPEG
    assert calls[0]["config"].response_schema is not None
