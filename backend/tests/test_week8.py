"""Week 8 (Student 1): medicine dates and the timing rule, "Did you forget a medicine?",
general possible causes, pregnancy and ingredient allergies, FDA counts in words, PDF choices."""

from datetime import date

import pytest
from fastapi.testclient import TestClient

import app.openfda as openfda
import app.pdf_report as pdf_report
from app.main import app
from app.medicines import schedule, timing
from app.openfda import reported_level, substance_name

client = TestClient(app)
TODAY = date(2026, 12, 20)


# ---------- medicine dates ----------

def test_set_days_gets_an_end_date():
    med = schedule({"name": "Augmentin", "type": "set_days", "start_date": "2026-12-10", "days": 7}, TODAY)
    assert med == {"name": "Augmentin", "type": "set_days", "start_date": "2026-12-10",
                   "end_date": "2026-12-16", "status": "finished"}


def test_status_of_regular_and_future_medicines():
    assert schedule({"name": "warfarin", "type": "regular", "start_date": "2026-01-01"}, TODAY)["status"] == "active"
    assert schedule({"name": "warfarin", "start_date": "2026-12-25"}, TODAY)["status"] == "not_started"
    assert schedule("warfarin", TODAY)["status"] is None


@pytest.mark.parametrize("noted, status, fits, days", [
    ("2026-12-05", "before_start", False, 5),
    ("2026-12-10", "while_taking", True, 1),
    ("2026-12-14", "while_taking", True, 5),
    ("2026-12-18", "after_end_recent", True, 2),
    ("2026-12-25", "after_end", False, 9),
])
def test_timing_rule(noted, status, fits, days):
    med = {"name": "ibuprofen", "start_date": "2026-12-10", "end_date": "2026-12-16"}
    result = timing(med, noted)
    assert (result["status"], result["fits"], result["days"]) == (status, fits, days)


def test_timing_unknown_without_dates():
    assert timing({"name": "ibuprofen"}, "2026-12-14")["status"] == "unknown"


def test_report_with_dates_and_timing():
    body = client.post("/report", json={
        "medicines": [{"name": "omeprazole", "type": "set_days", "start_date": "2026-12-01", "days": 3},
                      {"name": "Aspirn", "type": "regular", "start_date": "2026-12-10"}],
        "note": "I feel sick today.", "note_date": "2026-12-20", "use_ai": False}).json()
    assert body["note"]["date"] == "2026-12-20"
    assert [(m["drug"], m["end_date"]) for m in body["medicines"]] == [
        ("omeprazole", "2026-12-03"), ("aspirin", None)]
    nausea = body["results"][0]
    timing_of = {m["drug"]: m["timing"]["status"] for m in nausea["matches"]}
    assert timing_of == {"omeprazole": "after_end", "aspirin": "while_taking"}
    assert nausea["possible_cause"] is True  # aspirin was being taken


def test_possible_cause_false_when_no_dates_fit():
    body = client.post("/check", json={
        "medicines": [{"name": "omeprazole", "start_date": "2026-12-15"}],
        "symptoms": ["Nausea"], "noted_on": "2026-12-10"}).json()
    result = body["results"][0]
    assert result["is_known_side_effect"] is True
    assert result["possible_cause"] is False
    assert "cannot be the cause" in result["matches"][0]["timing"]["message"]


def test_plain_names_still_work():
    body = client.post("/check", json={"medicines": ["aspirin"], "symptoms": ["Nausea"]}).json()
    assert body["results"][0]["matches"][0]["timing"]["status"] == "unknown"


# ---------- FDA counts in words ----------

def test_reported_level():
    assert reported_level(500, 10_000) == ("often", "Often reported")
    assert reported_level(50, 10_000) == ("rarely", "Rarely reported")
    assert reported_level(0, 10_000) == ("none", "Not reported to the FDA")
    assert reported_level(None, 10_000) == (None, None)


def test_check_gives_fda_text(monkeypatch):
    monkeypatch.setattr(openfda, "_ask_openfda", lambda drug, side_effect: 1_000_000 if side_effect is None else 20)
    match = client.post("/check", json={"medicines": ["aspirin"], "symptoms": ["Nausea"]}).json()[
        "results"][0]["matches"][0]
    assert (match["fda_reports"], match["fda_level"], match["fda_text"]) == (20, "rarely", "Rarely reported")


def test_substance_names():
    assert substance_name("LEVOTHYROXINE SODIUM") == "levothyroxine"
    assert substance_name("AMLODIPINE BESYLATE") == "amlodipine"


# ---------- "Did you forget a medicine?" ----------

FAKE_REACTION_DRUGS = {"WARFARIN SODIUM": 900, "IBUPROFEN": 500, "OMEPRAZOLE": 30, "OMEPRAZOLE MAGNESIUM": 20,
                       "SOME RARE DRUG": 5000}


@pytest.fixture
def reaction_drugs(monkeypatch):
    monkeypatch.setattr(openfda, "_ask_reaction_drugs", lambda side_effect: FAKE_REACTION_DRUGS)


def test_symptom_drugs_sorted_by_fda_reports(reaction_drugs):
    body = client.get("/side-effects/nausea/drugs").json()
    assert body["symptom"] == "Nausea" and body["source"] == "openfda"
    assert [(d["name"], d["reports"]) for d in body["drugs"]] == [
        ("warfarin", 900), ("ibuprofen", 500), ("omeprazole", 50), ("aspirin", 0)]
    assert body["drugs"][2]["frequency"] == "21%"


def test_symptom_drugs_leave_out_what_the_user_takes(reaction_drugs):
    body = client.get("/side-effects/Nausea/drugs", params={"exclude": ["Orfarin", "Coraspin"], "limit": 1}).json()
    assert [d["name"] for d in body["drugs"]] == ["ibuprofen"]


def test_symptom_drugs_without_openfda(monkeypatch):
    monkeypatch.setattr(openfda, "_ask_reaction_drugs", lambda side_effect: None)
    body = client.get("/side-effects/Nausea/drugs").json()
    assert body["source"] == "labels"
    assert body["drugs"][0]["name"] == "omeprazole"  # highest label frequency
    assert body["drugs"][0]["reports"] is None


def test_symptom_drugs_unknown_symptom():
    assert client.get("/side-effects/feeling%20blue/drugs").status_code == 404


def test_possible_causes():
    body = client.get("/possible-causes").json()
    assert [c["category"] for c in body["categories"]] == ["medicines", "health", "daily_life"]
    assert any("sleep" in cause for cause in body["categories"][2]["causes"])


# ---------- safety: pregnancy and ingredients ----------

def safety(**body):
    response = client.post("/safety", json=body)
    assert response.status_code == 200
    return response.json()


def test_pregnancy_is_its_own_check():
    body = safety(medicines=["warfarin", "Nurofen", "Parol"], pregnant=True)
    found = {(a["drug"], a["severity"]) for a in body["pregnancy_alerts"]}
    assert ("warfarin", "contraindicated") in found       # contraindications section
    assert ("ibuprofen", "warning") in found               # pregnancy section: "fetal harm"
    assert body["pregnancy_alerts"][0]["severity"] == "contraindicated"
    assert body["condition_alerts"] == []


def test_negated_risk_is_not_a_warning():
    alert = safety(medicines=["Largopen"], pregnant=True)["pregnancy_alerts"][0]
    assert (alert["drug"], alert["severity"]) == ("amoxicillin", "info")  # "no evidence of harm to the fetus"


def test_pregnancy_advice_in_the_warnings_section():
    alert = safety(medicines=["Apranax Fort"], pregnant=True)["pregnancy_alerts"][0]
    assert (alert["drug"], alert["severity"]) == ("naproxen", "warning")
    assert alert["evidence"][0]["mentions"] == "not to use"


def test_ingredients_of_one_medicine_are_not_an_interaction():
    assert safety(medicines=["Augmentin BID"])["interactions"] == []
    pair = safety(medicines=["Augmentin BID", "Largopen"])["interactions"]
    assert [i["drugs"] for i in pair] == [["amoxicillin", "clavulanate"]]  # amoxicillin twice: compared


def test_breastfeeding():
    body = safety(medicines=["Parol"], conditions=["emziriyorum"])
    assert body["pregnancy"] == {"pregnant": False, "breastfeeding": True}
    assert [(a["status"], a["drug"], a["severity"]) for a in body["pregnancy_alerts"]] == [
        ("breastfeeding", "acetaminophen", "info")]


def test_no_pregnancy_alerts_when_not_pregnant():
    assert safety(medicines=["warfarin"])["pregnancy_alerts"] == []


def test_bee_product_allergy_from_turkish_list():
    body = safety(medicines=["Apiks", "Nurofen"], allergies=["arı ürünü"])
    alert = body["allergy_alerts"][0]
    assert (alert["drug"], alert["type"]) == ("Apiks", "ingredient")
    assert "propolis" in alert["message"]
    assert body["unrecognized"]["allergies"] == []


def test_bee_product_allergy_from_label_ingredients():
    body = safety(medicines=["Parol"], allergies=["bee products"])
    assert [(a["drug"], a["evidence"][0]["mentions"]) for a in body["allergy_alerts"]] == [("Parol", "beeswax")]


def test_pollen_allergy():
    body = safety(medicines=["Apiks", "Propolin"], allergies=["polen"])
    kinds = {a["drug"]: a["type"] for a in body["allergy_alerts"]}
    assert kinds == {"Apiks": "ingredient", "Propolin": "related_ingredient"}


def test_drug_class_allergy_still_works():
    body = safety(medicines=["Largopen"], allergies=["penisilin"])
    assert body["allergy_alerts"][0]["type"] == "same_group"


# ---------- PDF ----------

@pytest.fixture
def pdf_text(monkeypatch):
    """Every text the PDF writes, without reading the PDF file."""
    written = []
    line, table = pdf_report._line, pdf_report._table

    def spy_line(pdf, text, *args, **kwargs):
        written.append(text)
        return line(pdf, text, *args, **kwargs)

    def spy_table(pdf, header, rows, widths):
        written.append(" | ".join(header))
        written.extend(" | ".join(r) for r in rows)
        return table(pdf, header, rows, widths)

    monkeypatch.setattr(pdf_report, "_line", spy_line)
    monkeypatch.setattr(pdf_report, "_table", spy_table)
    return written


REPORT = {
    "patient": {"name": "Jane Doe", "blood_type": "A Rh+", "pregnant": True,
                "allergies": ["penicillin"], "conditions": ["asthma", "pregnant"]},
    "medicines": [{"name": "omeprazole", "type": "regular", "start_date": "2026-12-01"}, "Aspirn"],
    "entries": [{"date": "2026-12-10", "note": "I feel sick", "symptoms": ["Nausea"]},
                {"date": "2026-12-11", "note": "Pain in my chest", "symptoms": ["Chest pain"]}],
}


def test_pdf_patient_lines(pdf_text):
    assert client.post("/report/pdf", json=REPORT).status_code == 200
    assert "Blood type: A Rh+" in pdf_text
    assert "Diseases: asthma" in pdf_text          # pregnancy is not a disease
    assert "Pregnancy: pregnant" in pdf_text


def test_pdf_frequency_and_fda_words(pdf_text):
    client.post("/report/pdf", json=REPORT)
    header = next(t for t in pdf_text if t.startswith("Symptom | Medicine"))
    assert "Label frequency" in header and "FDA reports" in header
    assert not any("on label" in t for t in pdf_text)
    assert any(t.startswith("Nausea | omeprazole | 21% |") and "Often reported" in t for t in pdf_text)


def test_pdf_without_any_frequency_has_no_frequency_column(pdf_text):
    client.post("/report/pdf", json={**REPORT, "medicines": ["aspirin"]})
    header = next(t for t in pdf_text if t.startswith("Symptom | Medicine"))
    assert "Label frequency" not in header


def test_pdf_medicine_dates(pdf_text):
    client.post("/report/pdf", json=REPORT)
    assert any(t.startswith("omeprazole | omeprazole | Regularly | since 2026-12-01") for t in pdf_text)


def test_pdf_parts_can_be_left_out(pdf_text):
    client.post("/report/pdf", json={**REPORT, "include": {"patient": False, "diary_notes": False}})
    assert not any(t.startswith("Blood type") for t in pdf_text)
    assert "Date | Symptoms found" in pdf_text
    assert not any("I feel sick" in t for t in pdf_text)


def test_pdf_marks_chest_pain_as_emergency(monkeypatch):
    written = []
    real = pdf_report.FPDF.multi_cell

    def spy(self, w, h=None, text="", *args, **kwargs):
        written.append(text)
        return real(self, w, h, text, *args, **kwargs)

    monkeypatch.setattr(pdf_report.FPDF, "multi_cell", spy)
    client.post("/report/pdf", json=REPORT)
    assert any(t.startswith("EMERGENCY SYMPTOMS NOTED: Chest pain (2026-12-11)") for t in written)
    assert pdf_report.is_emergency("chest pain")


def test_combination_medicine_in_report_keeps_its_dates():
    body = client.post("/check", json={
        "medicines": [{"name": "Augmentin BID", "type": "set_days", "start_date": "2026-12-10", "days": 7}],
        "symptoms": ["Nausea"], "noted_on": "2026-12-12"}).json()
    assert [(m["query"], m["drug"], m["end_date"]) for m in body["medicines"]] == [
        ("Augmentin BID", "amoxicillin", "2026-12-16"), ("Augmentin BID", "clavulanate", "2026-12-16")]


# ---------- emergency card: pregnancy ----------

CARD = {"name": "Jane", "blood_type": "A Rh+", "conditions": ["asthma"], "medicines": ["Parol"]}


def test_emergency_card_pregnancy_flag():
    card = client.post("/emergency-card", json={**CARD, "pregnant": True}).json()
    assert card["pregnancy"] == "Pregnant"
    assert card["conditions"] == ["asthma"]


def test_emergency_card_pregnancy_from_conditions():
    card = client.post("/emergency-card", json={**CARD, "conditions": ["asthma", "hamile", "emziriyorum"]}).json()
    assert card["pregnancy"] == "Pregnant and breastfeeding"
    assert card["conditions"] == ["asthma"]  # not a disease


def test_emergency_card_without_pregnancy():
    assert client.post("/emergency-card", json=CARD).json()["pregnancy"] is None


def test_emergency_card_pdf_shows_pregnancy(monkeypatch):
    written = []
    real = pdf_report.FPDF.multi_cell

    def spy(self, w, h=None, text="", *args, **kwargs):
        written.append(text)
        return real(self, w, h, text, *args, **kwargs)

    monkeypatch.setattr(pdf_report.FPDF, "multi_cell", spy)
    response = client.post("/emergency-card/pdf", json={**CARD, "breastfeeding": True})
    assert response.status_code == 200
    assert "Breastfeeding" in written
