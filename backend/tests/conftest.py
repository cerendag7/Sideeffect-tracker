"""Shared test setup for the backend tests.

Every test gets its own small database (SIDER + OnSIDES rows  written below) and its own empty openFDA cache, so the tests:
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
    ("CID100000001", "aspirin", "SIDER"),
    ("CID100000002", "omeprazole", "SIDER"),
    ("CID100000003", "omeprazole", "SIDER"),  # a second form with the same name, as in real SIDER
    ("CID100000004", "acetaminophen", "SIDER"),
    ("CID100000005", "insulin aspart", "SIDER"),
    ("CID100000006", "insulin lispro", "SIDER"),
    ("CID100000007", "ibuprofen", "SIDER"),
    ("RXN5640", "ibuprofen", "OnSIDES"),  # same drug in both sources
    ("RXN11289", "warfarin", "OnSIDES"),  # only in OnSIDES
    ("CID100000008", "adrenaline", "SIDER"),   # one drug, two names:
    ("RXN3992", "epinephrine", "OnSIDES"),     # app/drug_aliases.py joins them
]

SIDE_EFFECTS = [
    ("C0000001", "Nausea"),
    ("C0000002", "Headache"),
    ("C0000003", "Diarrhoea"),
    ("C0000004", "Dizziness"),
    ("C0000005", "Abdominal pain"),
    ("MDR10055798", "Haemorrhage"),  # a term only OnSIDES has
]

# (drug id, side effect id, freq_text, freq_lower, freq_upper, boxed_warning)
PAIRS = [
    ("CID100000001", "C0000001", None, None, None, 0),        # aspirin: no frequencies,
    ("CID100000001", "C0000003", None, None, None, 0),        # like the real data
    ("CID100000002", "C0000001", "common", 0.01, 0.1, 0),
    ("CID100000002", "C0000002", "2%", 0.02, 0.02, 0),
    ("CID100000003", "C0000001", "21%", 0.21, 0.21, 0),       # higher than the first form: kept
    ("CID100000004", "C0000005", "rare", 0.0001, 0.001, 0),
    ("CID100000007", "C0000004", "1%", 0.01, 0.01, 0),
    # OnSIDES rows never have a frequency
    ("RXN5640", "C0000004", None, None, None, 0),             # also in SIDER: keeps the SIDER 1%
    ("RXN5640", "C0000001", None, None, None, 0),             # only in OnSIDES
    ("RXN11289", "MDR10055798", None, None, None, 1),         # in the boxed warning
    ("RXN11289", "C0000001", None, None, None, 0),
    ("CID100000008", "C0000002", "5%", 0.05, 0.05, 0),
    ("RXN3992", "C0000002", None, None, None, 0),
    ("RXN3992", "MDR10055798", None, None, None, 1),
]

FAKE_FDA_REPORTS = 1234


@pytest.fixture(autouse=True)
def test_database(tmp_path, monkeypatch):
    db_path = tmp_path / "sider_test.db"
    con = sqlite3.connect(db_path)
    con.executescript(SCHEMA)
    con.executemany("INSERT INTO drugs VALUES (?, ?, ?)", DRUGS)
    con.executemany("INSERT INTO side_effects VALUES (?, ?)", SIDE_EFFECTS)
    con.executemany("INSERT INTO drug_side_effects VALUES (?, ?, ?, ?, ?, ?)", PAIRS)
    con.commit()
    con.close()

    monkeypatch.setattr(sider, "DB_PATH", db_path)
    monkeypatch.setattr(openfda, "CACHE_PATH", tmp_path / "openfda_cache_test.db")
    # No internet in tests: every openFDA question gets the same fake answer
    monkeypatch.setattr(openfda, "_ask_openfda", lambda drug, side_effect: FAKE_FDA_REPORTS)
    yield db_path
