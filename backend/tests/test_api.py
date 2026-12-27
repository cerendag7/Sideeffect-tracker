"""Unit tests for the REST API (app/main.py) using the small test database in conftest.py.

Run from the backend folder:
    python -m pytest
"""

import pytest
from fastapi.testclient import TestClient

import app.openfda as openfda
import app.report as report
import app.sider as sider
from app.main import app
from tests.conftest import FAKE_FDA_REPORTS

client = TestClient(app)


# ---------- GET / ----------

def test_root_says_ok():
    response = client.get("/")
    assert response.status_code == 200
    assert response.json()["status"] == "ok"


# ---------- GET /drugs ----------

def test_search_returns_names_starting_with_text():
    response = client.get("/drugs", params={"search": "INS"})
    assert response.status_code == 200
    assert response.json() == ["insulin aspart", "insulin lispro"]


def test_search_respects_limit():
    assert client.get("/drugs", params={"search": "", "limit": 2}).json() == [
        "acetaminophen",
        "aspirin",
    ]


def test_search_with_no_match_returns_empty_list():
    assert client.get("/drugs", params={"search": "zzz"}).json() == []


# ---------- GET /drugs/{name}/side-effects ----------

def test_side_effects_of_a_drug():
    data = client.get("/drugs/aspirin/side-effects").json()
    assert data["drug"] == "aspirin"
    assert data["count"] == 2
    # no frequencies -> A-Z order
    assert [item["side_effect"] for item in data["side_effects"]] == ["Diarrhoea", "Nausea"]
    assert data["side_effects"][0]["frequency"] is None


@pytest.mark.parametrize("typed", ["Aspirin", "ASPIRIN", "  aspirin  ", "aspirn", "asprin"])
def test_case_and_small_spelling_mistakes_are_accepted(typed):
    response = client.get(f"/drugs/{typed}/side-effects")
    assert response.status_code == 200
    assert response.json()["drug"] == "aspirin"
    assert response.json()["query"] == typed


def test_alias_paracetamol_finds_acetaminophen():
    assert client.get("/drugs/paracetamol/side-effects").json()["drug"] == "acetaminophen"


def test_most_frequent_side_effect_comes_first():
    items = client.get("/drugs/omeprazole/side-effects").json()["side_effects"]
    assert [item["side_effect"] for item in items] == ["Nausea", "Headache"]


def test_two_forms_of_one_drug_keep_the_higher_frequency():
    items = client.get("/drugs/omeprazole/side-effects").json()["side_effects"]
    nausea = items[0]
    assert nausea["frequency"] == "21%"
    assert nausea["freq_upper"] == 0.21


# ---------- SIDER + OnSIDES together ----------

def test_drug_only_in_onsides_is_found_with_boxed_warning():
    data = client.get("/drugs/warfarin/side-effects").json()
    assert data["drug"] == "warfarin"
    haemorrhage, nausea = data["side_effects"]  # no frequencies -> A-Z
    assert haemorrhage["side_effect"] == "Haemorrhage"
    assert haemorrhage["boxed_warning"] is True
    assert haemorrhage["sources"] == ["OnSIDES"]
    assert nausea["boxed_warning"] is False


def test_drug_in_both_sources_is_one_merged_list():
    items = client.get("/drugs/ibuprofen/side-effects").json()["side_effects"]
    dizziness, nausea = items
    # SIDER gives the frequency, OnSIDES has no frequency: the SIDER one is kept
    assert dizziness["frequency"] == "1%"
    assert dizziness["sources"] == ["OnSIDES", "SIDER"]
    assert nausea["frequency"] is None
    assert nausea["sources"] == ["OnSIDES"]


def test_sider_only_drug_has_no_boxed_warning():
    items = client.get("/drugs/omeprazole/side-effects").json()["side_effects"]
    assert all(item["boxed_warning"] is False for item in items)
    assert all(item["sources"] == ["SIDER"] for item in items)


def test_drug_names_are_not_repeated_when_in_both_sources():
    assert client.get("/drugs", params={"search": "ibu"}).json() == ["ibuprofen"]


# ---------- other names of a drug (app/drug_aliases.py) ----------

@pytest.mark.parametrize("typed", ["adrenaline", "Epinephrine", "adrenalin", "epinefrine"])
def test_both_names_and_their_typos_find_the_same_drug(typed):
    assert client.get(f"/drugs/{typed}/side-effects").json()["drug"] == "epinephrine"


def test_two_names_of_one_drug_give_one_merged_list():
    items = client.get("/drugs/adrenaline/side-effects").json()["side_effects"]
    headache, haemorrhage = items
    assert headache["frequency"] == "5%"                 # from the SIDER name "adrenaline"
    assert headache["sources"] == ["OnSIDES", "SIDER"]
    assert haemorrhage["boxed_warning"] is True          # from the OnSIDES name "epinephrine"


def test_drug_list_shows_one_name_and_finds_the_other():
    assert "adrenaline" not in client.get("/drugs", params={"search": "", "limit": 100}).json()
    assert client.get("/drugs", params={"search": "adren"}).json() == ["epinephrine"]


def test_alias_of_a_drug_that_is_not_in_the_database_is_not_listed():
    # "salbutamol" -> "albuterol" is in the alias table, but the test database has no albuterol
    assert client.get("/drugs", params={"search": "salb"}).json() == []
    assert client.get("/drugs/salbutamol/side-effects").status_code == 404


@pytest.mark.parametrize("limit", [0, -1, 101])
def test_search_limit_must_be_between_1_and_100(limit):
    assert client.get("/drugs", params={"limit": limit}).status_code == 422


def test_unknown_drug_returns_404_with_suggestions():
    response = client.get("/drugs/insulin/side-effects")
    assert response.status_code == 404
    assert set(response.json()["detail"]["suggestions"]) == {"insulin aspart", "insulin lispro"}


def test_nonsense_drug_returns_404_without_suggestions():
    response = client.get("/drugs/xyz/side-effects")
    assert response.status_code == 404
    assert response.json()["detail"]["suggestions"] == []


# ---------- GET /side-effects ----------

def test_side_effect_names_are_listed_a_to_z():
    assert client.get("/side-effects").json() == [
        "Abdominal pain",
        "Diarrhoea",
        "Dizziness",
        "Haemorrhage",
        "Headache",
        "Nausea",
    ]


# ---------- POST /check ----------

def test_check_finds_known_side_effects():
    response = client.post(
        "/check",
        json={"medicines": ["Aspirn", "omeprazole", "xyz"], "symptoms": ["nausea", "Headache", "Feeling sad"]},
    )
    assert response.status_code == 200
    data = response.json()

    no_dates = {"type": None, "start_date": None, "end_date": None, "status": None}
    assert data["medicines"] == [
        {"query": "Aspirn", "drug": "aspirin", **no_dates},
        {"query": "omeprazole", "drug": "omeprazole", **no_dates},
    ]
    assert data["unknown_medicines"] == [{"query": "xyz", "suggestions": []}]

    nausea, headache, sad = data["results"]
    assert nausea["symptom"] == "Nausea"  # written as in SIDER
    assert nausea["is_known_side_effect"] is True
    assert [m["drug"] for m in nausea["matches"]] == ["aspirin", "omeprazole"]
    assert nausea["matches"][1]["frequency"] == "21%"
    assert nausea["matches"][0]["fda_reports"] == FAKE_FDA_REPORTS

    assert [m["drug"] for m in headache["matches"]] == ["omeprazole"]

    assert sad["known_term"] is False
    assert sad["is_known_side_effect"] is False
    assert sad["matches"] == []


def test_check_counts_a_repeated_symptom_once():
    result = client.post(
        "/check", json={"medicines": ["aspirin"], "symptoms": ["Nausea", " nausea ", "", "NAUSEA"]}
    ).json()
    assert [r["symptom"] for r in result["results"]] == ["Nausea"]


def test_check_match_shows_boxed_warning():
    result = client.post("/check", json={"medicines": ["warfarin"], "symptoms": ["haemorrhage"]}).json()
    (match,) = result["results"][0]["matches"]
    assert match["drug"] == "warfarin"
    assert match["boxed_warning"] is True
    assert match["frequency"] is None


def test_check_symptom_that_is_a_term_but_not_a_side_effect_of_these_drugs():
    result = client.post("/check", json={"medicines": ["aspirin"], "symptoms": ["Dizziness"]}).json()
    assert result["results"][0]["known_term"] is True
    assert result["results"][0]["is_known_side_effect"] is False


def test_check_same_medicine_twice_is_counted_once():
    data = client.post("/check", json={"medicines": ["aspirin", "Aspirin"], "symptoms": ["Nausea"]}).json()
    assert len(data["medicines"]) == 1
    assert len(data["results"][0]["matches"]) == 1


def test_check_still_works_when_openfda_is_unreachable(monkeypatch):
    monkeypatch.setattr(openfda, "_ask_openfda", lambda drug, side_effect: None)
    data = client.post("/check", json={"medicines": ["aspirin"], "symptoms": ["Nausea"]}).json()
    assert data["results"][0]["matches"][0]["fda_reports"] is None


def test_check_with_empty_lists():
    data = client.post("/check", json={"medicines": [], "symptoms": []}).json()
    assert data == {"medicines": [], "unknown_medicines": [], "results": []}


@pytest.mark.parametrize(
    "body",
    [
        {"medicines": "aspirin", "symptoms": ["Nausea"]},  # not a list
        {"medicines": ["aspirin"]},                        # symptoms missing
        {},
    ],
)
def test_check_rejects_a_wrong_request_body(body):
    assert client.post("/check", json=body).status_code == 422


# ---------- POST /report ----------

def fake_extract(answer):
    """A stand-in for Student 2's extract_symptoms that returns `answer` without calling Gemini."""
    def extract(note, sider_terms=None, **kwargs):
        assert "Nausea" in sider_terms  # the report passes our SIDER names on
        return answer
    return extract


def test_report_turns_a_note_into_a_report(monkeypatch):
    monkeypatch.setattr(report, "extract_symptoms", fake_extract({
        "symptoms": ["Nausea", "Headache"], "unmatched": ["Brain fog"],
        "gemini_terms": ["Nausea", "Headache", "Brain fog"], "error": None, "message": None,
    }))
    response = client.post("/report", json={"medicines": ["omeprazole"], "note": "I feel sick and my head hurts"})
    assert response.status_code == 200
    data = response.json()

    assert data["note"]["method"] == "gemini"
    assert data["note"]["symptoms"] == ["Nausea", "Headache"]
    assert data["note"]["unmatched"] == ["Brain fog"]
    assert data["note"]["warning"] is None
    assert [r["symptom"] for r in data["results"]] == ["Nausea", "Headache"]
    assert all(r["is_known_side_effect"] for r in data["results"])


def test_report_falls_back_to_keywords_when_gemini_fails(monkeypatch):
    monkeypatch.setattr(report, "extract_symptoms", fake_extract({
        "symptoms": [], "unmatched": [], "gemini_terms": [],
        "error": "api_error", "message": "GEMINI_API_KEY is not set.",
    }))
    data = client.post(
        "/report", json={"medicines": ["ibuprofen"], "note": "I feel dizzy and I have a headache"}
    ).json()

    assert data["note"]["method"] == "dictionary"
    assert "api_error" in data["note"]["warning"]
    assert set(data["note"]["symptoms"]) == {"Dizziness", "Headache"}
    dizziness = next(r for r in data["results"] if r["symptom"] == "Dizziness")
    assert dizziness["matches"][0]["drug"] == "ibuprofen"


def test_report_with_no_symptoms_in_the_note(monkeypatch):
    monkeypatch.setattr(report, "extract_symptoms", fake_extract({
        "symptoms": [], "unmatched": [], "gemini_terms": [], "error": None, "message": None,
    }))
    data = client.post("/report", json={"medicines": ["aspirin"], "note": "Took my pills, all good."}).json()
    assert data["note"]["symptoms"] == []
    assert data["results"] == []


@pytest.mark.parametrize("note", ["", "   "])
def test_report_rejects_an_empty_note(note):
    response = client.post("/report", json={"medicines": ["aspirin"], "note": note})
    assert response.status_code == 400


# ---------- missing database ----------

def test_clear_error_when_database_is_not_built(tmp_path, monkeypatch):
    monkeypatch.setattr(sider, "DB_PATH", tmp_path / "does_not_exist.db")
    response = client.get("/drugs")
    assert response.status_code == 503
    assert "build_db.py" in response.json()["detail"]["message"]
    assert not (tmp_path / "does_not_exist.db").exists()  # no empty file left behind
