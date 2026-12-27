"""Shared test setup for the backend tests.

Every test gets its own small database (SIDER + OnSIDES + TİTCK rows written below) and its own empty openFDA cache, so the tests:
  - do not need the real data files (no download, no build_db.py),
  - never call openFDA (reports or labels) or Gemini over the internet,
  - always see the same data, so the expected answers are fixed.
"""

import sqlite3

import pytest

import app.labels as labels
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

# Turkish medicines (TİTCK list). Barcodes made up for the tests.
# (barcode, product, brand, Turkish ingredients, ATC code)
TR_PRODUCTS = [
    ("8690000000011", "PAROL 500 MG TABLET, 20 TABLET", "parol", "parasetamol", "N02BE01"),
    ("8690000000028", "MINOSET 500 MG TABLET, 20 ADET", "minoset", "parasetamol", "N02BE01"),
    ("8690000000035", "CORASPIN 100 MG ENTERIK KAPLI TABLET", "coraspin", "asetilsalisilik asit", "B01AC06"),
    ("8690000000042", "NUROFEN 400 MG FILM KAPLI TABLET", "nurofen", "ibuprofen", "M01AE01"),
    ("8690000000059", "APRANAX FORT 550 MG TABLET", "apranax fort", "naproksen sodyum", "M01AE02"),
    ("8690000000066", "AUGMENTIN BID 1000 MG TABLET", "augmentin bid",
     "amoksisilin trihidrat, potasyum klavulanat", "J01CR02"),
    ("8690000000073", "ORFARIN 5 MG TABLET", "orfarin", "varfarin sodyum", "B01AA03"),
    ("8690000000080", "GIZEM KREM", "gizem", "bilinmeyen bitki özü", ""),
    # drug classes come only from one-ingredient products (a combination's ATC code
    # can belong to its other ingredient), so amoxicillin needs one of its own
    ("8690000000097", "LARGOPEN 1 G TABLET", "largopen", "amoksisilin trihidrat", "J01CA04"),
    # bee products, for allergies to what a medicine contains
    ("8690000000103", "APIKS PROPOLIS SPREY 30 ML", "apiks", "propolis ekstresi, arı poleni", ""),
    ("8690000000110", "PROPOLIN DAMLA 20 ML", "propolin", "propolis ekstresi", ""),
]
# (barcode, Turkish ingredient, English name or None, method)
TR_PRODUCT_DRUGS = [
    ("8690000000011", "parasetamol", "acetaminophen", "name"),
    ("8690000000028", "parasetamol", "acetaminophen", "name"),
    ("8690000000035", "asetilsalisilik asit", "aspirin", "name"),
    ("8690000000042", "ibuprofen", "ibuprofen", "atc"),
    ("8690000000059", "naproksen", "naproxen", "atc"),          # not in the side-effect tables
    ("8690000000066", "amoksisilin", "amoxicillin", "atc"),
    ("8690000000066", "klavulanat", "clavulanate", "name"),
    ("8690000000073", "varfarin", "warfarin", "atc"),
    ("8690000000080", "bilinmeyen bitki özü", None, "none"),
    ("8690000000097", "amoksisilin", "amoxicillin", "atc"),
    ("8690000000103", "propolis ekstresi", None, "none"),
    ("8690000000103", "arı poleni", None, "none"),
    ("8690000000110", "propolis ekstresi", None, "none"),
]

# Short made-up label sections (app/labels.py), so tests never call openFDA
FAKE_LABELS = {
    "warfarin": {
        "boxed_warning": "WARNING: BLEEDING RISK. Warfarin can cause major or fatal bleeding.",
        "contraindications": "Warfarin is contraindicated in pregnancy.",
        "drug_interactions": "Antiplatelet agents such as aspirin increase the bleeding risk. "
                             "NSAIDs also increase the risk.",
    },
    "ibuprofen": {
        "contraindications": "Known hypersensitivity to ibuprofen. Asthma or allergic-type reactions "
                             "after taking aspirin or other NSAIDs.",
        "warnings": "NSAIDs can lead to new onset of hypertension.",
        "pregnancy": "Use of NSAIDs at about 30 weeks gestation and later can cause fetal harm; avoid use.",
    },
    "amoxicillin": {
        "contraindications": "A serious hypersensitivity reaction to amoxicillin or to other "
                             "beta-lactam antibacterials such as penicillins.",
        "pregnancy": "There was no evidence of harm to the fetus due to amoxicillin.",
    },
    # one medicine (Augmentin) has both: its own ingredients must not be an "interaction"
    "clavulanate": {"contraindications": "History of a serious reaction to amoxicillin and clavulanate."},
    # a US over-the-counter label: the pregnancy advice is in the warnings, without full stops
    "naproxen": {"warnings": "If pregnant or breast-feeding, ask a health professional before use. "
                             "It is especially important not to use naproxen during the last 3 months of pregnancy"},
    "acetaminophen": {"warnings": "Liver warning: ask a doctor before use if you have liver disease.",
                      "nursing": "Acetaminophen passes into human milk in small amounts.",
                      "ingredients": "Inactive ingredients: corn starch, beeswax, povidone."},
}


@pytest.fixture(autouse=True)
def test_database(tmp_path, monkeypatch):
    db_path = tmp_path / "sider_test.db"
    con = sqlite3.connect(db_path)
    con.executescript(SCHEMA)
    con.executemany("INSERT INTO drugs VALUES (?, ?, ?)", DRUGS)
    con.executemany("INSERT INTO side_effects VALUES (?, ?)", SIDE_EFFECTS)
    con.executemany("INSERT INTO drug_side_effects VALUES (?, ?, ?, ?, ?, ?)", PAIRS)
    con.executemany("INSERT INTO tr_products VALUES (?, ?, ?, ?, ?)", TR_PRODUCTS)
    con.executemany("INSERT INTO tr_product_drugs VALUES (?, ?, ?, ?)", TR_PRODUCT_DRUGS)
    con.commit()
    con.close()

    monkeypatch.setattr(sider, "DB_PATH", db_path)
    monkeypatch.setattr(openfda, "CACHE_PATH", tmp_path / "openfda_cache_test.db")
    # No internet in tests: every openFDA question gets the same fake answer
    monkeypatch.setattr(openfda, "_ask_openfda", lambda drug, side_effect: FAKE_FDA_REPORTS)
    monkeypatch.setattr(labels, "_ask_label", lambda drug: FAKE_LABELS.get(drug, {}))
    yield db_path
