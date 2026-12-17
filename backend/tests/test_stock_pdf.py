"""Stock and expiry (POST /stock), the doctor's PDF and the emergency card."""

from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)
TODAY = "2026-12-18"


def stock(*items):
    response = client.post("/stock", json={"today": TODAY, "items": list(items)})
    assert response.status_code == 200
    return response.json()


def test_days_left_and_refill():
    item = stock({"medicine": "Parol", "pills_left": 10, "daily_dose": 3})[0]
    assert (item["days_left"], item["runs_out_on"], item["refill_soon"]) == (3, "2026-12-21", True)


def test_enough_pills():
    item = stock({"medicine": "Parol", "pills_left": 60, "daily_dose": 2})[0]
    assert item["refill_soon"] is False and item["warnings"] == []


def test_expiry_from_datamatrix():
    item = stock({"medicine": "Parol", "pills_left": 40, "daily_dose": 1,
                  "datamatrix": "(01)08690000000011(21)SN9(17)270105(10)L3"})[0]
    assert (item["serial"], item["batch"], item["expiry"]) == ("SN9", "L3", "2027-01-05")
    assert item["expires_soon"] is True
    assert item["expires_before_finished"] is True
    assert item["product"] == "PAROL 500 MG TABLET, 20 TABLET"


def test_expired_box():
    item = stock({"medicine": "Parol", "expiry": "2026-12-01"})[0]
    assert item["expired"] is True
    assert "expired" in item["warnings"][0]


def test_scanned_box_of_another_medicine():
    item = stock({"medicine": "Parol", "datamatrix": "(01)08690000000073(21)X(17)290101(10)Y"})[0]
    assert any("ORFARIN" in w for w in item["warnings"])


def test_bad_datamatrix_is_a_warning_not_an_error():
    item = stock({"medicine": "Parol", "datamatrix": "not a code"})[0]
    assert item["warnings"][0].startswith("Could not read the DataMatrix code")


def test_negative_pills_are_rejected():
    response = client.post("/stock", json={"items": [{"pills_left": -1, "daily_dose": 1}]})
    assert response.status_code == 422


def test_doctor_report_pdf():
    response = client.post("/report/pdf", json={
        "patient": {"name": "Ayşe Yılmaz", "allergies": ["penisilin"], "conditions": ["hamile"]},
        "medicines": ["omeprazole", "warfarin"],
        "entries": [{"date": "2026-12-12", "note": "Başım ağrıyor", "symptoms": ["Headache"]},
                    {"date": "2026-12-10", "note": "Midem bulanıyor", "symptoms": ["Nausea"]}],
    })
    assert response.status_code == 200
    assert response.headers["content-type"] == "application/pdf"
    assert response.content.startswith(b"%PDF")


def test_doctor_report_pdf_without_entries():
    response = client.post("/report/pdf", json={"medicines": ["Parol"]})
    assert response.status_code == 200 and response.content.startswith(b"%PDF")


CARD = {"name": "Ayşe Yılmaz", "blood_type": "A Rh+", "allergies": ["penisilin"],
        "medicines": ["Orfarin", "Coraspin", "Parol"],
        "emergency_contacts": [{"name": "Mehmet", "phone": "0532 000 00 00", "relation": "son"}]}


def test_emergency_card():
    card = client.post("/emergency-card", json=CARD).json()
    assert card["emergency_number"] == "112"
    assert [m["label"] for m in card["medicines"]] == [
        "Orfarin (warfarin)", "Coraspin (aspirin)", "Parol (acetaminophen)"]
    assert card["critical_warnings"] == [
        "Anticoagulant: bleeding risk (warfarin)", "Antiplatelet: bleeding risk (aspirin)"]


def test_emergency_card_pdf():
    response = client.post("/emergency-card/pdf", json=CARD)
    assert response.status_code == 200 and response.content.startswith(b"%PDF")
