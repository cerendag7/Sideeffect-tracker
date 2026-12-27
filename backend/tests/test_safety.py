"""Interaction, double medicine, allergy and disease warnings: POST /safety (app/safety.py).

The labels are the short made-up ones in conftest.FAKE_LABELS.
"""

import app.labels as labels
from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def safety(medicines, allergies=(), conditions=()):
    response = client.post("/safety", json={
        "medicines": medicines, "allergies": list(allergies), "conditions": list(conditions)})
    assert response.status_code == 200
    return response.json()


def test_medicines_by_brand_and_ingredient():
    body = safety(["Coraspin", "Augmentin BID", "xyzzy"])
    assert body["medicines"] == [{"query": "Coraspin", "drugs": ["aspirin"]},
                                 {"query": "Augmentin BID", "drugs": ["amoxicillin", "clavulanate"]}]
    assert body["unknown_medicines"][0]["query"] == "xyzzy"


def test_interaction_found_by_name_with_the_label_sentence():
    item = safety(["Coraspin", "warfarin"])["interactions"][0]
    assert item["drugs"] == ["aspirin", "warfarin"]
    assert item["severity"] == "interaction"
    evidence = item["evidence"][0]
    assert evidence["label_of"] == "warfarin" and evidence["section"] == "drug_interactions"
    assert "aspirin" in evidence["text"]


def test_interaction_found_by_drug_class():
    # the warfarin label says "NSAIDs"; Nurofen is ibuprofen, an NSAID (ATC M01AE01)
    item = safety(["Nurofen", "Orfarin"])["interactions"][0]
    assert item["drugs"] == ["ibuprofen", "warfarin"]
    assert {"label_of": "warfarin", "section": "drug_interactions", "mentions": "nsaid"}.items() <= \
        item["evidence"][0].items()


def test_no_interaction():
    assert safety(["Parol", "omeprazole"])["interactions"] == []


def test_same_ingredient_twice():
    doubles = safety(["Parol", "Minoset"])["doubles"]
    assert doubles == [{"type": "same_ingredient", "name": "acetaminophen", "drugs": ["acetaminophen"],
                        "medicines": ["Parol", "Minoset"]}]


def test_two_nsaids():
    doubles = safety(["Nurofen", "Apranax Fort"])["doubles"]
    assert doubles == [{"type": "same_class", "name": "NSAIDs", "drugs": ["ibuprofen", "naproxen"]}]


def test_low_dose_aspirin_is_not_an_anticoagulant_double():
    assert safety(["Coraspin", "warfarin"])["doubles"] == []


def test_penicillin_allergy_and_augmentin():
    alerts = safety(["Augmentin BID"], allergies=["Penisilin"])["allergy_alerts"]
    amoxicillin = next(a for a in alerts if a["drug"] == "amoxicillin")
    assert amoxicillin["type"] == "same_group"
    assert "penicillin" in amoxicillin["evidence"][0]["text"]


def test_allergy_to_the_medicine_itself():
    alerts = safety(["Nurofen"], allergies=["ibuprofen"])["allergy_alerts"]
    assert alerts[0]["type"] == "is_allergen"


def test_aspirin_allergy_warns_for_other_nsaids():
    alerts = safety(["Nurofen"], allergies=["aspirin"])["allergy_alerts"]
    assert alerts[0]["drug"] == "ibuprofen" and alerts[0]["type"] == "same_group"


def test_disease_warnings_turkish_words():
    body = safety(["warfarin", "Nurofen", "Parol"],
                  conditions=["Hamileyim", "astım", "karaciğer hastalığı", "düşük tansiyon"])
    found = {(a["matched"], a["drug"], a["severity"]) for a in body["condition_alerts"]}
    assert body["pregnancy"]["pregnant"] is True  # "Hamileyim" is checked on its own
    assert ("pregnant", "warfarin", "contraindicated") in {
        (a["status"], a["drug"], a["severity"]) for a in body["pregnancy_alerts"]}
    assert ("asthma", "ibuprofen", "contraindicated") in found
    assert ("liver disease", "acetaminophen", "warning") in found
    assert body["condition_alerts"][0]["severity"] == "contraindicated"  # most serious first
    assert body["unrecognized"]["conditions"] == ["düşük tansiyon"]


def test_unknown_allergy_is_reported():
    assert safety(["Parol"], allergies=["kedi tüyü"])["unrecognized"]["allergies"] == ["kedi tüyü"]


def test_openfda_unreachable(monkeypatch):
    monkeypatch.setattr(labels, "_ask_label", lambda drug: None)
    body = safety(["warfarin", "Coraspin"])
    assert body["labels"] == {"warfarin": "unavailable", "aspirin": "unavailable"}
    assert body["interactions"] == []


def test_labels_are_cached(monkeypatch):
    safety(["warfarin"])
    monkeypatch.setattr(labels, "_ask_label", lambda drug: (_ for _ in ()).throw(AssertionError("asked")))
    assert safety(["warfarin"])["labels"] == {"warfarin": "found"}


def test_english_allergies_and_diseases():
    body = safety(["Augmentin BID", "warfarin"], allergies=["Penicillin"],
                  conditions=["pregnant", "kidney failure"])
    assert any(a["drug"] == "amoxicillin" for a in body["allergy_alerts"])
    assert ("pregnant", "warfarin", "contraindicated") in {
        (a["status"], a["drug"], a["severity"]) for a in body["pregnancy_alerts"]}
    assert all(a["matched"] != "pregnancy" for a in body["condition_alerts"])
    assert body["unrecognized"] == {"allergies": [], "conditions": []}
