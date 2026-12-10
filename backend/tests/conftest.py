"""Shared test setup for the backend tests.

Every test gets its own small SIDER database (a few drugs and side effects
written below) and its own empty openFDA cache, so the tests:
  - do not need the real data files (no download, no build_db.py),
  - never call openFDA or Gemini over the internet,
  - always see the same data, so the expected answers are fixed.
"""

import sqlite3

import pytest

import app.openfda as openfda
import app.sider as sider
from scripts.build_db import SCHEMA

DRUGS = [
    ("CID100000001", "aspirin"),
    ("CID100000002", "omeprazole"),
    ("CID100000003", "omeprazole"),  # a second form with the same name, as in real SIDER
    ("CID100000004", "acetaminophen"),
    ("CID100000005", "insulin aspart"),
    ("CID100000006", "insulin lispro"),
    ("CID100000007", "ibuprofen"),
]

SIDE_EFFECTS = [
    ("C0000001", "Nausea"),
    ("C0000002", "Headache"),
    ("C0000003", "Diarrhoea"),
    ("C0000004", "Dizziness"),
    ("C0000005", "Abdominal pain"),
]

# (drug id, side effect id, freq_text, freq_lower, freq_upper)
PAIRS = [
    ("CID100000001", "C0000001", None, None, None),        # aspirin: no frequencies,
    ("CID100000001", "C0000003", None, None, None),        # like the real data
    ("CID100000002", "C0000001", "common", 0.01, 0.1),
    ("CID100000002", "C0000002", "2%", 0.02, 0.02),
    ("CID100000003", "C0000001", "21%", 0.21, 0.21),       # higher than the first form: kept
    ("CID100000004", "C0000005", "rare", 0.0001, 0.001),
    ("CID100000007", "C0000004", "1%", 0.01, 0.01),
]

FAKE_FDA_REPORTS = 1234


@pytest.fixture(autouse=True)
def test_database(tmp_path, monkeypatch):
    db_path = tmp_path / "sider_test.db"
    con = sqlite3.connect(db_path)
    con.executescript(SCHEMA)
    con.executemany("INSERT INTO drugs VALUES (?, ?)", DRUGS)
    con.executemany("INSERT INTO side_effects VALUES (?, ?)", SIDE_EFFECTS)
    con.executemany("INSERT INTO drug_side_effects VALUES (?, ?, ?, ?, ?)", PAIRS)
    con.commit()
    con.close()

    monkeypatch.setattr(sider, "DB_PATH", db_path)
    monkeypatch.setattr(openfda, "CACHE_PATH", tmp_path / "openfda_cache_test.db")
    # No internet in tests: every openFDA question gets the same fake answer
    monkeypatch.setattr(openfda, "_ask_openfda", lambda drug, side_effect: FAKE_FDA_REPORTS)
    yield db_path
